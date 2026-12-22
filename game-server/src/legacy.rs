use crate::protocol;
use crate::simulation::{Player, HZ};
use std::io::{self, ErrorKind};
use std::net::{SocketAddr, UdpSocket};
use std::time::{Duration, Instant};

const MAX_PLAYERS: usize = 10;
const PACKET_BUDGET: usize = 128;
struct Peer {
    address: SocketAddr,
    id: u8,
    player: Player,
    seen: u32,
}

fn receive(socket: &UdpSocket, peers: &mut Vec<Peer>, tick: u32, limit: usize) -> io::Result<()> {
    // A full datagram buffer also prevents accepting a truncated prefix on Windows.
    let mut bytes = [0; 65536];
    for _ in 0..PACKET_BUDGET {
        let (len, address) = match socket.recv_from(&mut bytes) {
            Ok(packet) => packet,
            Err(e) if e.kind() == ErrorKind::WouldBlock => break,
            Err(e) if e.kind() == ErrorKind::ConnectionReset => continue,
            Err(e) => return Err(e),
        };
        let Some(input) = protocol::decode(&bytes[..len]) else {
            continue;
        };
        if let Some(peer) = peers.iter_mut().find(|p| p.address == address) {
            if peer.player.submit(input) {
                peer.seen = tick;
            }
        } else if peers.len() < limit {
            let Some(id) = (1..=limit as u8).find(|id| peers.iter().all(|p| p.id != *id)) else {
                continue;
            };
            let mut player = Player::default();
            player.submit(input);
            peers.push(Peer {
                address,
                id,
                player,
                seen: tick,
            });
        }
    }
    Ok(())
}

fn setting(name: &str, default: u32) -> io::Result<u32> {
    match std::env::var(name) {
        Ok(value) => value
            .parse()
            .map_err(|_| io::Error::new(ErrorKind::InvalidInput, name.to_owned())),
        Err(std::env::VarError::NotPresent) => Ok(default),
        Err(e) => Err(io::Error::new(ErrorKind::InvalidInput, e)),
    }
}

pub fn run() -> io::Result<()> {
    let port = u16::try_from(setting("GAME_PORT", 7000)?)
        .map_err(|e| io::Error::new(ErrorKind::InvalidInput, e))?;
    let limit = setting("GAME_PLAYERS", MAX_PLAYERS as u32)? as usize;
    if !(1..=MAX_PLAYERS).contains(&limit) {
        return Err(io::Error::new(
            ErrorKind::InvalidInput,
            "GAME_PLAYERS must be 1..10",
        ));
    }
    let ticks = setting("GAME_TICKS", u32::MAX)?;
    let socket = UdpSocket::bind(("127.0.0.1", port))
        .map_err(|e| io::Error::new(e.kind(), format!("UDP 127.0.0.1:{port} {e}")))?;
    socket.set_nonblocking(true)?;
    println!(
        "UDP {} simulation={HZ}Hz slots={limit}",
        socket.local_addr()?
    );
    let mut peers = Vec::<Peer>::with_capacity(limit);
    let mut state = Vec::with_capacity(limit);
    let mut buffer = Vec::with_capacity(10 + 13 * limit);
    let period = Duration::from_secs(1) / HZ;
    let mut deadline = Instant::now();
    let mut late = 0u32;
    for tick in 1..=ticks {
        peers.retain(|p| tick - p.seen < 5 * HZ);
        receive(&socket, &mut peers, tick, limit)?;
        for peer in &mut peers {
            peer.player.step();
        }
        if tick % 2 == 0 {
            state.clear();
            for peer in &peers {
                let p = &peer.player;
                state.push((peer.id, p.ack, p.x, p.z));
            }
            for peer in &peers {
                protocol::snapshot(&mut buffer, tick, peer.id, &state);
                if let Err(e) = socket.send_to(&buffer, peer.address) {
                    if !matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::ConnectionReset) {
                        return Err(e);
                    }
                }
            }
        }
        deadline += period;
        let now = Instant::now();
        if now > deadline {
            late += 1;
            deadline = now;
        }
        if tick % (HZ * 60) == 0 || tick == ticks {
            println!("tick={tick} peers={} late={late}", peers.len());
        }
        std::thread::sleep(deadline.saturating_duration_since(now));
    }
    Ok(())
}
