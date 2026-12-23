import http from "node:http";
import { readFile } from "node:fs/promises";
import { randomBytes } from "node:crypto";
import { WebSocketServer } from "ws";
const files = {
  "/": ["public/index.html", "text/html"],
  "/game.js": ["public/game.js", "text/javascript"],
  "/addons/loaders/GLTFLoader.js": [
    "node_modules/three/examples/jsm/loaders/GLTFLoader.js",
    "text/javascript",
  ],
  "/addons/utils/SkeletonUtils.js": [
    "node_modules/three/examples/jsm/utils/SkeletonUtils.js",
    "text/javascript",
  ],
  "/addons/utils/BufferGeometryUtils.js": [
    "node_modules/three/examples/jsm/utils/BufferGeometryUtils.js",
    "text/javascript",
  ],
  "/three.js": ["node_modules/three/build/three.module.js", "text/javascript"],
};
import { authenticate, config, ranking } from "./accounts.mjs";
import { begin, tick, buy, input } from "./match.mjs";
for (const path of [
  "touch.js",
  "lobby.js",
  "rules.js",
  "models.js",
  "sound.js",
  "style.css",
])
  files["/" + path] = [
    "public/" + path,
    path.endsWith("css") ? "text/css" : "text/javascript",
  ];
const server = http.createServer(async (req, res) => {
  const pathname = new URL(req.url, "http://localhost").pathname;
  const file =
    files[/^\/s\/[a-f0-9]{8}$/i.test(pathname) ? "/" : pathname] ||
    (/^\/(operador|operadora)\.glb$/.test(pathname)
      ? ["public" + pathname, "model/gltf-binary"]
      : null);
  if (!file) {
    res.writeHead(404).end();
    return;
  }
  try {
    res
      .writeHead(200, { "Content-Type": file[1] })
      .end(await readFile(new URL(file[0], import.meta.url)));
  } catch {
    res.end();
  }
});
const sockets = new WebSocketServer({ server, maxPayload: 16384 });
const rooms = new Map();
const send = (socket, data) => {
  if (socket.readyState === 1) socket.send(JSON.stringify(data));
};
const admins = new Set(
  (process.env.ADMIN_IDS || "").split(",").map((s) => s.trim()),
);
const clients = new Set();
const attempts = new Map();
setInterval(() => {
  for (const [key, t] of attempts)
    if (t.until < Date.now()) attempts.delete(key);
}, 60000).unref();
function broadcast(r, m) {
  for (const p of r.players.values()) send(p.socket, m);
}
const error = (p, message) => send(p.socket, { type: "error", message });
function listing() {
  return {
    type: "rooms",
    rooms: [...rooms.values()]
      .filter((r) => !r.private)
      .map(({ title, code, mode, phase, players, capacity }) => ({
        title,
        code,
        mode,
        phase,
        count: players.size,
        capacity,
      })),
  };
}
function refresh() {
  const m = listing();
  for (const p of clients)
    if (!p.room || p.room.phase === "lobby") send(p.socket, m);
}
function lobby(r) {
  broadcast(r, {
    type: "lobby",
    code: r.code,
    mode: r.mode,
    title: r.title,
    host: r.host,
    players: [...r.players.values()].map((p) => [p.id, p.name]),
  });
  refresh();
}
function finish(r, winner) {
  r.phase = "lobby";
  broadcast(r, { type: "end", winner });
  lobby(r);
}
function leave(p) {
  const r = p.room;
  if (!r) return;
  p.room = null;
  r.players.delete(p.id);
  if (r.bomb?.carrier === p.id) r.bomb.carrier = null;
  if (!r.players.size) rooms.delete(r.code);
  else {
    if (r.host === p.id) r.host = r.players.keys().next().value;
    if (r.phase === "lobby") lobby(r);
  }
  refresh();
}
function join(p, m) {
  const create = m.type === "create";
  const mode = [0, 1, 2, 5].includes(m.mode) ? m.mode : 1;
  const code = create
    ? randomBytes(4).toString("hex")
    : String(m.code).trim().toLowerCase();
  const r = create
    ? {
        code,
        mode,
        private: !!m.private,
        title: String(m.title || "Sala " + code).slice(0, 40),
        phase: "lobby",
        host: p.id,
        players: new Map(),
        capacity: mode === 0 ? 10 : 20,
      }
    : rooms.get(code);
  if (
    !r ||
    r.phase !== "lobby" ||
    r.players.size >= r.capacity ||
    p.room === r ||
    p.room?.phase === "live" ||
    (p.user && [...r.players.values()].some((q) => q.user?.id === p.user.id))
  )
    return error(p, "Sala indisponível");
  leave(p);
  p.name =
    p.user?.nickname ||
    String(m.name || "Visitante")
      .trim()
      .slice(0, 24) ||
    "Visitante";
  rooms.set(code, r);
  r.players.set(p.id, p);
  p.room = r;
  lobby(r);
}
function chat(p, m) {
  const r = p.room,
    text = String(m.text || "")
      .trim()
      .slice(0, 180);
  if (!text || Date.now() < p.chatAt) return;
  p.chatAt = Date.now() + 400;
  if (text.startsWith("/")) {
    if (!p.admin) return error(p, "Acesso restrito");
    const [cmd, n] = text.split(/\s+/),
      players = [...r.players.values()],
      target = players[Number(n) - 1];
    const status = (text) =>
      send(p.socket, { type: "chat", name: "ADM", text, team: false });
    if (cmd === "/players")
      return status(players.map((q, i) => i + 1 + " " + q.name).join(" • "));
    if (cmd === "/end" && r.phase === "live") return finish(r, null);
    if (!target || target.admin)
      return error(p, "Selecione um jogador com /players");
    if (cmd === "/kick") {
      target.socket.close(4001, "ADM");
      return;
    }
    if (cmd === "/mute" || cmd === "/unmute") {
      target.muted = cmd === "/mute";
      return status(target.name + (target.muted ? " silenciado" : " liberado"));
    }
    return;
  }
  if (p.muted) return;
  const team = !!m.team && r.phase === "live";
  for (const q of r.players.values())
    if (!team || p.team === q.team)
      send(q.socket, { type: "chat", name: p.name, text, team });
}
sockets.on("connection", (socket, req) => {
  if (
    req.headers.origin &&
    (!URL.canParse(req.headers.origin) ||
      new URL(req.headers.origin).host !== req.headers.host)
  ) {
    socket.close();
    return;
  }
  const p = {
    socket,
    id: randomBytes(8).toString("hex"),
    name: "Visitante",
    chatAt: 0,
    authAt: 0,
    rankAt: 0,
  };
  clients.add(p);
  send(socket, { type: "id", id: p.id });
  send(socket, config);
  send(socket, listing());
  socket.on("error", () => socket.close());
  socket.on("close", () => {
    clients.delete(p);
    leave(p);
  });
  let rate = 0,
    until = 0;
  socket.on("message", async (raw) => {
    const now = Date.now();
    if (now >= until) {
      rate = 0;
      until = now + 1000;
    }
    if (++rate > 140) return;
    let m;
    try {
      m = JSON.parse(raw);
    } catch {
      return;
    }
    if (!m || typeof m !== "object") return;
    const r = p.room;
    if (p.busy) return;
    if (m.type === "rooms") return send(socket, listing());
    if (m.type === "ranking") {
      if (now < p.rankAt) return;
      p.rankAt = now + 1000;
      try {
        send(socket, { type: "ranking", rows: await ranking() });
      } catch {
        error(p, "Ranking indisponível");
      }
      return;
    }
    if (["login", "register", "logout"].includes(m.type)) {
      if (r) return error(p, "Saia da sala para trocar de conta");
      if (now < p.authAt && m.type !== "logout")
        return error(p, "Aguarde um instante");
      if (m.type !== "logout") {
        const address =
          process.env.TRUST_PROXY === "1"
            ? req.headers["x-real-ip"] || req.socket.remoteAddress
            : req.socket.remoteAddress;
        const limit = attempts.get(address);
        if (!limit || limit.until < now)
          attempts.set(address, { count: 1, until: now + 60000 });
        else if (++limit.count > 15)
          return error(p, "Aguarde antes de tentar novamente");
      }
      p.authAt = now + 1200;
      p.busy = true;
      try {
        p.user = m.type === "logout" ? null : await authenticate(m);
        p.admin = !!p.user && admins.has(p.user.id);
        send(socket, {
          type: "account",
          name: p.user?.nickname || "",
          admin: p.admin,
        });
      } catch {
        error(
          p,
          m.type === "register"
            ? "Confira login, nickname e e-mail. Eles devem ser válidos e estar disponíveis."
            : "Confira o login ou e-mail e a senha.",
        );
      } finally {
        p.busy = false;
      }
      return;
    }
    if (m.type === "create" || m.type === "join") return join(p, m);
    if (!r) return;
    if (m.type === "leave") return leave(p);
    if (m.type === "chat") return chat(p, m);
    if (m.type === "start" && p.id === r.host && r.phase === "lobby") {
      if (r.players.size < 2) return error(p, "Convide mais um jogador");
      begin(r);
      refresh();
      return;
    }
    if (r.phase !== "live") return;
    if (m.type === "voice" && !p.muted) {
      const peer = r.players.get(m.to);
      if (peer && peer !== p && peer.team === p.team)
        send(peer.socket, { type: "voice", from: p.id, signal: m.signal });
    }
    if (!p.hp) return;
    if (m.type === "buy") buy(p, m.item);
    if (m.type === "input") input(p, m);
  });
});
setInterval(() => {
  const now = Date.now();
  for (const r of rooms.values())
    if (r.phase === "live") {
      const winner = tick(r, now);
      if (winner !== undefined) finish(r, winner);
    }
}, 1000 / 30).unref();
server.listen(
  Number(process.env.PORT || 8080),
  process.env.HOST || "127.0.0.1",
  () => console.log("Bacia Tática online"),
);
