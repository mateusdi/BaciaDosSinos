use crate::{arena::*, terrain::*};
fn setup() -> Arena {
    let mut g = Arena::new(4, 900 * HZ, 5);
    for i in 0..4 {
        g.add(Class::Archer, false);
        g.players[i].pos = V(7. + i as f32 * 2., 0., 0.);
    }
    g.tick = 100;
    g.launch();
    g
}
#[test]
fn crossing_stairs_and_jump() {
    let mut p = V(0., 0., 15.);
    let mut v = V::default();
    for _ in 0..50 {
        walk(&[], &mut p, &mut v, V(0., 0., -6.), false);
    }
    assert_eq!(p.1, 2.);
    walk(&[], &mut p, &mut v, V::default(), true);
    let start = v.1;
    walk(&[], &mut p, &mut v, V::default(), true);
    assert!(v.1 < start);
    for _ in 0..120 {
        walk(&[], &mut p, &mut v, V(0., 0., -6.), false);
    }
    assert_eq!(p.1, 0.);
}
#[test]
fn wall_blocks_walk_and_projectile() {
    let walls = map();
    let mut p = V(8., 0., 5.);
    let mut v = V::default();
    for _ in 0..50 {
        walk(&walls, &mut p, &mut v, V(6., 0., 0.), false);
    }
    assert!(p.0 < 10.);
    assert!(!visible(&walls, p + UP, V(12., 1., 5.)));
}
#[test]
fn first_collector_owns_the_only_item() {
    let mut g = setup();
    g.drops.clear();
    g.drop_item(V(8., 0., 0.), 3, 5);
    for p in &mut g.players {
        p.input.buttons = TAKE;
        p.input.item = g.next_id;
    }
    g.interactions();
    g.interactions();
    assert!(g.drops.is_empty());
    assert_eq!(g.players[0].bag, Some((3, 5)));
    assert!(g.players[1].bag.is_none());
    g.players[0].input.buttons = EQUIP;
    g.interactions();
    assert_eq!(g.players[0].tier, 5);
    g.eliminate(0, Some(1));
    let n = g.drops.len();
    g.eliminate(0, Some(1));
    assert_eq!(g.drops.len(), n);
}
#[test]
fn guard_breaks_only_in_front() {
    let mut g = setup();
    g.players[0].input.yaw = -std::f32::consts::FRAC_PI_2;
    g.players[0].class = Class::Vanguard;
    g.players[0].input.buttons = FIRE;
    g.players[1].input.yaw = std::f32::consts::FRAC_PI_2;
    g.players[1].guard = true;
    g.players[1].stamina = 15;
    g.combat();
    assert_eq!(g.players[1].hp, 100);
    assert!(g.players[1].broken > g.tick);
    g.players[0].cooldown = 0;
    g.players[1].guard = true;
    g.players[1].input.yaw = 0.;
    g.combat();
    assert_eq!(g.players[1].hp, 68);
}
#[test]
fn capture_expires_only_after_1800_ticks() {
    let mut g = setup();
    g.players[0].chain = true;
    g.eliminate(1, Some(0));
    assert!(!g.players[0].chain);
    g.players[0].chain = true;
    g.eliminate(3, Some(0));
    assert!(g.players[0].chain);
    g.players[3].life = Life::Alive;
    g.players[3].hp = 100;
    g.tick += 1798;
    for p in &mut g.players {
        p.seen = g.tick;
    }
    g.step();
    assert!(matches!(g.players[1].life, Life::Captured { .. }));
    g.step();
    assert_eq!(g.players[1].life, Life::Waiting);
}
#[test]
fn ritual_cost_once_and_no_enemy_revive() {
    let mut g = setup();
    g.eliminate(0, None);
    g.players[2].pos = ALTAR;
    g.players[2].input.buttons = RITUAL;
    g.players[2].input.target = 1;
    g.players[1].pos = V(20., 0., 0.);
    for _ in 0..89 {
        g.interactions();
    }
    assert!(!g.players[0].alive());
    g.players[2].vel = UP;
    g.interactions();
    assert_eq!(g.players[2].channel, 0);
    g.players[2].vel = V::default();
    for _ in 0..180 {
        g.interactions();
    }
    assert!(g.players[0].alive());
    assert_eq!(g.players[2].money, 20);
    g.eliminate(1, None);
    g.players[2].input.target = 2;
    for _ in 0..95 {
        g.interactions();
    }
    assert!(!g.players[1].alive());
}
#[test]
fn replay_cannot_repeat_purchase() {
    let mut g = setup();
    let p = &mut g.players[0];
    p.pos = SHOP;
    p.money = 90;
    let input = Input {
        seq: 10,
        buttons: BUY,
        item: 2,
        ..Default::default()
    };
    p.submit(input, 100);
    g.step();
    g.players[0].submit(input, 101);
    g.step();
    assert_eq!(g.players[0].money, 70);
    assert_eq!(g.players[0].tier, 2);
}
#[test]
fn bots_reach_end() {
    let mut g = Arena::new(10, 60 * HZ, 12);
    g.tick = 1;
    g.launch();
    for _ in 0..=60 * HZ {
        g.step();
        if g.end > 0 {
            break;
        }
    }
    assert!(g.end > 0);
    assert!(g.players.iter().any(|p| p.kills > 0));
}
#[test]
#[ignore = "measure in release mode"]
fn load() {
    for size in [10, 100] {
        let mut g = Arena::new(size, 900 * HZ, 42);
        g.tick = 1;
        g.launch();
        let mut times = vec![];
        for _ in 0..300 {
            let start = std::time::Instant::now();
            g.step();
            times.push(start.elapsed().as_micros());
        }
        times.sort_unstable();
        println!(
            "bots={size} p50={} p95={} p99={} microseconds",
            times[150], times[285], times[297]
        );
    }
}

