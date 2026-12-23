import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:net';
import test, { before, after } from 'node:test';
import { WebSocket } from 'ws';

let processUnderTest, endpoint;

before(async () => {
  const listener = createServer();
  listener.listen(0, '127.0.0.1');
  await once(listener, 'listening');
  const port = listener.address().port;
  listener.close();
  await once(listener, 'close');

  endpoint = 'ws://127.0.0.1:' + port;
  processUnderTest = spawn(process.execPath, ['server.mjs'], {
    cwd: new URL('../', import.meta.url),
    env: { ...process.env, HOST: '127.0.0.1', PORT: String(port), DATABASE_URL: '' },
    stdio: ['ignore', 'pipe', 'inherit'],
  });
  await Promise.race([
    once(processUnderTest.stdout, 'data', { signal: AbortSignal.timeout(5000) }),
    once(processUnderTest, 'exit').then(([code]) => {
      throw new Error('Server exited during startup: ' + code);
    }),
  ]);
});

after(() => processUnderTest?.kill());

async function guest(t) {
  const socket = new WebSocket(endpoint);
  t.after(() => socket.terminate());
  const inbox = [];
  socket.on('message', data => inbox.push(JSON.parse(data)));
  async function receive(type, predicate = () => true, timeout = 3000) {
    const signal = AbortSignal.timeout(timeout);
    for (;;) {
      const index = inbox.findIndex(m => m.type === type && predicate(m));
      if (index !== -1) return inbox.splice(index, 1)[0];
      assert.ok(socket.readyState < WebSocket.CLOSING, 'Server disconnected guest');
      try {
        await once(socket, 'message', { signal });
      } catch (error) {
        throw new Error('Waiting for ' + type + ', latest messages: ' +
          JSON.stringify(inbox.slice(-2)).slice(0, 400), { cause: error });
      }
    }
  }
  const { id } = await receive('id');
  assert.ok(id);
  return {
    id, receive, inbox,
    send(type, data = {}) { socket.send(JSON.stringify({ type, ...data })); },
  };
}

async function roomWithGuests(t, mode, count) {
  const clients = await Promise.all(Array.from({ length: count }, () => guest(t)));
  const [host, ...peers] = clients;
  host.send('create', { mode, name: 'Ana' });
  const { code } = await host.receive('lobby');
  assert.ok(code);
  for (const [i, peer] of peers.entries()) {
    peer.send('join', { code, name: 'Guest ' + i });
    await peer.receive('lobby', m => m.players.length === i + 2);
  }
  const lobby = await host.receive('lobby', m => m.players.length === count);
  assert.equal(lobby.host, host.id);
  return { host, peers, clients, code };
}

test('the second guest inherits the room after host departure', async t => {
  const { host, peers: [successor], code } = await roomWithGuests(t, 1, 2);
  host.send('leave');
  const lobby = await successor.receive('lobby', m => m.host === successor.id);
  assert.equal(lobby.code, code);
  assert.equal(lobby.players.length, 1);
  successor.send('leave');
  const outsider = await guest(t);
  outsider.send('join', { code, name: 'Late' });
  await outsider.receive('error');
});

test('guest lobby lists public rooms, hides private invites and isolates chat', async t => {
  const observer = await guest(t);
  const config = await observer.receive('config');
  assert.equal(config.accounts, false);
  const { host, peers: [friend], code } = await roomWithGuests(t, 2, 2);
  const list = await observer.receive('rooms', m =>
    m.rooms.some(r => r.code === code && r.count === 2));
  assert.equal(list.rooms.find(r => r.code === code).mode, 2);

  const other = await guest(t);
  other.send('create', { mode: 1, private: true, name: 'Jorge', title: 'Private' });
  const hidden = await other.receive('lobby');
  observer.send('join', { name: 'Observer', code: hidden.code });
  await observer.receive('lobby');
  host.send('chat', { text: 'Ready?', team: false });
  const chat = await friend.receive('chat');
  assert.equal(chat.text, 'Ready?');
  assert.equal(chat.name, 'Ana');
  observer.send('chat', { text: 'Other room', team: false });
  await other.receive('chat', m => m.text === 'Other room');
  assert.ok(!other.inbox.some(m => m.type === 'chat' && m.text === 'Ready?'));
  assert.ok(!observer.inbox.some(m =>
    m.type === 'rooms' && m.rooms.some(r => r.code === hidden.code)));
});

for (const [mode, count] of [[0, 2], [1, 3], [2, 4], [5, 6]]) {
  test('server starts mode ' + mode + ' and enforces team sizes', async t => {
    const { host, clients } = await roomWithGuests(t, mode, count);
    host.send('start');
    const start = await host.receive('start');
    assert.equal(start.mode, mode);
    const states = await Promise.all(clients.map(c => c.receive('state')));
    const teams = states.map(s => s.team);
    assert.ok(new Set(teams).size >= 2);
    if (mode !== 0) {
      for (const team of new Set(teams)) {
        assert.ok(teams.filter(x => x === team).length <= mode);
      }
      return;
    }

    assert.equal(start.sites.length, 2);
    const attacker = states.findIndex(s => s.team === 0);
    assert.ok(attacker !== -1 && teams.includes(1));
    const player = clients[attacker];
    const initial = states[attacker];
    assert.equal(initial.bomb.carrier, player.id);
    assert.equal(initial.bomb.planted, false);
    assert.ok(initial.buySeconds > 0);
    player.send('buy', { item: 'armor' });
    const armored = await player.receive('state', s => s.armor > initial.armor);
    assert.equal(armored.money, initial.money - 650);
    player.send('input', { yaw: 0, pitch: 0, use: true });
    const outsideSite = await player.receive('state', s => s.armor === armored.armor);
    assert.equal(outsideSite.bomb.planted, false);
    assert.equal(outsideSite.progress, 0);
  });
}
