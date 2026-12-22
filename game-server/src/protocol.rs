//! Binary contract shared with Godot. See shared/README.md.
const MAGIC: &[u8; 3] = b"BS\x01";
pub const INPUT_BYTES: usize = 10;

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Input {
    pub sequence: u32,
    pub x: i8,
    pub z: i8,
}

pub fn decode(bytes: &[u8]) -> Option<Input> {
    if bytes.len() != INPUT_BYTES || &bytes[..3] != MAGIC || bytes[3] != 1 {
        return None;
    }
    let sequence = u32::from_le_bytes(bytes[4..8].try_into().ok()?);
    let x = bytes[8] as i8;
    let z = bytes[9] as i8;
    (sequence != 0 && (-1..=1).contains(&x) && (-1..=1).contains(&z)).then_some(Input {
        sequence,
        x,
        z,
    })
}

pub fn snapshot(buffer: &mut Vec<u8>, tick: u32, recipient: u8, players: &[(u8, u32, i32, i32)]) {
    buffer.clear();
    buffer.extend_from_slice(MAGIC);
    buffer.push(2);
    buffer.extend_from_slice(&tick.to_le_bytes());
    buffer.push(recipient);
    buffer.push(players.len() as u8);
    for &(id, ack, x, z) in players {
        buffer.push(id);
        buffer.extend_from_slice(&ack.to_le_bytes());
        buffer.extend_from_slice(&x.to_le_bytes());
        buffer.extend_from_slice(&z.to_le_bytes());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shared_vectors() {
        let input = include_bytes!("../../shared/input.bin");
        assert_eq!(
            decode(input),
            Some(Input {
                sequence: 1,
                x: 1,
                z: -1
            })
        );
        let mut output = Vec::new();
        snapshot(&mut output, 2, 1, &[(1, 1, 282, -282)]);
        assert_eq!(output, include_bytes!("../../shared/snapshot.bin"));
    }

    #[test]
    fn rejects_invalid_packets() {
        let valid = include_bytes!("../../shared/input.bin");
        for len in 0..INPUT_BYTES {
            assert!(decode(&valid[..len]).is_none());
        }
        for (index, value) in [(0, 0), (2, 2), (3, 2), (4, 0), (8, 2), (9, 128)] {
            let mut packet = *valid;
            packet[index] = value;
            assert!(decode(&packet).is_none());
        }
        assert!(decode(&[0; 11]).is_none());
    }
}