#[test]
fn channel_privacy() {
    let mut g = setup();
    assert!(g.can_hear(0, 2, false));
    assert!(!g.can_hear(0, 1, false));
    g.players[0].input.buttons = 8192;
    assert!(!g.can_hear(0, 1, true));
    g.players[1].input.buttons = 8192;
    assert!(g.can_hear(0, 1, true));
    g.players[1].pos = V(40., 0., 0.);
    assert!(!g.can_hear(0, 1, true));
    g.players[1].pos = g.players[0].pos;
    g.players[1].life = Life::Waiting;
    assert!(!g.can_hear(0, 1, true));
}
#[test]
fn group_limits() {
    for group in [1, 2, 5] {
        let mut g = Arena::new(10, 900 * HZ, 1);
        g.group = group;
        g.launch();
        for p in &g.players {
            assert_eq!(g.players.iter().filter(|q| q.team == p.team).count(), group);
        }
    }
}

#[test]
fn lobby_reserves_duo_and_fills_remaining_spawns() {
    let mut game = Arena::new(6, 900 * HZ, 42);
    game.group = 2;
    for _ in 0..3 {
        let i = game.add(Class::Archer, false);
        game.players[i].input.target = 2;
    }
    game.arrange();
    game.launch();
    assert_eq!(game.players[0].team, 2);
    assert_eq!(game.players[1].team, 2);
    assert_ne!(game.players[2].team, 2);
    for team in 1..=3 {
        let count = game.players.iter().filter(|p| p.team == team).count();
        assert_eq!(count, 2);
    }
}

#[test]
fn heavy_strike_spends_stamina_once() {
    let mut game = setup();
    game.players[0].class = Class::Vanguard;
    game.players[0].input.buttons = SPECIAL;
    let stamina = game.players[0].stamina;
    game.combat();
    game.combat();
    assert_eq!(game.players[0].stamina, stamina - 25);
}

#[test]
fn bell_rewards_only_uncontested_control() {
    let mut g = setup();
    g.players[0].pos = V(0., 2., 0.);
    let coins = g.players[0].money;
    g.tick = g.start + 45 * HZ - 1;
    for p in &mut g.players {
        p.seen = g.tick;
    }
    g.step();
    assert_eq!(g.players[0].money, coins + 10);
    g.players[1].pos = V(1., 2., 0.);
    g.tick = g.start + 90 * HZ - 1;
    for p in &mut g.players {
        p.seen = g.tick;
    }
    g.step();
    assert_eq!(g.players[0].money, coins + 10);
}

#[test]
fn zone_has_loot_and_shrink_phases() {
    let mut g = setup();
    let span = g.duration / 5;
    g.tick = g.start + span / 3;
    assert_eq!(g.zone_state().0, 50.);
    g.tick = g.start + 3 * span / 4;
    assert_eq!(g.zone_state().0, 45.);
    g.tick = g.start + span;
    assert_eq!(g.zone_state().0, 40.);
    g.tick = g.start + g.duration;
    assert_eq!(g.zone_state().0, 0.);
}
