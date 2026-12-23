import * as T from "three";
import { setupTouch } from "./touch.js";
import { setupLobby } from "./lobby.js";
import { move, weapons } from "./rules.js";
import { loadSkin, operator, weapon } from "./models.js";
import { activateAudio, report } from "./sound.js";
loadSkin();
const $ = (id) => document.getElementById(id);
const ws = new WebSocket(location.origin.replace(/^http/, "ws"));
const send = (data) => {
  if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(data));
};
const renderer = new T.WebGLRenderer({
  antialias: false,
  powerPreference: "low-power",
});
document.body.prepend(renderer.domElement);
const scene = new T.Scene(),
  camera = new T.PerspectiveCamera(74, 1, 0.045, 105);
camera.rotation.order = "YXZ";
scene.add(camera);
scene.background = new T.Color(0x8895a0);
scene.fog = new T.FogExp2(0x8895a0, 0.021);
scene.add(new T.HemisphereLight(0xd5e8ff, 0x5e5851, 2.1));
const sun = new T.DirectionalLight(0xffead2, 1.5);
sun.position.set(8, 16, 5);
scene.add(sun);
const floor = new T.Mesh(
  new T.PlaneGeometry(124, 124),
  new T.MeshLambertMaterial({ color: 0x4d5359 }),
);
floor.rotation.x = -Math.PI / 2;
scene.add(floor);
const deck = document.createElement("canvas");
deck.width = deck.height = 256;
const paint = deck.getContext("2d");
paint.fillStyle = "#eff0ec";
paint.fillRect(0, 0, 256, 256);
for (let i = 0; i < 3200; i++) {
  paint.fillStyle = i % 2 ? "#d9dfde" : "#fbfffe";
  paint.fillRect(Math.random() * 256, Math.random() * 256, 1, 1);
}
paint.strokeStyle = "#b0b5b2";
paint.lineWidth = 2;
paint.strokeRect(0, 0, 256, 256);
for (const i of [8, 248]) for (const j of [8, 248]) paint.fillRect(i, j, 3, 3);
const tile = new T.CanvasTexture(deck);
tile.wrapS = tile.wrapT = T.RepeatWrapping;
tile.repeat.set(31, 31);
tile.colorSpace = T.SRGBColorSpace;
floor.material.map = tile;

const cube = new T.BoxGeometry();
const hands = weapons.map((g) => weapon(g.slot, true));
const gun = new T.Group();
camera.add(gun);
gun.rotation.y = 0.08;
function selectWeapon(next) {
  slot = next;
  gun.clear();
  gun.add(hands[next]);
}
const eggs = [];
const eggGeo = new T.SphereGeometry(0.08, 8, 6),
  eggMat = new T.MeshBasicMaterial({ color: 0xffedc9 });
const dummy = new T.Object3D(),
  actors = new Map();
let walls,
  id,
  state = null,
  yaw = 0,
  pitch = 0,
  slot = 0,
  fire = false,
  tapped = false,
  reload = false,
  recoil = 0;
let throwKind,
  seq = 0,
  map = [],
  sites = [],
  lastFrame = 0,
  aiming = false,
  phase = 0;
const pos = new T.Vector2(),
  target = new T.Vector2(),
  pending = [];
let live = false;
const grenadeGeo = new T.SphereGeometry(0.115, 10, 8);
const grenadeMat = new T.MeshLambertMaterial({ color: 0x524737 });
const grenades = [],
  clouds = [],
  markers = [];
const smokeShape = new T.SphereGeometry(4.5, 16, 10);
const white = document.createElement("div");
white.style.cssText =
  "position:fixed;inset:0;pointer-events:none;background:white;opacity:0;z-index:5";
