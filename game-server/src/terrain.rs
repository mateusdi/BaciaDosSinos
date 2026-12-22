use std::ops::{Add, Mul, Sub};

#[derive(Debug, Clone, Copy, Default)]
pub struct V(pub f32, pub f32, pub f32);
impl Add for V {
    type Output = Self;
    fn add(self, b: Self) -> Self {
        V(self.0 + b.0, self.1 + b.1, self.2 + b.2)
    }
}
impl Sub for V {
    type Output = Self;
    fn sub(self, b: Self) -> Self {
        V(self.0 - b.0, self.1 - b.1, self.2 - b.2)
    }
}
impl Mul<f32> for V {
    type Output = Self;
    fn mul(self, n: f32) -> Self {
        V(self.0 * n, self.1 * n, self.2 * n)
    }
}
impl V {
    pub fn dot(self, v: V) -> f32 {
        self.0 * v.0 + self.1 * v.1 + self.2 * v.2
    }
    pub fn len(self) -> f32 {
        self.dot(self).sqrt()
    }
    pub fn unit(self) -> Self {
        self * (1. / self.len().max(0.00001))
    }
    pub fn flat(self) -> Self {
        V(self.0, 0., self.2)
    }
    pub fn facing(yaw: f32, pitch: f32) -> Self {
        V(
            -yaw.sin() * pitch.cos(),
            pitch.sin(),
            -yaw.cos() * pitch.cos(),
        )
    }
}
pub const UP: V = V(0., 1., 0.);
pub const SHOP: V = V(-5., 0., 0.);
pub const ALTAR: V = V(5., 0., 0.);

pub fn floor(p: V) -> f32 {
    if p.0.abs() <= 3. {
        let z = p.2.abs();
        if z <= 6. {
            return 2.;
        }
        if z <= 14. {
            return if p.2 < 0. {
                ((14. - z) * 2.).floor() / 8.
            } else {
                (14. - z) / 4.
            };
        }
    }
    0.
}

#[derive(Clone, Copy)]
pub struct Block {
    pub center: V,
    pub half: V,
}
pub fn map() -> Vec<Block> {
    include_str!("../../game-client/map.txt")
        .lines()
        .map(|row| {
            let n: Vec<f32> = row.split(',').map(|s| s.parse().unwrap()).collect();
            Block {
                center: V(n[0], n[1], n[2]),
                half: V(n[3], n[4], n[5]) * 0.5,
            }
        })
        .collect()
}
impl Block {
    pub fn overlaps(&self, p: V) -> bool {
        let d = p - self.center;
        d.0.abs() < self.half.0 + 0.38
            && d.2.abs() < self.half.2 + 0.38
            && d.1 < self.half.1
            && d.1 + 1.8 > -self.half.1
    }
    fn hit(&self, origin: V, dir: V, mut end: f32) -> Option<f32> {
        let o = origin - self.center;
        let mut start: f32 = 0.;
        for (base, step, half) in [
            (o.0, dir.0, self.half.0),
            (o.1, dir.1, self.half.1),
            (o.2, dir.2, self.half.2),
        ] {
            if step.abs() < 0.00001 {
                if base.abs() > half {
                    return None;
                }
            } else {
                let a = (-half - base) / step;
                let b = (half - base) / step;
                start = start.max(a.min(b));
                end = end.min(a.max(b));
                if start > end {
                    return None;
                }
            }
        }
        Some(start)
    }
}
pub fn clear_range(blocks: &[Block], o: V, dir: V, length: f32) -> f32 {
    let mut end = length;
    for b in blocks {
        if let Some(t) = b.hit(o, dir, end) {
            end = t;
        }
    }
    let mut t = 0.;
    while t <= end {
        let p = o + dir * t;
        if p.1 < floor(p) {
            return t;
        }
        t += 0.1;
    }
    end
}
pub fn visible(blocks: &[Block], a: V, b: V) -> bool {
    let d = b - a;
    clear_range(blocks, a, d.unit(), d.len()) >= d.len()
}
pub fn walk(blocks: &[Block], p: &mut V, velocity: &mut V, intent: V, jump: bool) {
    let grounded = p.1 <= floor(*p) + 0.001;
    if grounded && jump {
        velocity.1 = 7.;
    }
    velocity.1 -= 18. / 30.;
    let before = *p;
    for axis in [V(intent.0, 0., 0.), V(0., 0., intent.2)] {
        let mut next = *p + axis * (1. / 30.);
        next.0 = next.0.clamp(-48., 48.);
        next.2 = next.2.clamp(-48., 48.);
        if floor(next) <= p.1 + 0.26 && !blocks.iter().any(|b| b.overlaps(next)) {
            *p = next;
        }
    }
    p.1 += velocity.1 / 30.;
    if p.1 <= floor(*p) || (grounded && !jump && p.1 - floor(*p) < 0.26) {
        p.1 = floor(*p);
        velocity.1 = 0.;
    }
    velocity.0 = (p.0 - before.0) * 30.;
    velocity.2 = (p.2 - before.2) * 30.;
}
