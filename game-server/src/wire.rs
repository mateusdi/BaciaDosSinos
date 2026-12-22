use crate::{arena::*, terrain::*};
use std::{
    io::{self, ErrorKind},
    net::{SocketAddr, UdpSocket},
    time::{Duration, Instant},
};

fn decode(b: &[u8]) -> Option<Input> {
    if b.len() != 22 || &b[..4] != b"BS\x02\x01" {
        return None;
    }
    let word = |i| u16::from_le_bytes([b[i], b[i + 1]]);
    let input = Input {
        seq: u32::from_le_bytes(b[4..8].try_into().ok()?),
        x: b[8] as i8,
        z: b[9] as i8,
        yaw: word(10) as i16 as f32 / 10000.,
        pitch: word(12) as i16 as f32 / 10000.,
        buttons: word(14),
        class: b[16],
        target: b[17],
        item: u32::from_le_bytes(b[18..22].try_into().ok()?),
    };
    (input.seq > 0
        && (-1..=1).contains(&input.x)
        && (-1..=1).contains(&input.z)
        && input.pitch.abs() <= 1.45
        && input.buttons >> 14 != 3
        && (1..=5).contains(&input.class))
    .then_some(input)
}
fn xyz(out: &mut Vec<u8>, v: V) {
    for n in [v.0, v.1, v.2] {
        out.extend(((n * 100.) as i16).to_le_bytes());
    }
}
fn snapshot(g: &Arena, id: usize, out: &mut Vec<u8>) {
    let me = &g.players[id];
    let now = g.tick;
    let view = if me.life == Life::Waiting {
        (0..g.players.len())
            .map(|n| (me.watching + n) % g.players.len())
            .find(|&i| g.players[i].team == me.team && g.players[i].alive())
            .unwrap_or(id)
    } else {
        id
    };
    let eye = g.players[view].pos;
    out.clear();
    out.extend(b"BS\x02\x02");
    out.extend(now.to_le_bytes());
    out.extend([
        (id + 1) as u8,
        0,
        0,
        0,
        if g.end > 0 { 2 } else { u8::from(g.start > 0) },
        g.winner,
        (view + 1) as u8,
        g.stock
            | (match g.group {
                1 => 1,
                2 => 2,
                _ => 0,
            } << 6),
    ]);
    out.extend(((g.zone * 100.) as u16).to_le_bytes());
    out.extend(me.money.to_le_bytes());
    let bag = me.bag.unwrap_or_default();
    out.extend([
        me.tier,
        bag.0,
        bag.1,
        u8::from(me.chain),
        me.channel as u8,
        me.charge as u8,
        me.kills.min(255) as u8,
        u8::from(me.last_hit > 0 && now - me.last_hit < 6),
    ]);
    out.extend(
        (if let Life::Captured { until, .. } = me.life {
            until.saturating_sub(now) as u16
        } else {
            0
        })
        .to_le_bytes(),
    );
    out.extend([u8::from(now < me.slow), u8::from(now < me.broken)]);
    // Local entity and squad always precede nearby opponents.
    let captive = matches!(me.life, Life::Captured { .. });
    let mut order: Vec<_> = g
        .players
        .iter()
        .enumerate()
        .filter(|(i, p)| {
            *i == id
                || (!captive
                    && (p.team == me.team
                        || (p.alive()
                            && (p.pos - eye).len() < 44.
                            && visible(&g.blocks, eye + UP * 1.3, p.pos + UP))))
        })
        .collect();
    order.sort_by_key(|(i, p)| {
        (
            *i != id,
            p.team != me.team,
            ((p.pos - eye).len() * 100.) as u32,
        )
    });
    for (i, p) in order.into_iter().take(16) {
        out[9] += 1;
        out.extend([
            (i + 1) as u8,
            p.team,
            p.class as u8,
            match p.life {
                Life::Alive => 0,
                Life::Captured { .. } => 1,
                Life::Waiting => 2,
            },
        ]);
        out.extend(p.ack.to_le_bytes());
        xyz(out, p.pos);
        xyz(out, p.vel);
        out.extend(((p.input.yaw * 10000.) as i16).to_le_bytes());
        out.extend(((p.input.pitch * 10000.) as i16).to_le_bytes());
        let flags = u8::from(p.guard)
            | u8::from(p.alternate) << 1
            | u8::from(p.bot) << 2
            | u8::from(p.hurt > 0 && now - p.hurt < 6) << 3
            | u8::from(p.ready) << 4
            | u8::from(p.cooldown > now) << 5;
        out.extend([p.hp as u8, p.stamina as u8, p.mana as u8, flags]);
    }
    if g.start == 0 {
        out[26] = g.size.div_ceil(g.group).max(2) as u8;
    } else if me.alive() {
        out[29] = g.zone_state().1;
        out[28] = (45 - ((now - g.start) / HZ) % 45) as u8;
    }
    if captive {
        return;
    }
    for d in g
        .drops
        .iter()
        .filter(|d| (d.pos - eye).len() < 17. && visible(&g.blocks, eye + UP, d.pos + UP))
        .take(18)
    {
        out[10] += 1;
        out.extend(d.id.to_le_bytes());
        xyz(out, d.pos);
        out.extend([d.kind, d.tier]);
    }
    for ice in g.ice.iter().filter(|s| (s.pos - eye).len() < 34.).take(10) {
        out[11] += 1;
        xyz(out, ice.pos);
        out.extend([if now < ice.start { 8 } else { 9 }, ice.team]);
    }
    for s in g
        .shots
        .iter()
        .filter(|s| (s.pos - eye).len() < 38.)
        .take(24)
    {
        out[11] += 1;
        xyz(out, s.pos);
        out.extend([s.kind, g.players[s.owner].team]);
    }
    debug_assert!(out.len() <= 1200);
}
fn config(key: &str, default: u32, min: u32, max: u32) -> io::Result<u32> {
    let v = std::env::var(key).unwrap_or_else(|_| default.to_string());
    v.parse()
        .ok()
        .filter(|n| (min..=max).contains(n))
        .ok_or_else(|| io::Error::new(ErrorKind::InvalidInput, key.to_string()))
}
pub fn run() -> io::Result<()> {
    let port = config("GAME_PORT", 7000, 0, 65535)? as u16;
    let size = config("GAME_PLAYERS", 10, 2, 100)? as usize;
    let duration = config("GAME_SECONDS", 900, 10, 3600)? * HZ;
    let seed = config("GAME_SEED", 42, 0, u32::MAX)?;
    let ticks = config("GAME_TICKS", u32::MAX, 1, u32::MAX)?;
    let socket = UdpSocket::bind(("127.0.0.1", port))
        .map_err(|e| io::Error::new(e.kind(), format!("UDP port {port}: {e}")))?;
    socket.set_nonblocking(true)?;
    println!(
        "UDP {} protocol=2 slots={size} seed={seed}",
        socket.local_addr()?
    );
    let mut game = Arena::new(size, duration, seed);
    let mut peers = Vec::<SocketAddr>::new();
    let mut buf = [0; 65536];
    let mut out = Vec::with_capacity(1200);
    let mut deadline = Instant::now();
    let period = Duration::from_secs(1) / HZ;
    let mut late = 0;
    let mut chat_at = [0u32; 100];
    let mut countdown = None;
    let mut samples = Vec::with_capacity(1800);
    for tick in 1..=ticks {
        let begin = Instant::now();
        let abandoned = game.start > 0
            && game
                .players
                .iter()
                .filter(|p| !p.bot)
                .all(|p| game.tick - p.seen > HZ * 6);
        if abandoned || (game.end > 0 && game.tick - game.end >= HZ * 8) {
            println!(
                "winner={} elapsed_ticks={}",
                game.winner,
                game.tick - game.start
            );
            game = Arena::new(size, duration, seed.wrapping_add(tick));
            peers.clear();
            countdown = None;
        }
        let mut counts = [0u8; 100];
        for _ in 0..256 {
            let (n, addr) = match socket.recv_from(&mut buf) {
                Ok(p) => p,
                Err(e) if e.kind() == ErrorKind::WouldBlock => break,
                Err(e) if e.kind() == ErrorKind::ConnectionReset => continue,
                Err(e) => return Err(e),
            };
            if (7..=326).contains(&n) && &buf[..3] == b"BS\x02" && matches!(buf[3], 3 | 4) {
                let Some(i) = peers.iter().position(|p| *p == addr) else {
                    continue;
                };
                if counts[i] >= 5 || buf[4] > 1 {
                    continue;
                }
                counts[i] += 1;
                if buf[3] == 3 {
                    if buf[4] != 0 || n > 166 || tick < chat_at[i] {
                        continue;
                    }
                    let Ok(msg) = std::str::from_utf8(&buf[6..n]) else {
                        continue;
                    };
                    if msg.trim().is_empty() || msg.chars().any(char::is_control) {
                        continue;
                    }
                    chat_at[i] = tick + 15;
                } else if n != 326 {
                    continue;
                }
                buf[5] = (i + 1) as u8;
                for (j, dest) in peers.iter().enumerate() {
                    if (i != j || buf[3] == 3) && game.can_hear(i, j, buf[4] == 1) {
                        let _ = socket.send_to(&buf[..n], dest);
                    }
                }
                continue;
            }
            let Some(input) = decode(&buf[..n]) else {
                continue;
            };
            let id = if let Some(i) = peers.iter().position(|a| *a == addr) {
                i
            } else if game.start == 0 && peers.len() < size {
                peers.push(addr);
                game.add(Class::from(input.class), false)
            } else {
                continue;
            };
            if counts[id] >= 5 {
                continue;
            }
            counts[id] += 1;
            game.players[id].submit(input, game.tick);
        }
        if game.start == 0 {
            for i in (0..peers.len()).rev() {
                if game.tick - game.players[i].seen > HZ * 5 {
                    peers.remove(i);
                    game.players.remove(i);
                }
            }
        }
        // A new online client opts into a short matchmaking window.
        if game.start == 0 {
            if game
                .players
                .iter()
                .any(|p| p.pressed(READY) && p.input.item == u32::MAX)
            {
                countdown.get_or_insert(tick + HZ * 8);
            } else {
                countdown = None;
            }
            if countdown.is_some_and(|end| tick >= end) {
                for i in (0..peers.len()).rev() {
                    if !game.players[i].pressed(READY) {
                        peers.remove(i);
                        game.players.remove(i);
                        chat_at[i] = 0;
                    }
                }
                countdown = None;
            }
        }
        if game.start == 0 && !peers.is_empty() {
            let group = match game.players[0].input.buttons >> 14 {
                1 => 1,
                2 => 2,
                _ => 5,
            };
            game.group = group;
            game.arrange();
        }
        if countdown.is_some() {
            game.tick += 1;
            for player in &mut game.players {
                player.ready = player.pressed(READY);
                player.class = Class::from(player.input.class);
            }
        } else {
            game.step();
        }
        if game.tick.is_multiple_of(2) {
            for (i, addr) in peers.iter().enumerate() {
                snapshot(&game, i, &mut out);
                if let Some(end) = countdown {
                    out[27] = (end - tick).div_ceil(HZ) as u8;
                }
                if let Err(e) = socket.send_to(&out, addr) {
                    if !matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::ConnectionReset) {
                        return Err(e);
                    }
                }
            }
        }
        samples.push(begin.elapsed().as_micros());
        deadline += period;
        if Instant::now() > deadline {
            deadline = Instant::now();
            late += 1;
        }
        if tick % 1800 == 0 || tick == ticks {
            samples.sort_unstable();
            println!(
                "tick={tick} peers={} late={late} p50_us={} p95_us={} p99_us={}",
                peers.len(),
                samples[samples.len() / 2],
                samples[samples.len() * 95 / 100],
                samples[samples.len() * 99 / 100]
            );
            samples.clear();
        }
        std::thread::sleep(deadline.saturating_duration_since(Instant::now()));
    }
    Ok(())
}