document.body.append(white);
const bomb = new T.Mesh(cube, new T.MeshLambertMaterial({ color: 0xe68a16 }));
bomb.scale.set(0.43, 0.24, 0.3);
scene.add(bomb);
function clearEffects() {
  for (const collection of [markers, clouds, eggs, grenades]) {
    for (const item of collection) {
      const mesh = item.mesh || item;
      scene.remove(mesh);
      if (collection === clouds || collection === markers) {
        mesh.material.dispose();
        if (collection === markers) {
          mesh.material.map?.dispose();
          if (!mesh.isSprite) mesh.geometry.dispose();
        }
      }
    }
    collection.length = 0;
  }
  bomb.visible = false;
  white.style.opacity = 0;
  pending.length = 0;
}
function blast(m) {
  if (m.kind === "smoke") {
    const mesh = new T.Mesh(
      smokeShape,
      new T.MeshBasicMaterial({
        color: 0x858c8d,
        side: T.DoubleSide,
        transparent: true,
      }),
    );
    mesh.position.set(m.x, 1, m.z);
    scene.add(mesh);
    clouds.push({ mesh, until: performance.now() + 12000 });
  } else if (m.kind !== "flash")
    report(
      3,
      Math.hypot(m.x - pos.x, m.z - pos.y),
      0,
      Number($("volume").value),
    );
}
const keys = new Set();
const resize = () => {
  renderer.setPixelRatio(
    Math.min(devicePixelRatio, 1.25) * Number($("quality").value),
  );
  renderer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
};
addEventListener("resize", resize);
$("quality").onchange = resize;
resize();
$("leaveGame").onclick = () => {
  send({ type: "leave" });
  endGame();
  $("room").hidden = true;
};
function lock() {
  if (!live) return;
  activateAudio();
  $("settings").hidden = true;
  if (!touch) renderer.domElement.requestPointerLock();
}
$("resume").onclick = lock;
$("gear").onclick = () => {
  document.exitPointerLock?.();
  $("settings").hidden = false;
};
renderer.domElement.onclick = () => {
  if (touch) return;
  if (
    !document.pointerLockElement &&
    !document.body.classList.contains("overlay")
  )
    lock();
};
document.addEventListener("pointerlockchange", () => {
  if (!document.pointerLockElement) {
    keys.clear();
    fire = false;
    if (live && !document.body.classList.contains("overlay"))
      $("settings").hidden = false;
  }
});
function cancelInput() {
  keys.clear();
  tapped = false;
  fire = false;
  aiming = false;
  reload = false;
  throwKind = undefined;
  toggleTrack();
}
addEventListener("blur", cancelInput);
document.addEventListener("pointerlockchange", () => {
  if (!document.pointerLockElement) cancelInput();
});
addEventListener("keydown", (e) => {
  if (!document.pointerLockElement || e.repeat) return;
  keys.add(e.code);
  if (/^Digit[1-6]$/.test(e.code)) {
    const next = Number(e.code.at(-1)) - 1;
    if (state?.inventory?.includes(weapons[next].id) || next < 3)
      selectWeapon(next);
  }
  if (e.code === "KeyR") reload = true;
  if (e.code === "KeyG") throwKind = "frag";
  if (e.code === "KeyH") throwKind = "smoke";
  if (e.code === "KeyF") throwKind = "flash";
  if (e.code === "KeyM") $("mic").click();
  if (e.code === "KeyV") toggleTrack();
});
addEventListener("keyup", (e) => {
  keys.delete(e.code);
  if (e.code === "KeyV") toggleTrack();
});
addEventListener("mousedown", (e) => {
  if (!document.pointerLockElement) return;
  if (e.button === 0) fire = true;
  if (e.button === 2) aiming = true;
});
addEventListener("mouseup", (e) => {
  if (e.button === 0) fire = false;
  if (e.button === 2) aiming = false;
});
renderer.domElement.oncontextmenu = (e) => e.preventDefault();
addEventListener("mousemove", (e) => {
  if (document.pointerLockElement) turn(e.movementX, e.movementY);
});
function turn(dx, dy) {
  const k = Number($("sensitivity").value) * 0.0014 * (aiming ? 0.65 : 1);
  yaw -= dx * k * Number($("sensitivityX").value);
  pitch = T.MathUtils.clamp(
    pitch - dy * k * Number($("sensitivityY").value),
    -1.3,
    1.3,
  );
}
const touch = setupTouch({
  canvas: renderer.domElement,
  keys,
  look: turn,
  trigger: (down) => {
    fire = down;
    if (down) tapped = true;
  },
  aim: (down) => {
    aiming = down;
  },
  cancel: cancelInput,
  cycle() {
    for (let offset = 1; offset <= weapons.length; offset++) {
      const next = (slot + offset) % weapons.length;
      if (next < 3 || state?.inventory?.includes(weapons[next].id)) {
        selectWeapon(next);
        return;
      }
    }
  },
  action(code, down) {
    if (code === "KeyV") {
      if (down) {
        keys.add(code);
        if (!micStream) $("mic").click();
      } else keys.delete(code);
      toggleTrack();
    }
    if (!down) return;
    if (code === "KeyR") reload = true;
    if (code === "KeyG") throwKind = "frag";
    if (code === "KeyF") throwKind = "flash";
    if (code === "KeyH") throwKind = "smoke";
  },
});
setInterval(() => {
  if (!live || !state || !state.hp) return;
  const input = {
    type: "input",
    yaw,
    pitch,
    slot,
    fire: fire || tapped,
    reload,
    seq: ++seq,
    throw: throwKind,
    use: keys.has("KeyE"),
    forward: keys.has("KeyW"),
    back: keys.has("KeyS"),
    left: keys.has("KeyA"),
    right: keys.has("KeyD"),
    walk: keys.has("ShiftLeft"),
  };
  send(input);
  tapped = false;
  pending.push(input);
  if (pending.length > 30) pending.shift();
  target.set(...move(target.x, target.y, yaw, input, map, 1 / 30));
  reload = false;
  throwKind = undefined;
}, 1000 / 30);
function buildMap(rows) {
  if (walls) {
    scene.remove(walls);
    walls.dispose();
    walls.material.dispose();
  }
  walls = new T.InstancedMesh(
    cube,
    new T.MeshLambertMaterial({ color: 0xffffff }),
    rows.length * 3,
  );
  rows.forEach(([x, z, w, d], i) => {
    dummy.position.set(x, 1.65, z);
    dummy.scale.set(w, 3.3, d);
    dummy.updateMatrix();
    walls.setMatrixAt(i * 3, dummy.matrix);
    walls.setColorAt(i * 3, new T.Color(i % 4 === 0 ? 0x6d747b : 0x899198));
    dummy.position.y = 0.22;
    dummy.scale.set(w + 0.035, 0.11, d + 0.035);
    dummy.updateMatrix();
    walls.setMatrixAt(i * 3 + 1, dummy.matrix);
    walls.setColorAt(i * 3 + 1, new T.Color(0x3b4551));
    dummy.position.y = 3.29;
    dummy.scale.set(w + 0.06, 0.13, d + 0.06);
    dummy.updateMatrix();
    walls.setMatrixAt(i * 3 + 2, dummy.matrix);
    walls.setColorAt(i * 3 + 2, new T.Color(i % 6 === 0 ? 0xd28f48 : 0x394655));
  });
  scene.add(walls);
}
function endGame() {
  cancelInput();
  clearEffects();
  closeVoice();
  live = false;
  state = null;
  document.exitPointerLock?.();
  $("hud").hidden = true;
  $("settings").hidden = true;
  $("lobby").hidden = false;
  for (const a of actors.values()) scene.remove(a.mesh);
  actors.clear();
}
ws.onclose = () => {
  endGame();
  $("message").textContent = "Conexão encerrada. Recarregue a página.";
};
ws.onmessage = (event) => {
  const m = JSON.parse(event.data);
  switch (m.type) {
    case "id":
      id = m.id;
      break;
    case "error":
      $("message").textContent = m.message;
      break;
    case "lobby":
      break;
    case "start":
      clearEffects();
      map = m.walls;
      buildMap(map);
      sites = m.mode === 0 ? m.sites || [] : [];
      for (const [x, z] of sites) {
        const ring = new T.Mesh(
          new T.RingGeometry(2.86, 3, 40),
          new T.MeshBasicMaterial({ color: 0xffb54f, side: T.DoubleSide }),
        );
        ring.rotation.x = -Math.PI / 2;
        ring.position.set(x, 0.02, z);
        scene.add(ring);
        markers.push(ring);
        const canvas = document.createElement("canvas");
        canvas.width = canvas.height = 128;
        const ctx = canvas.getContext("2d");
        ctx.fillStyle = "#182130";
        ctx.fillRect(10, 10, 108, 108);
        ctx.fillStyle = "#ffb54f";
        ctx.font = "bold 88px sans-serif";
        ctx.textAlign = "center";
        ctx.fillText("AB"[markers.length === 1 ? 0 : 1], 64, 96);
        const texture = new T.CanvasTexture(canvas);
        texture.colorSpace = T.SRGBColorSpace;
        const sign = new T.Sprite(
          new T.SpriteMaterial({
            map: texture,
            depthTest: false,
            depthWrite: false,
          }),
        );
        sign.position.set(x, 3.8, z);
        sign.scale.setScalar(1.4);
        scene.add(sign);
        markers.push(sign);
      }
      live = true;
      state = null;
      selectWeapon(0);
      $("lobby").hidden = true;
      $("hud").hidden = false;
      $("settings").hidden = false;
      break;
    case "voice":
      handleVoice(m).catch(() => {});
      break;
    case "state": {
      if (!state) {
        pos.set(m.x, m.z);
        yaw = Math.atan2(m.x, m.z);
        pitch = 0;
      }
      target.set(m.x, m.z);
      while (pending.length && pending[0].seq <= (m.ack ?? seq))
        pending.shift();
      for (const input of pending)
        target.set(...move(target.x, target.y, input.yaw, input, map, 1 / 30));
      if (pos.distanceToSquared(target) > 4) pos.copy(target);
      if (m.slot !== undefined && state?.slot !== m.slot) selectWeapon(m.slot);
      state = m;
      const seen = new Set();
      bomb.visible = !!m.bomb && !m.bomb.carrier;
      if (bomb.visible) bomb.position.set(m.bomb.x, 0.12, m.bomb.z);
      grenades.forEach((g) => (g.visible = false));
      m.grenades?.forEach((g, i) => {
        if (!grenades[i]) {
          grenades[i] = new T.Mesh(grenadeGeo, grenadeMat);
          scene.add(grenades[i]);
        }
        grenades[i].position.set(g.x, g.y ?? 1, g.z);
        grenades[i].visible = true;
      });
      for (const [
        peer,
        x,
        z,
        angle,
        hp,
        team,
        remoteSlot = 0,
        look = 0,
      ] of m.players) {
        if (team === m.team && micStream && id < peer && !voice.has(peer))
          offerVoice(peer).catch(() => dropVoice(peer));
        if (!hp) continue;
        seen.add(peer);
        if (!actors.has(peer)) {
          const actor = operator(peer, team === m.team, remoteSlot);
          actor.mesh.position.set(x, 0, z);
          scene.add(actor.mesh);
          actors.set(peer, actor);
        }
        Object.assign(actors.get(peer), { x, z, angle, remoteSlot, look });
      }
      for (const peer of voice.keys())
        if (!m.players.some((row) => row[0] === peer && row[5] === m.team))
          dropVoice(peer);
      for (const [peer, a] of actors)
        if (!seen.has(peer)) {
          scene.remove(a.mesh);
          actors.delete(peer);
        }
      break;
    }
    case "blast":
      blast(m);
      break;
    case "flash":
      white.style.transition = "none";
      white.style.opacity = String(m.strength);
      setTimeout(() => {
        white.style.transition = "opacity 1.4s";
        white.style.opacity = 0;
      }, 120);
      break;
    case "shot":
      report(
        m.slot ?? 0,
        Math.hypot(m.x - pos.x, m.z - pos.y),
        ((m.x - pos.x) * Math.cos(yaw) - (m.z - pos.y) * Math.sin(yaw)) / 12,
        Number($("volume").value),
        m.id === id && m.hit,
      );
      if (m.egg) {
        const mesh = new T.Mesh(eggGeo, eggMat);
        mesh.scale.y = 1.35;
        scene.add(mesh);
        eggs.push({ mesh, m, time: performance.now() });
      }
      if (m.id === id) {
        recoil = 1;
        if (m.hit) {
          $("aim").style.color = "#ff7676";
          setTimeout(() => ($("aim").style.color = ""), 120);
        }
      }
      break;
    case "end":
      endGame();
      $("message").textContent =
        m.winner === null
          ? "Tempo esgotado"
          : "Equipe " + (m.winner + 1) + " venceu";
      break;
  }
};
renderer.setAnimationLoop(() => {
  if (!live || !state) return;
  const now = performance.now(),
    dt = Math.min(0.09, (now - lastFrame) / 1000);
  lastFrame = now;
  const k = 1 - Math.exp(-24 * dt);
  pos.lerp(target, 1 - Math.exp(-59 * dt));
  camera.position.set(pos.x, 1.62, pos.y);
  camera.rotation.set(pitch, yaw, 0);
  const fov = aiming ? (slot === 4 ? 30 : 55) : 74;
  if (Math.abs(camera.fov - fov) > 0.05) {
    camera.fov += (fov - camera.fov) * k;
    camera.updateProjectionMatrix();
  }
  const walking =
    keys.has("KeyW") ||
    keys.has("KeyS") ||
    keys.has("KeyA") ||
    keys.has("KeyD");
  phase += dt * (walking ? 10 : 1.7);
  gun.visible = state.hp > 0;
  gun.position.set(
    aiming ? 0.115 : 0.21,
    -0.185 + Math.sin(phase) * (walking ? 0.011 : 0.003),
    -0.425 + recoil * 0.047,
  );
  gun.rotation.x = 0.05 + recoil * 0.085;
  gun.rotation.z += ((state.reload ? -0.72 : 0) - gun.rotation.z) * k;
  recoil *= Math.exp(-17 * dt);
  for (const a of actors.values()) {
    const dx = a.x - a.mesh.position.x,
      dz = a.z - a.mesh.position.z;
    a.mesh.position.x += dx * k;
    a.mesh.position.z += dz * k;
    const delta = a.angle - a.mesh.rotation.y;
    a.mesh.rotation.y += Math.atan2(Math.sin(delta), Math.cos(delta)) * k;
    a.animate(
      dt,
      (Math.hypot(dx, dz) * k) / Math.max(0.001, dt),
      a.look,
      a.remoteSlot,
    );
  }
  for (let i = clouds.length - 1; i >= 0; i--) {
    const { mesh, until } = clouds[i];
    mesh.material.opacity = Math.min(1, Math.max(0, (until - now) / 800));
    if (now >= until) {
      scene.remove(mesh);
      mesh.material.dispose();
      clouds.splice(i, 1);
    }
  }
  const side =
    state.mode === 0
      ? state.team === 0
        ? "T"
        : "CT"
      : "Equipe " + (state.team + 1);
  $("info").textContent =
    state.hp > 0
      ? [
          side,
          "Vida " + state.hp,
          "Colete " + state.armor,
          weapons[slot].label + " " + state.ammo,
          "$" + state.money,
          state.kills + " abates",
          state.seconds + "s",
        ].join("   ·   ")
      : "Eliminado · Aguarde a próxima rodada";
  const hints = [];
  if (state.reload) hints.push("Recarregando…");
  if (state.buySeconds > 0) hints.push("B • Loja " + state.buySeconds + "s");
  if (state.bomb) {
    const b = state.bomb;
    if (b.planted)
      hints.push(
        "Bomba " +
          b.seconds +
          "s · " +
          Math.round(Math.hypot(b.x - pos.x, b.z - pos.y)) +
          " m" +
          (state.team === 1 ? " · E desarmar" : ""),
      );
    else if (b.carrier === id)
      hints.push(
        "E plantar · " +
          sites
            .map(
              ([x, z], i) =>
                "AB"[i] +
                " " +
                Math.round(Math.hypot(x - pos.x, z - pos.y)) +
                " m",
            )
            .join(" / "),
      );
    else if (!b.carrier && state.team === 0)
      hints.push(
        "Bomba no chão · " +
          Math.round(Math.hypot(b.x - pos.x, b.z - pos.y)) +
          " m",
      );
    if (state.progress) hints.push(Math.round(state.progress * 100) + "%");
  }
  $("notice").textContent = hints.join("    ");
  for (let i = eggs.length - 1; i >= 0; i--) {
    const { mesh, m, time } = eggs[i],
      d = (performance.now() - time) * 0.1;
    mesh.position.set(
      m.x + m.dx * d,
      1.54 + Math.tan(m.pitch) * d,
      m.z + m.dz * d,
    );
    if (d >= m.limit) {
      scene.remove(mesh);
      eggs.splice(i, 1);
    }
  }
  renderer.render(scene, camera);
});

