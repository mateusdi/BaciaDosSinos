use crate::protocol::Input;

pub const HZ: u32 = 30;
const HOLD_TICKS: u32 = 6;
const EDGE_MM: i32 = 50_000;

#[derive(Default)]
pub struct Player {
    pub x: i32,
    pub z: i32,
    pub ack: u32,
    pending: Option<Input>,
    held: u32,
}

impl Player {
    // At most one movement step per tick, regardless of the input rate.
    pub fn submit(&mut self, input: Input) -> bool {
        if input.sequence <= self.pending.map_or(self.ack, |last| last.sequence) {
            return false;
        }
        self.pending = Some(input);
        self.held = 0;
        true
    }

    pub fn step(&mut self) {
        let Some(input) = self.pending else { return };
        self.ack = input.sequence;
        self.held += 1;
        if self.held >= HOLD_TICKS {
            self.pending = None;
        }
        // 6 m/s, rounded down on diagonals.
        let stride = if input.x != 0 && input.z != 0 {
            141
        } else {
            200
        };
        self.x = (self.x + i32::from(input.x) * stride).clamp(-EDGE_MM, EDGE_MM);
        self.z = (self.z + i32::from(input.z) * stride).clamp(-EDGE_MM, EDGE_MM);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn right(sequence: u32) -> Input {
        Input {
            sequence,
            x: 1,
            z: 0,
        }
    }
    #[test]
    fn newest_wins_and_stale_input_expires() {
        let mut p = Player::default();
        for n in 1..=100 {
            assert!(p.submit(right(n)));
        }
        assert!(!p.submit(right(99)));
        p.step();
        assert_eq!((p.x, p.ack), (200, 100));
        for _ in 0..30 {
            p.step();
        }
        assert_eq!(p.x, 1200);
        assert!(!p.submit(right(100)));
    }
    #[test]
    fn diagonal_speed_and_bounds() {
        let mut p = Player::default();
        for sequence in 1..=500 {
            p.submit(Input {
                sequence,
                x: 1,
                z: -1,
            });
            p.step();
            if sequence == 1 {
                assert_eq!((p.x, p.z), (141, -141));
            }
        }
        assert_eq!((p.x, p.z), (EDGE_MM, -EDGE_MM));
    }
}
