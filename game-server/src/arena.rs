use crate::{
    combat::{Ice, Shot},
    items::Drop,
    terrain::*,
};
pub const HZ: u32 = 30;
pub const JUMP: u16 = 1;
pub const FIRE: u16 = 2;
pub const GUARD: u16 = 4;
pub const SPECIAL: u16 = 8;
pub const SWAP: u16 = 16;
pub const TAKE: u16 = 32;
pub const BUY: u16 = 64;
pub const RITUAL: u16 = 128;
pub const EQUIP: u16 = 256;
pub const DISCARD: u16 = 512;
pub const SPRINT: u16 = 1024;
pub const READY: u16 = 2048;
pub const SPECTATE: u16 = 4096;

#[derive(Clone, Copy, Default, Debug)]
pub struct Input {
    pub seq: u32,
    pub x: i8,
    pub z: i8,
    pub yaw: f32,
    pub pitch: f32,
    pub buttons: u16,
    pub class: u8,
    pub target: u8,
    pub item: u32,
}
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Life {
    Alive,
    Captured { by: usize, until: u32 },
    Waiting,
}
#[derive(Clone, Copy, Debug, PartialEq)]
#[repr(u8)]
pub enum Class {
    Vanguard = 1,
    Healer,
    Archer,
    Assassin,
    Mage,
}
impl Class {
    pub fn from(id: u8) -> Self {
        match id {
            1 => Self::Vanguard,
            2 => Self::Healer,
            4 => Self::Assassin,
            5 => Self::Mage,
            _ => Self::Archer,
        }
    }
}
pub struct Fighter {
    pub team: u8,
    pub class: Class,
    pub bot: bool,
    pub pos: V,
    pub vel: V,
    pub input: Input,
    pub ack: u32,
    pub seen: u32,
    pub previous: u16,
    pub life: Life,
    pub hp: i16,
    pub stamina: u16,
    pub mana: u16,
    pub guard: bool,
    pub broken: u32,
    pub slow: u32,
    pub cooldown: u32,
    pub alternate: bool,
    pub charge: u16,
    pub disks: [u32; 3],
    pub money: u16,
    pub chain: bool,
    pub tier: u8,
    pub bag: Option<(u8, u8)>,
    pub kills: u16,
    pub last_hit: u32,
    pub hurt: u32,
    pub channel: u16,
    pub revive: usize,
    pub watching: usize,
    pub ready: bool,
}
impl Fighter {
    pub fn new(team: u8, class: Class, bot: bool, pos: V) -> Self {
        Self {
            team,
            class,
            bot,
            pos,
            vel: V::default(),
            input: Input::default(),
            ack: 0,
            seen: 0,
            previous: 0,
            life: Life::Alive,
            hp: 100,
            stamina: 100,
            mana: 100,
            guard: false,
            broken: 0,
            slow: 0,
            cooldown: 0,
            alternate: false,
            charge: 0,
            disks: [0; 3],
            money: 30,
            chain: false,
            tier: 1,
            bag: None,
            kills: 0,
            last_hit: 0,
            hurt: 0,
            channel: 0,
            revive: 0,
            watching: 0,
            ready: bot,
        }
    }
    pub fn alive(&self) -> bool {
        self.life == Life::Alive
    }
    pub fn pressed(&self, key: u16) -> bool {
        self.input.buttons & key != 0
    }
    pub fn edge(&self, key: u16) -> bool {
        self.pressed(key) && self.previous & key == 0
    }
    pub fn facing(&self) -> V {
        V::facing(self.input.yaw, self.input.pitch)
    }
    pub fn submit(&mut self, input: Input, tick: u32) {
        if input.seq > self.input.seq {
            self.input = input;
            self.seen = tick;
        }
    }
    fn advance(&mut self, now: u32, blocks: &[Block]) {
        self.ack = self.input.seq;
        if !self.alive() {
            self.guard = false;
            return;
        }
        self.guard = self.pressed(GUARD) && now >= self.broken && self.stamina > 0;
        let sprint = self.pressed(SPRINT) && !self.guard && self.stamina > 0;
        if sprint {
            self.stamina -= 1;
        } else if !self.guard && now.is_multiple_of(2) {
            self.stamina = (self.stamina + 1).min(100);
        }
        if now.is_multiple_of(4) {
            self.mana = (self.mana + 1).min(100);
        }
        let speed = if self.guard {
            3.
        } else if sprint {
            8.
        } else {
            6.
        } * if now < self.slow { 0.55 } else { 1. };
        let f = self.facing().flat().unit();
        let dir = (V(-f.2, 0., f.0) * self.input.x as f32 + f * (-self.input.z as f32)).unit();
        let jump = self.edge(JUMP);
        walk(blocks, &mut self.pos, &mut self.vel, dir * speed, jump);
    }
}
pub struct Arena {
    pub players: Vec<Fighter>,
    pub blocks: Vec<Block>,
    pub shots: Vec<Shot>,
    pub ice: Vec<Ice>,
    pub drops: Vec<Drop>,
    pub next_id: u32,
    pub tick: u32,
    pub start: u32,
    pub end: u32,
    pub winner: u8,
    pub zone: f32,
    pub duration: u32,
    pub seed: u32,
    pub size: usize,
    pub group: usize,
    pub stock: u8,
}
impl Arena {
    pub fn new(size: usize, duration: u32, seed: u32) -> Self {
        let mut game = Self {
            players: Vec::with_capacity(size),
            blocks: map(),
            shots: vec![],
            ice: vec![],
            drops: vec![],
            next_id: 0,
            tick: 0,
            start: 0,
            end: 0,
            winner: 0,
            zone: 50.,
            duration,
            seed,
            size,
            group: 5,
            stock: 20,
        };
        game.generate();
        game
    }
    // Reserve one physical spawn per player. Bots fill remaining slots on launch.
    fn spawn_at(&self, i: usize, class: Class, bot: bool) -> Fighter {
        let teams = self.size.div_ceil(self.group).max(2);
        let angle = std::f32::consts::TAU * (i % teams) as f32 / teams as f32;
        let radius = if teams > 4 { 33. } else { 19. };
        let side = (i / teams) as f32 * 1.8 - 3.6;
        let mut pos = V(
            side * angle.cos() + radius * angle.sin(),
            0.,
            radius * angle.cos() - side * angle.sin(),
        );
        while self.blocks.iter().any(|b| b.overlaps(pos)) {
            pos.0 += 1.;
        }
        let mut p = Fighter::new((i % teams + 1) as u8, class, bot, pos);
        p.input.yaw = angle;
        p
    }
    pub fn add(&mut self, class: Class, bot: bool) -> usize {
        let i = self.players.len();
        let p = self.spawn_at(i, class, bot);
        self.players.push(p);
        i
    }
    pub fn arrange(&mut self) {
        let teams = self.size.div_ceil(self.group).max(2);
        let mut used = vec![false; self.size];
        for i in 0..self.players.len() {
            let player = &self.players[i];
            let preference = usize::from(player.input.target);
            let slot = (0..self.size)
                .filter(|&j| !used[j])
                .min_by_key(|&j| {
                    let team = j % teams + 1;
                    (preference != 0 && team != preference, j)
                })
                .expect("player must have a spawn");
            used[slot] = true;
            let spawn = self.spawn_at(slot, player.class, player.bot);
            self.players[i].team = spawn.team;
            self.players[i].pos = spawn.pos;
        }
    }
    pub fn launch(&mut self) {
        let human_count = self.players.len();
        while self.players.len() < self.size {
            let role = (self.players.len() % 5) as u8 + 1;
            self.add(Class::from(role), true);
        }
        if human_count < self.size {
            self.arrange();
        }
        self.start = self.tick.max(1);
    }
    fn bots(&mut self) {
        for i in 0..self.players.len() {
            let p = &self.players[i];
            if !p.bot || !p.alive() {
                continue;
            }
            let mut input = Input {
                seq: self.tick,
                ..Default::default()
            };
            let mut distance = f32::MAX;
            let mut goal = V::default() - p.pos;
            for q in &self.players {
                if q.team == p.team || !q.alive() {
                    continue;
                }
                let delta = q.pos - p.pos;
                let len = delta.len();
                if len < distance && visible(&self.blocks, p.pos + UP * 1.3, q.pos + UP * 1.1) {
                    distance = len;
                    goal = delta;
                }
            }
            if p.pos.flat().len() > self.zone * 0.85 {
                goal = V::default() - p.pos;
                distance = f32::MAX;
            }
            input.yaw = (-goal.0).atan2(-goal.2);
            input.pitch = (goal.1 - 0.24).atan2(goal.flat().len()).clamp(-1.4, 1.4);
            let melee = matches!(p.class, Class::Vanguard | Class::Assassin);
            if distance > if melee { 1.8 } else { 12. } {
                input.z = -1;
            }
            if distance < if melee { 3. } else { 32. } {
                if p.class != Class::Archer || self.tick % 30 < 24 {
                    input.buttons |= FIRE;
                }
                if p.class == Class::Mage && self.tick % 120 == 1 {
                    input.buttons = SPECIAL;
                }
                if p.class == Class::Vanguard && distance > 2.5 {
                    input.buttons = GUARD;
                }
            }
            if distance > 45. && (self.tick / 45 + i as u32).is_multiple_of(2) {
                input.x = 1;
            }
            if self.tick % 60 == 1 {
                input.buttons |= JUMP;
            }
            self.players[i].input = input;
        }
    }
    pub fn zone_state(&self) -> (f32, u8) {
        let elapsed = self.tick.saturating_sub(self.start);
        if elapsed >= self.duration {
            return (0., 0);
        }
        let span = self.duration / 5;
        let phase = elapsed / span;
        let offset = elapsed % span;
        let pause = span / 2;
        let progress = offset.saturating_sub(pause) as f32 / (span - pause) as f32;
        let radius = 50. - 10. * (phase as f32 + progress);
        let wait = pause.saturating_sub(offset).div_ceil(HZ).min(255);
        (radius.max(0.), wait as u8)
    }
    pub fn step(&mut self) {
        self.tick += 1;
        let now = self.tick;
        if self.end != 0 {
            return;
        }
        for p in &mut self.players {
            if !p.bot && now - p.seen > 6 {
                p.input.buttons &= 0xc000;
                p.input.x = 0;
                p.input.z = 0;
            }
        }
        if self.start == 0 {
            for p in &mut self.players {
                p.class = Class::from(p.input.class);
                p.ready = p.pressed(READY);
            }
            if self.players.is_empty() || !self.players.iter().all(|p| p.ready) {
                return;
            }
            self.launch();
        }
        self.zone = self.zone_state().0;
        // Only uncontested control of the bridge earns the bell pulse.
        if now > self.start && (now - self.start).is_multiple_of(45 * HZ) {
            let mut team = None;
            for p in &self.players {
                if p.alive() && p.pos.flat().len() <= 3. {
                    if team.is_some_and(|t| t != p.team) {
                        team = None;
                        break;
                    }
                    team = Some(p.team);
                }
            }
            for p in &mut self.players {
                if p.alive() && Some(p.team) == team {
                    p.money = p.money.saturating_add(10);
                    p.hp = (p.hp + 15).min(100);
                }
            }
        }
        self.bots();
        for i in 0..self.players.len() {
            if let Life::Captured { by, until } = self.players[i].life {
                if now >= until {
                    self.players[i].life = Life::Waiting;
                } else if by < self.players.len() && self.players[by].alive() {
                    self.players[i].pos = self.players[by].pos;
                } else {
                    self.players[i].life = Life::Captured {
                        by: usize::MAX,
                        until,
                    };
                }
            }
            self.players[i].advance(now, &self.blocks);
        }
        self.combat();
        self.interactions();
        let mut surviving = 0;
        for p in &mut self.players {
            p.previous = p.input.buttons;
            if p.alive() {
                if surviving == 0 {
                    surviving = p.team;
                } else if surviving != p.team {
                    surviving = 255;
                }
            }
        }
        if surviving != 255 {
            self.end = now;
            self.winner = surviving;
        }
    }
}

impl Arena {
    pub fn can_hear(&self, sender: usize, listener: usize, nearby: bool) -> bool {
        let a = &self.players[sender];
        let b = &self.players[listener];
        if !nearby {
            return a.team == b.team;
        }
        self.start != 0
            && self.end == 0
            && a.life != Life::Waiting
            && b.life != Life::Waiting
            && a.pressed(8192)
            && b.pressed(8192)
            && (a.pos - b.pos).len() <= 20.
    }
}
