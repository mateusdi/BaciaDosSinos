import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";
import { clone } from "three/addons/utils/SkeletonUtils.js";

const batches = new Map();
const metal = new T.MeshLambertMaterial({ vertexColors: true });
const cube = new T.BoxGeometry(),
  round = new T.SphereGeometry(1, 10, 7);
const barrel = new T.CylinderGeometry(1, 1, 1, 10).rotateX(Math.PI / 2);
const graphite = 0x21292c,
  dark = 0x10171b,
  steel = 0x465055,
  gold = 0xdb9543;
// Bake each rigid assembly once, keeping the equipment to one draw per player.
function batch(key, design) {
  if (!batches.has(key)) {
    const parts = [];
    function part(c, x, y, z, w, h, d, shape = cube, rx = 0, rz = 0) {
      const piece = shape
        .clone()
        .scale(w, h, d)
        .rotateX(rx)
        .rotateZ(rz)
        .translate(x, y, z);
      const color = new T.Color(c);
      const rgb = new T.BufferAttribute(
        new Float32Array(piece.attributes.position.count * 3),
        3,
      );
      for (let i = 0; i < rgb.count; i++)
        rgb.setXYZ(i, color.r, color.g, color.b);
      piece.setAttribute("color", rgb);
      parts.push(piece);
    }
    design(part);
    batches.set(key, mergeGeometries(parts));
  }
  return new T.Mesh(batches.get(key), metal);
}
export function weapon(slot, view = false) {
  return batch("gun" + slot + view, (p) => {
    const accent = [0xb48154, 0x78858c, 0xffce36, 0x419d9b, 0x879767, 0xa55234][
      slot
    ];
    const length = [0.46, 0.22, 0.26, 0.34, 0.61, 0.52][slot];
    p(graphite, 0, -0.07, 0, 0.063, 0.16, 0.079, cube, -0.2);
    if (slot === 2) {
      p(accent, 0, 0.01, -0.1, 0.102, 0.084, 0.16, round);
      p(accent, 0, 0.122, -0.196, 0.075, 0.078, 0.078, round);
      p(0xff7722, 0, 0.111, -0.277, 0.063, 0.019, 0.058, round);
      for (const s of [-1, 1]) {
        p(0xf29825, s * 0.089, 0.009, -0.081, 0.02, 0.061, 0.1, round);
        p(dark, s * 0.055, 0.146, -0.23, 0.012, 0.015, 0.014, round);
      }
    } else {
      p(graphite, 0, 0.009, -0.055, 0.074, 0.103, 0.228);
      p(steel, 0, 0.054, -0.056, 0.067, 0.038, 0.229);
      p(dark, 0, 0.067, -0.04, 0.046, 0.01, 0.19);
      p(accent, -0.038, 0.016, -0.067, 0.004, 0.019, 0.105);
      p(steel, -0.04, -0.006, 0.01, 0.012, 0.013, 0.016);
      p(dark, 0, 0.031, -length + 0.02, 0.022, 0.022, 0.21, barrel);
      p(steel, 0, 0.031, -length - 0.07, 0.03, 0.03, 0.062, barrel);
      p(0x242426, 0, 0.031, -length - 0.106, 0.019, 0.019, 0.012, barrel);
      if (slot !== 1) {
        p(accent, 0, 0.016, -length / 2 - 0.063, 0.071, 0.079, length - 0.16);
        p(dark, 0, -0.083, -0.118, 0.054, 0.16, 0.083, cube, 0.16);
        p(steel, 0, -0.159, -0.132, 0.059, 0.022, 0.089);
        p(graphite, 0, 0.008, 0.15, 0.055, 0.061, 0.22);
        p(dark, 0, -0.015, 0.25, 0.068, 0.117, 0.08);
        for (let i = 0; i < 8; i++)
          p(graphite, 0, 0.064, -0.163 - i * 0.021, 0.074, 0.013, 0.012);
        for (let i = 0; i < 5; i++)
          p(dark, -0.037, 0.02, -0.168 - i * 0.029, 0.006, 0.016, 0.02);
      }
      if (slot === 4) {
        p(dark, 0, 0.115, -0.12, 0.048, 0.048, 0.29, barrel);
        p(steel, 0, 0.115, 0.027, 0.057, 0.057, 0.045, barrel);
        p(0x153f45, 0, 0.115, 0.05, 0.043, 0.043, 0.007, barrel);
      } else {
        for (const s of [-1, 1])
          p(dark, 0.025 * s, 0.084, 0.026, 0.012, 0.03, 0.02);
        p(dark, 0, 0.083, -length + 0.04, 0.014, 0.049, 0.022);
        p(gold, 0, 0.105, -length + 0.04, 0.009, 0.007, 0.024);
      }
    }
    if (view) {
      p(0x434738, 0.095, -0.154, 0.146, 0.074, 0.076, 0.21, round, -0.41, -0.4);
      p(0x25282b, 0.023, -0.079, 0.006, 0.067, 0.064, 0.072, round);
      if (slot !== 1) {
        p(
          0x474938,
          -0.136,
          -0.168,
          -0.09,
          0.066,
          0.063,
          0.223,
          round,
          -0.55,
          -0.41,
        );
        p(dark, -0.046, -0.04, -0.246, 0.066, 0.056, 0.085, round);
        for (let i = 0; i < 4; i++)
          p(
            steel,
            -0.065,
            -0.008,
            -0.21 - i * 0.022,
            0.021,
            0.048,
            0.017,
            round,
          );
      }
    }
  });
}

let model;
export function loadSkin() {
  new GLTFLoader().load(
    "/operadora.glb",
    (asset) => {
      model = asset.scene;
    },
    undefined,
    () => {},
  );
}
const direction = new T.Vector3(),
  axis = new T.Vector3(),
  q = new T.Quaternion(),
  inv = new T.Quaternion();
