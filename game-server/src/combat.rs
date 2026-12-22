use crate::{arena::*, terrain::*};
pub struct Shot {
    pub owner: usize,
    pub pos: V,
    pub dir: V,
    pub speed: f32,
    pub range: f32,
    pub damage: i16,
    pub kind: u8,
}
pub struct Ice {
    pub pos: V,
    pub team: u8,
    pub start: u32,
}
struct Hit {
    target: usize,
    owner: Option<usize>,
    damage: i16,
    from: V,
}
impl Arena {
    fn attack(&mut self, i: usize) {
        let now = self.tick;
        let p = &mut self.players[i];
        if !p.alive() || p.guard || now < p.cooldown {
            p.charge = 0;
            return;
        }
        if p.edge(SWAP) && matches!(p.class, Class::Archer | Class::Assassin) {
            p.alternate = !p.alternate;
            p.cooldown = now + 10;
            p.charge = 0;
            return;
        }
        let dir = p.facing();
        let origin = p.pos + UP * 1.3;
        if p.pressed(SPECIAL) {
            match p.class {
                Class::Vanguard | Class::Assassin | Class::Archer
                    if p.stamina >= 25 && p.edge(SPECIAL) =>
                {
                    let (damage, range, speed, kind) = match p.class {
                        Class::Vanguard => (46, 3.4, 110., 1),
                        Class::Assassin => (36, 5.5, 170., 4),
                        _ => (42, 62., 95., 3),
                    };
                    p.stamina -= 25;
                    p.cooldown = now + 39;
                    p.charge = 0;
                    self.shots.push(Shot {
                        owner: i,
                        pos: origin,
                        dir,
                        speed,
                        range,
                        damage,
                        kind,
                    });
                    return;
                }
                Class::Mage if p.mana >= 35 => {
                    let range = clear_range(&self.blocks, origin, dir, 12.);
                    let mut pos = origin + dir * (range - 0.2).max(0.);
                    pos.1 = floor(pos);
                    self.ice.push(Ice {
                        pos,
                        team: p.team,
                        start: now + 18,
                    });
                    p.mana -= 35;
                    p.cooldown = now + 60;
                    return;
                }
                Class::Healer if p.mana >= 20 => {
                    if let Some(d) = p.disks.iter_mut().find(|t| **t <= now) {
                        *d = now + 60;
                        p.mana -= 20;
                        p.cooldown = now + 30;
                        let team = p.team;
                        for q in &mut self.players {
                            if q.alive()
                                && q.team == team
                                && (q.pos - origin).len() < 8.
                                && visible(&self.blocks, origin, q.pos + UP)
                            {
                                q.hp = (q.hp + 25).min(100);
                            }
                        }
                    }
                    return;
                }
                _ => {}
            }
        }
        let mut power = 0;
        if p.class == Class::Archer && !p.alternate {
            if p.pressed(FIRE) {
                p.charge = (p.charge + 1).min(30);
                return;
            }
            if p.charge == 0 {
                return;
            }
            power = p.charge as i16;
            p.charge = 0;
        } else if !p.pressed(FIRE) {
            return;
        }
        let (damage, delay, range, speed, kind) = match p.class {
            Class::Vanguard => (32, 23, 3., 100., 1),
            Class::Archer if p.alternate => (58, 52, 65., 85., 6),
            Class::Archer => (16 + power, 9, 62., 50., 3),
            Class::Assassin if p.alternate => (14, 7, 2., 100., 7),
            Class::Assassin => (28, 21, 5., 160., 4),
            Class::Healer => {
                let Some(d) = p.disks.iter_mut().find(|d| **d <= now) else {
                    return;
                };
                *d = now + 48;
                (
                    if (now.wrapping_add(i as u32) ^ self.seed).is_multiple_of(5) {
                        38
                    } else {
                        16
                    },
                    8,
                    34.,
                    40.,
                    2,
                )
            }
            Class::Mage => {
                if p.mana < 12 {
                    return;
                }
                p.mana -= 12;
                (34, 24, 38., 24., 5)
            }
        };
        if matches!(kind, 1 | 4 | 7) {
            if p.stamina < 8 {
                return;
            }
            p.stamina -= 8;
        }
        p.cooldown = now + delay;
        self.shots.push(Shot {
            owner: i,
            pos: origin,
            dir,
            speed,
            range,
            damage: damage + 2 * i16::from(p.tier - 1),
            kind,
        });
    }
    pub fn combat(&mut self) {
        let now = self.tick;
        self.ice.retain(|ice| now < ice.start + 120);
        for ice in &self.ice {
            for p in &mut self.players {
                if now >= ice.start
                    && p.alive()
                    && p.team != ice.team
                    && (p.pos - ice.pos).len() <= 4.
                {
                    p.slow = now + 12;
                }
            }
        }
        for i in 0..self.players.len() {
            self.attack(i);
        }
        let mut hits = vec![];
        self.shots.retain_mut(|s| {
            let owner = &self.players[s.owner];
            if !owner.alive() {
                return false;
            }
            let step = (s.speed / 30.).min(s.range);
            let mut closest = clear_range(&self.blocks, s.pos, s.dir, step);
            let mut victim = None;
            for (j, p) in self.players.iter().enumerate() {
                if !p.alive() || p.team == owner.team {
                    continue;
                }
                let radius = if p.guard && p.class == Class::Vanguard {
                    0.98
                } else if matches!(s.kind, 1 | 4 | 7) {
                    0.85
                } else {
                    0.48
                };
                for height in [0.45, 0.95, 1.45] {
                    let delta = p.pos + UP * height - s.pos;
                    let along = delta.dot(s.dir);
                    let disc = radius * radius - (delta.dot(delta) - along * along);
                    if disc >= 0. && along + disc.sqrt() >= 0. {
                        let t = (along - disc.sqrt()).max(0.);
                        if t < closest {
                            closest = t;
                            victim = Some(j);
                        }
                    }
                }
            }
            if let Some(target) = victim {
                hits.push(Hit {
                    target,
                    owner: Some(s.owner),
                    damage: s.damage,
                    from: s.dir * (-1.),
                });
                return false;
            }
            s.pos = s.pos + s.dir * step;
            s.range -= step;
            closest >= step && s.range > 0.
        });
        for (target, p) in self.players.iter().enumerate() {
            if p.alive()
                && ((now.is_multiple_of(HZ) && p.pos.flat().len() > self.zone)
                    || self.zone == 0.
                    || (!p.bot && now - p.seen > HZ * 30))
            {
                hits.push(Hit {
                    target,
                    owner: None,
                    damage: if self.zone == 0. || (!p.bot && now - p.seen > HZ * 30) {
                        100
                    } else {
                        8
                    },
                    from: V::default(),
                });
            }
        }
        for h in hits {
            let p = &mut self.players[h.target];
            if !p.alive() {
                continue;
            }
            let heavy = p.class == Class::Vanguard;
            if p.guard
                && h.owner.is_some()
                && p.facing().dot(h.from) > if heavy { 0.18 } else { 0.55 }
            {
                p.stamina = p.stamina.saturating_sub(if heavy { 15 } else { 30 });
                if p.stamina == 0 {
                    p.guard = false;
                    p.broken = now + 45;
                }
                continue;
            }
            p.hp = (p.hp - h.damage).max(0);
            p.hurt = now;
            p.channel = 0;
            let dead = p.hp == 0;
            if let Some(owner) = h.owner {
                self.players[owner].last_hit = now;
            }
            if dead {
                self.eliminate(h.target, h.owner);
            }
        }
    }
    pub fn eliminate(&mut self, target: usize, killer: Option<usize>) {
        if !self.players[target].alive() {
            return;
        }
        let mut life = Life::Waiting;
        if let Some(i) = killer {
            let busy = self
                .players
                .iter()
                .any(|p| matches!(p.life,Life::Captured{by,..} if by==i));
            let k = &mut self.players[i];
            k.kills += 1;
            if k.alive() {
                k.money = k.money.saturating_add(15);
            }
            if k.alive() && k.chain && !busy {
                k.chain = false;
                life = Life::Captured {
                    by: i,
                    until: self.tick + 60 * HZ,
                };
            }
        }
        let p = &mut self.players[target];
        p.life = life;
        p.hp = 0;
        p.guard = false;
        p.chain = false;
        let pos = p.pos;
        let bag = p.bag.take();
        let tier = p.tier;
        let class = p.class as u8;
        let money = std::mem::take(&mut p.money);
        self.drop_item(pos, class, tier);
        if let Some((kind, level)) = bag {
            self.drop_item(pos, kind, level);
        }
        if money > 0 {
            self.drop_item(pos, 0, money.min(255) as u8);
        }
    }
}
