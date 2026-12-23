import { items, weapons, move, collision } from "./public/rules.js";
import { score } from "./accounts.mjs";
const send = (s, m) => s.send(JSON.stringify(m));
const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const sites = [
  [-30, 6],
  [30, -6],
];
export function begin(r) {
  r.disarmed = false;
  r.phase = "live";
  r.walls = maze();
  r.started = Date.now();
  r.end = r.started + 180000;
  r.grenades = [];
  r.smokes = [];
  const teams = r.mode ? Math.max(2, Math.ceil(r.players.size / r.mode)) : 2;
  let i = 0;
  for (const p of r.players.values()) {
    const team = i % teams,
      angle = (team * Math.PI * 2) / teams,
      offset =
        (Math.floor(i / teams) - Math.floor((r.players.size - 1) / teams) / 2) *
        1.7;
    const x = Math.sin(angle) * 56 + Math.cos(angle) * offset,
      z = Math.cos(angle) * 56 - Math.sin(angle) * offset;
    Object.assign(p, {
      team,
      x,
      z,
      yaw: Math.atan2(x, z),
      pitch: 0,
      hp: 100,
      armor: 0,
      inventory: ["rifle", "pistol", "duck"],
      money: 4200,
      kills: 0,
      slot: 0,
      ammo: weapons.map((g) => g.ammo),
      last: 0,
      input: {},
      reload: 0,
      next: 0,
      progress: 0,
      using: 0,
    });
    if (!i++ && !r.mode)
      r.bomb = { x, z, carrier: p.id, planted: false, seconds: 0 };
  }
  broadcast(r, {
    type: "start",
    mode: r.mode,
    walls: r.walls,
    sites,
    end: r.end,
  });
}
export function buy(p, item) {
  const it = items.find((v) => v.id === item);
  if (
    !it ||
    Date.now() - p.room.started > 30000 ||
    it.price > p.money ||
    p.inventory.includes(item)
  )
    return;
  p.money -= it.price;
  p.inventory.push(item);
  if (item === "armor") p.armor = 100;
}
function damage(r, p, q, n) {
  if (!q.hp || q.team === p.team) return;
  const absorbed = Math.min(q.armor, Math.floor(n * 0.45));
  q.armor -= absorbed;
  q.hp = Math.max(0, q.hp - n + absorbed);
  if (!q.hp) {
    p.kills++;
    p.money += 300;
    score(p.user);
    if (r.bomb?.carrier === q.id)
      Object.assign(r.bomb, { carrier: null, x: q.x, z: q.z });
  }
}
function range(r, p, dx, dz) {
  let d = 100;
  for (const wall of r.walls) d = Math.min(d, rayBox(p, dx, dz, wall));
  return d;
}
function shoot(r, p, now) {
  const g = weapons[p.slot];
  if (!p.input.fire || p.next > now || !p.ammo[p.slot] || p.reload || p.using)
    return;
  p.ammo[p.slot]--;
  p.next = now + g.interval;
  const shot = {
    type: "shot",
    id: p.id,
    slot: p.slot,
    x: p.x,
    z: p.z,
    pitch: p.pitch,
    egg: p.slot === 2,
    hit: false,
  };
  for (let i = 0; i < (p.slot === 5 ? 7 : 1); i++) {
    const yaw = p.yaw + (i ? (Math.random() - 0.5) * 0.14 : 0),
      dx = -Math.sin(yaw),
      dz = -Math.cos(yaw);
    let limit = range(r, p, dx, dz),
      victim,
      head;
    for (const q of r.players.values()) {
      if (!q.hp || p.team === q.team) continue;
      const x = q.x - p.x,
        z = q.z - p.z,
        t = x * dx + z * dz,
        y = 1.62 + Math.tan(p.pitch) * t;
      if (
        t > 0 &&
        t < limit &&
        Math.abs(x * dz - z * dx) < 0.43 &&
        y >= 0 &&
        y < 1.88
      ) {
        victim = q;
        limit = t;
        head = y > 1.53;
      }
    }
    if (victim) {
      damage(r, p, victim, g.damage * (head ? 2 : 1));
      shot.hit = true;
    }
    Object.assign(shot, { dx, dz, limit });
  }
  broadcast(r, shot);
}
export function input(p, m) {
  if (!Number.isFinite(m.yaw) || !Number.isFinite(m.pitch)) return;
  const now = Date.now();
  p.yaw = m.yaw % (2 * Math.PI);
  p.pitch = Math.max(-1.3, Math.min(1.3, m.pitch));
  p.input = m;
  p.last = now;
  if (
    Number.isInteger(m.slot) &&
    weapons[m.slot] &&
    p.inventory.includes(weapons[m.slot].id) &&
    m.slot !== p.slot
  ) {
    p.slot = m.slot;
    p.reload = 0;
    p.next = Math.max(p.next, now + 240);
  }
  if (m.reload && !p.reload && p.ammo[p.slot] < weapons[p.slot].ammo)
    p.reload = now + 1450;
  if (
    ["smoke", "frag", "flash"].includes(m.throw) &&
    p.inventory.includes(m.throw) &&
    now >= p.next
  ) {
    p.inventory.splice(p.inventory.indexOf(m.throw), 1);
    p.room.grenades.push({
      owner: p,
      id: p.id + now,
      kind: m.throw,
      x: p.x,
      z: p.z,
      vx: -Math.sin(p.yaw) * 0.42,
      vz: -Math.cos(p.yaw) * 0.42,
      end: now + 1350,
    });
    p.next = now + 500;
  }
}
function blasts(r, now) {
  r.smokes = r.smokes.filter((s) => s.end > now);
  r.grenades = r.grenades.filter((g) => {
    if (!collision(r.walls, g.x + g.vx, g.z, 0.1)) g.x += g.vx;
    else g.vx *= -0.5;
    if (!collision(r.walls, g.x, g.z + g.vz, 0.1)) g.z += g.vz;
    else g.vz *= -0.5;
    if (now < g.end) return true;
    const { kind, x, z } = g;
    broadcast(r, { type: "blast", kind, x, z });
    if (kind === "smoke") r.smokes.push({ x, z, end: now + 12000 });
    else
      for (const p of r.players.values()) {
        const d = Math.max(0.01, distance(p, g));
        if (d > 14 || range(r, g, (p.x - x) / d, (p.z - z) / d) < d) continue;
        if (kind === "frag")
          damage(r, g.owner, p, Math.max(0, Math.round(115 - 14 * d)));
        else send(p.socket, { type: "flash", strength: 1 - d / 14 });
      }
    return false;
  });
}
function objective(r, p, now) {
  const b = r.bomb;
  if (!b) return;
  if (b.carrier === p.id) {
    b.x = p.x;
    b.z = p.z;
  }
  if (!b.carrier && !b.planted && !p.team && distance(p, b) < 1.6)
    b.carrier = p.id;
  const allowed = b.planted
    ? p.team === 1 && distance(p, b) < 2
    : b.carrier === p.id && sites.some(([x, z]) => distance(p, { x, z }) < 4);
  if (
    !allowed ||
    !p.input.use ||
    p.input.fire ||
    p.input.forward ||
    p.input.left ||
    p.input.right ||
    p.input.back
  ) {
    p.using = p.progress = 0;
    return;
  }
  p.using ||= now;
  p.progress = Math.min(
    1,
    (now - p.using) / (b.planted && !p.inventory.includes("kit") ? 6000 : 3000),
  );
  if (p.progress < 1) return;
  p.using = p.progress = 0;
  if (b.planted) r.disarmed = true;
  else {
    b.planted = true;
    b.carrier = null;
    r.end = now + 40000;
  }
}
function obscured(r, p, q) {
  const dx = q.x - p.x,
    dz = q.z - p.z;
  return r.smokes.some((s) => {
    const t = Math.max(
      0,
      Math.min(
        1,
        ((s.x - p.x) * dx + (s.z - p.z) * dz) / (dx * dx + dz * dz || 1),
      ),
    );
    return Math.hypot(s.x - p.x - dx * t, s.z - p.z - dz * t) < 4.5;
  });
}
export function tick(r, now) {
  const players = [...r.players.values()];
  for (const p of players) {
    if (!p.hp) continue;
    if (p.reload && now >= p.reload) {
      p.ammo[p.slot] = weapons[p.slot].ammo;
      p.reload = 0;
    }
    if (now - p.last > 300) p.input = {};
    [p.x, p.z] = move(p.x, p.z, p.yaw, p.input, r.walls, 1 / 30);
    objective(r, p, now);
    shoot(r, p, now);
  }
  blasts(r, now);
  const alive = new Set(players.filter((p) => p.hp).map((p) => p.team));
  const seconds = Math.max(0, Math.ceil((r.end - now) / 1000));
  if (!r.mode) {
    if (r.disarmed) return 1;
    if (!alive.has(1)) return 0;
    if (!r.bomb.planted && !alive.has(0)) return 1;
    if (!seconds) return r.bomb.planted ? 0 : 1;
    r.bomb.seconds = r.bomb.planted ? seconds : 0;
  } else if (alive.size <= 1 || !seconds)
    return alive.size === 1 ? [...alive][0] : null;
  const grenades = r.grenades.map(({ kind, x, z, id }) => ({ kind, x, z, id }));
  for (const p of players) {
    if (p.socket.bufferedAmount > 65536) continue;
    const { x, z, hp, team, money, inventory, slot, armor, kills, progress } =
      p;
    send(p.socket, {
      type: "state",
      x,
      z,
      hp,
      team,
      money,
      inventory,
      slot,
      armor,
      kills,
      progress,
      seconds,
      mode: r.mode,
      ack: Number(p.input.seq) || 0,
      buySeconds: Math.max(0, 30 - Math.floor((now - r.started) / 1000)),
      bomb: r.bomb || null,
      grenades,
      ammo: p.ammo[slot],
      reload: !!p.reload,
      players: players
        .filter(
          (q) =>
            q !== p &&
            (team === q.team || (distance(p, q) < 75 && !obscured(r, p, q))),
        )
        .map((q) => [q.id, q.x, q.z, q.yaw, q.hp, q.team, q.slot, q.pitch]),
    });
  }
}

function maze() {
  const walls = [
    [-61, 0, 2, 124],
    [61, 0, 2, 124],
    [0, -61, 120, 2],
    [0, 61, 120, 2],
  ];
  for (let x = -48; x <= 48; x += 12)
    for (let z = -48; z <= 48; z += 12) {
      if ((Math.abs(x + z) / 12) % 3 === 0) continue;
      const horizontal = Math.random() < 0.5;
      walls.push([x, z, horizontal ? 9 : 1.2, horizontal ? 1.2 : 9]);
    }
  return walls;
}

function broadcast(room, data) {
  for (const p of room.players.values()) send(p.socket, data);
}

function rayBox(p, dx, dz, [x, z, w, d]) {
  let low = 0,
    high = 100;
  for (const [o, v, min, max] of [
    [p.x, dx, x - w / 2, x + w / 2],
    [p.z, dz, z - d / 2, z + d / 2],
  ]) {
    if (Math.abs(v) < 1e-8) {
      if (o < min || o > max) return Infinity;
      continue;
    }
    const a = (min - o) / v,
      b = (max - o) / v;
    low = Math.max(low, Math.min(a, b));
    high = Math.min(high, Math.max(a, b));
  }
  return high >= low ? low : Infinity;
}
