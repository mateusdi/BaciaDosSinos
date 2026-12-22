use crate::{arena::*, terrain::*};
pub struct Drop {
    pub id: u32,
    pub pos: V,
    pub kind: u8,
    pub tier: u8,
    pub expires: u32,
}
impl Arena {
    pub fn drop_item(&mut self, mut pos: V, kind: u8, tier: u8) {
        self.next_id += 1;
        pos.1 = floor(pos);
        self.drops.push(Drop {
            id: self.next_id,
            pos,
            kind,
            tier,
            expires: self.tick + HZ * 180,
        });
    }
    pub fn generate(&mut self) {
        let mut rng = self.seed;
        for i in 0..45 {
            rng = rng.wrapping_mul(1664525).wrapping_add(1013904223);
            let pos = V((i % 9 - 4) as f32 * 5., 0., (i / 9 - 2) as f32 * 8.);
            if self.blocks.iter().any(|b| b.overlaps(pos)) {
                continue;
            }
            let tier = match rng % 100 {
                0 => 5,
                1..=5 => 4,
                6..=19 => 3,
                20..=49 => 2,
                _ => 1,
            };
            if i % 3 == 0 {
                self.drop_item(pos, 0, 20);
            } else {
                self.drop_item(pos, 1 + ((rng >> 8) % 5) as u8, tier);
            }
        }
    }
    pub fn interactions(&mut self) {
        let now = self.tick;
        self.drops.retain(|d| now < d.expires);
        let count = self.players.len();
        for i in 0..count {
            let p = &mut self.players[i];
            if !p.alive() {
                if p.edge(SPECTATE) {
                    p.watching = (p.watching + 1) % count;
                }
                continue;
            }
            if p.edge(TAKE) {
                if let Some(n) = self.drops.iter().position(|d| {
                    d.id == p.input.item
                        && (d.pos - p.pos).len() < 2.5
                        && (d.kind == 0 || p.bag.is_none())
                        && visible(&self.blocks, p.pos + UP, d.pos + UP)
                }) {
                    let d = self.drops.swap_remove(n);
                    if d.kind == 0 {
                        p.money = p.money.saturating_add(d.tier as u16);
                    } else {
                        p.bag = Some((d.kind, d.tier));
                    }
                }
            } else if p.edge(EQUIP) {
                if let Some((class, tier)) = p.bag {
                    if class == p.class as u8 {
                        p.bag = Some((class, p.tier));
                        p.tier = tier;
                    }
                }
            } else if p.edge(DISCARD) {
                if let Some((kind, tier)) = p.bag.take() {
                    let pos = p.pos;
                    self.drop_item(pos, kind, tier);
                }
            } else if p.edge(BUY) && (p.pos - SHOP).len() < 2.5 && p.money >= 20 && self.stock > 0 {
                match p.input.item {
                    0 if !p.chain => p.chain = true,
                    1 if p.hp < 100 => p.hp = (p.hp + 40).min(100),
                    2 if p.tier < 5 => p.tier += 1,
                    _ => continue,
                }
                p.money -= 20;
                self.stock -= 1;
            }
            self.ritual(i);
        }
    }
    fn ritual(&mut self, i: usize) {
        let p = &self.players[i];
        let target = p.input.target.wrapping_sub(1) as usize;
        let valid = p.pressed(RITUAL)
            && p.hurt != self.tick
            && (p.pos - ALTAR).len() < 2.5
            && p.money >= 10
            && p.vel.len() < 0.1
            && self.zone > 6.
            && self
                .players
                .get(target)
                .is_some_and(|q| q.team == p.team && q.life == Life::Waiting)
            && !self
                .players
                .iter()
                .any(|q| q.alive() && q.team != p.team && (q.pos - ALTAR).len() < 4.);
        let p = &mut self.players[i];
        if !valid {
            p.channel = 0;
            return;
        }
        if p.revive != target {
            p.revive = target;
            p.channel = 0;
        }
        p.channel += 1;
        if p.channel == HZ as u16 * 3 {
            p.channel = 0;
            p.money -= 10;
            let q = &mut self.players[target];
            q.life = Life::Alive;
            q.pos = ALTAR;
            q.vel = V::default();
            q.hp = 100;
            q.tier = 1;
            q.charge = 0;
            q.stamina = 100;
            q.mana = 100;
            q.cooldown = self.tick + 15;
        }
    }
}