setupLobby({ ws, send, lock, endGame });
let micStream;
function toggleTrack() {
  if (!micStream) return;
  const speaking = keys.has("KeyV");
  for (const t of micStream.getAudioTracks()) t.enabled = speaking;
  $("mic").textContent = speaking
    ? "🎙 Falando"
    : touch
      ? "🎙 Segure Falar"
      : "🎙 Segure V";
}
const voice = new Map();
$("volume").addEventListener("input", () => {
  for (const call of voice.values())
    call.output.volume = Number($("volume").value);
});

function dropVoice(peer) {
  const call = voice.get(peer);
  if (!call) return;
  call.pc.close();
  call.output.pause();
  call.output.srcObject = null;
  call.output.remove();
  voice.delete(peer);
}
function closeVoice() {
  if (micStream) {
    for (const track of micStream.getTracks()) track.stop();
    micStream = null;
  }
  for (const peer of voice.keys()) dropVoice(peer);
  $("mic").textContent = "🎙 Desligado";
}
$("mic").onclick = async () => {
  if (micStream) {
    closeVoice();
    return;
  }
  try {
    const stream = await navigator.mediaDevices.getUserMedia({
      audio: {
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: true,
      },
    });
    if (!live) {
      for (const track of stream.getTracks()) track.stop();
      return;
    }
    micStream = stream;
    toggleTrack();
    for (const peer of voice.keys()) dropVoice(peer);
    for (const [peer, , , , , team] of state?.players || [])
      if (team === state.team) offerVoice(peer).catch(() => dropVoice(peer));
  } catch {
    $("mic").textContent = "🎙 Indisponível";
  }
};
function connection(peer) {
  if (voice.has(peer)) return voice.get(peer);
  const pc = new RTCPeerConnection({
    iceServers: [{ urls: "stun:stun.l.google.com:19302" }],
  });
  const output = new Audio();
  output.autoplay = true;
  output.volume = Number($("volume").value);
  const call = { pc, output, ice: [] };
  voice.set(peer, call);
  pc.ontrack = (e) => {
    output.srcObject = e.streams[0];
    output.play().catch(() => {});
  };
  pc.onicecandidate = (e) => {
    if (e.candidate)
      send({ type: "voice", to: peer, signal: { ice: e.candidate } });
  };
  const track = micStream?.getAudioTracks()[0];
  if (track) pc.addTrack(track, micStream);
  return call;
}
async function offerVoice(peer) {
  const { pc } = connection(peer);
  await pc.setLocalDescription(await pc.createOffer());
  send({ type: "voice", to: peer, signal: { sdp: pc.localDescription } });
}
async function handleVoice({ from, signal }) {
  if (!live || !signal) return;
  const call = connection(from),
    { pc } = call;
  if (signal.ice) {
    if (pc.remoteDescription) await pc.addIceCandidate(signal.ice);
    else call.ice.push(signal.ice);
    return;
  }
  if (!signal.sdp) return;
  if (
    signal.sdp.type === "offer" &&
    pc.signalingState !== "stable" &&
    id < from
  )
    return;
  await pc.setRemoteDescription(signal.sdp);
  for (const ice of call.ice.splice(0)) await pc.addIceCandidate(ice);
  if (signal.sdp.type === "offer") {
    await pc.setLocalDescription(await pc.createAnswer());
    send({ type: "voice", to: from, signal: { sdp: pc.localDescription } });
  }
}
