export const items = [
  ["rifle", "Fuzil", 0, 30, 34, 125],
  ["pistol", "Pistola", 0, 12, 40, 310],
  ["duck", "Pato", 0, 6, 44, 620],
  ["smg", "Submetralhadora", 1250, 36, 23, 76],
  ["sniper", "Precisão", 2700, 5, 95, 1100],
  ["shotgun", "Escopeta", 1500, 8, 18, 760],
  ["armor", "Colete", 650],
  ["kit", "Kit de desarme", 400],
  ["smoke", "Fumaça", 300],
  ["flash", "Flash", 200],
  ["frag", "Fragmentação", 350],
].map(([id, label, price, ammo, damage, interval], i) => ({
  id,
  label,
  price,
  ...(ammo ? { slot: i, ammo, damage, interval } : {}),
}));
export const weapons = items.filter((i) => i.ammo);
export function collision(walls, x, z, r = 0.4) {
  return walls.some(
    ([a, b, w, d]) =>
      Math.abs(x - a) < w / 2 + r && Math.abs(z - b) < d / 2 + r,
  );
}
export function move(x, z, yaw, input, walls, dt) {
  const dx = +!!input.right - +!!input.left,
    dz = +!!input.back - +!!input.forward;
  const k =
    ((input.walk ? 2.5 : 5.4) * Math.min(dt, 0.1)) /
    Math.max(1, Math.hypot(dx, dz));
  const nx = x + (dx * Math.cos(yaw) + dz * Math.sin(yaw)) * k,
    nz = z + (-dx * Math.sin(yaw) + dz * Math.cos(yaw)) * k;
  if (!collision(walls, nx, z)) x = nx;
  if (!collision(walls, x, nz)) z = nz;
  return [x, z];
}
