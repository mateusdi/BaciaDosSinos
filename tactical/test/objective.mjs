import test from 'node:test';
import assert from 'node:assert/strict';
import { begin, buy, tick } from '../match.mjs';

function plantedBomb() {
  const room = { mode: 0, players: new Map() };
  let site;
  function addPlayer(id) {
    const socket = {
      send(raw) {
        const message = JSON.parse(raw);
        if (message.type === 'start') site = message.sites[0];
      },
    };
    const player = { id, socket, room };
    room.players.set(id, player);
    return player;
  }
  const attacker = addPlayer('T');
  const defender = addPlayer('CT');
  begin(room);
  [attacker.x, attacker.z] = site;
  function interact(player, ms, use = true) {
    player.input = { use };
    player.last = room.started + ms;
    return tick(room, player.last);
  }
  interact(attacker, 0);
  interact(attacker, 2500);
  assert.ok(attacker.progress > 0 && attacker.progress < 1);
  interact(attacker, 2600, false);
  assert.equal(attacker.progress, 0);
  interact(attacker, 2700);
  assert.equal(room.bomb.planted, false);
  interact(attacker, 5700);
  assert.equal(room.bomb.planted, true);
  assert.equal(room.bomb.carrier, null);
  [defender.x, defender.z] = site;
  return { room, attacker, defender, interact };
}

test('planted bomb survives the loss of every attacker', () => {
  const { room, attacker } = plantedBomb();
  attacker.hp = 0;
  assert.equal(tick(room, room.end - 100), undefined);
  assert.equal(tick(room, room.end), 0);
});

for (const kit of [false, true]) {
  test('defuse and restart with kit=' + kit, () => {
    const { room, defender, interact } = plantedBomb();
    if (kit) buy(defender, 'kit');
    const duration = kit ? 3000 : 6000;
    interact(defender, 6000);
    assert.equal(interact(defender, 6000 + duration - 100), undefined);
    assert.equal(interact(defender, 6000 + duration), 1);
    begin(room);
    assert.equal(tick(room, room.started + 100), undefined);
    assert.equal(room.bomb.planted, false);
  });
}