function pointBone(bone, child, goal) {
  bone.getWorldPosition(axis);
  child.getWorldPosition(direction).sub(axis).normalize();
  goal.sub(axis).normalize();
  bone.parent.getWorldQuaternion(inv).invert();
  bone.getWorldQuaternion(q);
  bone.quaternion
    .setFromUnitVectors(direction, goal)
    .multiply(q)
    .premultiply(inv);
}
function pose(skin) {
  const legs = [];
  skin.updateMatrixWorld(true);
  for (const side of ["Left", "Right"]) {
    const bone = (part) => skin.getObjectByName(side + part);
    const left = side === "Left";
    // Solve the elbow once in model space, keeping both wrists on the grips.
    const arm = bone("Arm"),
      forearm = bone("ForeArm"),
      hand = bone("Hand");
    const shoulder = arm.getWorldPosition(new T.Vector3());
    const elbow = forearm.getWorldPosition(new T.Vector3());
    const upper = shoulder.distanceTo(elbow);
    const lower = hand.getWorldPosition(new T.Vector3()).distanceTo(elbow);
    const grip = new T.Vector3(
      left ? 0.055 : 0.131,
      1.247,
      left ? -0.419 : -0.302,
    );
    const reach = grip.clone().sub(shoulder);
    const distance = Math.min(reach.length(), upper + lower - 0.001);
    const along =
      (upper * upper + distance * distance - lower * lower) / (2 * distance);
    reach.normalize();
    const bend = new T.Vector3(left ? -0.8 : 0.8, -1, 0)
      .projectOnPlane(reach)
      .normalize();
    elbow
      .copy(shoulder)
      .addScaledVector(reach, along)
      .addScaledVector(bend, Math.sqrt(Math.max(0, upper ** 2 - along ** 2)));
    pointBone(arm, forearm, elbow);
    pointBone(forearm, hand, grip);
    const leg = bone("UpLeg");
    legs.push({
      leg,
      base: leg.quaternion.clone(),
      axis: new T.Vector3(1, 0, 0).applyQuaternion(
        leg.parent.getWorldQuaternion(inv).invert(),
      ),
    });
  }
  return legs;
}
export function operator(peer, ally, slot) {
  const root = new T.Group();
  const friendly = ally ? 0x42bfe3 : 0xe88051;
  let legs;
  if (model && parseInt(peer.slice(-1), 16) % 2 === 0) {
    const skin = clone(model);
    skin.scale.setScalar(1.84);
    skin.rotation.y = Math.PI / 2;
    root.add(skin);
    legs = pose(skin);
  } else {
    const torso = batch("torso" + ally, (p) => {
      p(0x394846, 0, 1.095, 0, 0.286, 0.403, 0.184, round);
      p(graphite, 0, 1.15, -0.023, 0.454, 0.415, 0.338);
      for (let i = -1; i <= 1; i++)
        p(0x555949, i * 0.112, 1.04, -0.212, 0.101, 0.195, 0.067);
      p(0xad7753, 0, 1.55, 0, 0.202, 0.226, 0.197, round);
      p(0xbe6531, 0, 1.71, 0.02, 0.225, 0.15, 0.222, round);
      p(dark, 0, 1.59, -0.158, 0.304, 0.066, 0.069);
      for (const s of [-1, 1]) {
        p(
          dark,
          s * 0.064,
          1.492,
          -0.179,
          0.081,
          0.033,
          0.044,
          round,
          0,
          s * 0.31,
        );
        p(0x586151, s * 0.276, 1.239, -0.057, 0.089, 0.202, 0.101, round, 0.42);
        p(
          0x424941,
          s * 0.193,
          1.17,
          s < 0 ? -0.307 : -0.22,
          0.092,
          0.094,
          s < 0 ? 0.27 : 0.172,
          round,
          0.34,
        );
        p(
          dark,
          s < 0 ? 0.018 : 0.155,
          1.266,
          s < 0 ? -0.495 : -0.31,
          0.088,
          0.067,
          0.082,
          round,
        );
      }
    });
    root.add(torso);
    legs = [-1, 1].map((s) => {
      const leg = batch("trouser", (p) => {
        p(0x303a3e, 0, -0.35, 0, 0.206, 0.757, 0.222);
        p(dark, 0, -0.438, -0.098, 0.191, 0.149, 0.099);
        p(dark, 0, -0.782, -0.039, 0.212, 0.156, 0.306);
      });
      leg.position.set(s * 0.127, 0.86, 0);
      root.add(leg);
      return {
        leg,
        base: leg.quaternion.clone(),
        axis: new T.Vector3(1, 0, 0),
      };
    });
  }
  const marker = batch("marker" + ally, (p) => {
    for (const s of [-1, 1])
      p(friendly, s * 0.292, 1.305, -0.01, 0.125, 0.075, 0.246);
    if (ally) p(friendly, 0, 2, 0, 0.177, 0.058, 0.11);
  });
  root.add(marker);
  let held = weapon(slot);
  held.position.set(0.131, 1.314, -0.302);
  root.add(held);
  let phase = 0;
  function animate(dt, speed, pitch, next) {
    if (next !== slot) {
      held.geometry = weapon(next).geometry;
      slot = next;
    }
    held.rotation.x = pitch;
    phase += dt * speed * 2.25;
    const stride = Math.sin(phase) * Math.min(speed * 0.107, 0.51);
    legs.forEach(({ leg, base, axis }, i) =>
      leg.quaternion
        .setFromAxisAngle(axis, i ? stride : -stride)
        .multiply(base),
    );
  }
  return { mesh: root, animate };
}
