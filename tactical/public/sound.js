// A single pooled noise sample supplies each layered, spatialized muzzle report.
let ctx, noise, master;
export function activateAudio() {
  if (!ctx) {
    ctx = new AudioContext();
    noise = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate);
    const samples = noise.getChannelData(0);
    for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
    master = ctx.createDynamicsCompressor();
    master.connect(ctx.destination);
  }
  if (ctx.state === "suspended") ctx.resume();
}
const profiles = [
  [2100, 125, 0.17],
  [3450, 170, 0.1],
  [710, 465, 0.2],
  [1160, 91, 0.35],
  [4120, 182, 0.09],
  [1890, 72, 0.42],
];
export function report(slot, distance, pan, volume, hit = false) {
  if (!ctx || ctx.state !== "running" || distance > 78 || !volume) return;
  const [edge, bass, length] = profiles[slot] || profiles[0];
  const start = ctx.currentTime;
  const output = ctx.createStereoPanner();
  output.pan.value = Math.max(-1, Math.min(1, pan));
  output.connect(master);
  const level = volume / (1 + distance * 0.09);
  function layer(freq, decay, amount, delay = 0, tone = false) {
    const t = start + delay,
      gain = ctx.createGain();
    const src = tone ? ctx.createOscillator() : ctx.createBufferSource();
    if (tone) {
      src.frequency.setValueAtTime(freq, t);
      src.frequency.exponentialRampToValueAtTime(freq * 0.37, t + decay);
      src.connect(gain);
    } else {
      src.buffer = noise;
      const filter = ctx.createBiquadFilter();
      filter.type = "bandpass";
      filter.Q.value = slot === 2 ? 6 : 0.7;
      filter.frequency.setValueAtTime(freq, t);
      filter.frequency.exponentialRampToValueAtTime(freq * 0.45, t + decay);
      src.connect(filter).connect(gain);
    }
    gain.gain.setValueAtTime(amount * level, t);
    gain.gain.exponentialRampToValueAtTime(0.0001, t + decay);
    gain.connect(output);
    if (tone) src.start(t);
    else src.start(t, Math.random() * 0.18);
    src.stop(t + decay);
  }
  if (slot === 2) {
    layer(1320, 0.18, 2);
    layer(970, 0.16, 2, 0.09);
    layer(590, 0.12, 0.3, 0.09, true);
  } else {
    layer(edge, 0.082, 1.8);
    layer(bass, length, 0.85, 0, true);
    layer(edge * 0.42, length * 1.8, 0.73, 0.015);
    layer(5400, 0.04, 0.45, 0.065);
    layer(edge * 0.6, length * 0.95, 0.26, 0.135);
  }
  if (hit) layer(1650, 0.065, 0.31, 0.045, true);
}
