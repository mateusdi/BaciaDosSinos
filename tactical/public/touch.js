// Independent pointer captures let the player walk, turn and fire simultaneously.
export function setupTouch({
  canvas,
  keys,
  look,
  trigger,
  aim,
  cycle,
  action,
  cancel,
}) {
  if (!matchMedia("(pointer: coarse)").matches && !navigator.maxTouchPoints)
    return false;
  document.body.classList.add("touch");
  const hud = document.getElementById("hud");
  const settings = document.getElementById("settings");
  const layer = document.createElement("div");
  layer.id = "touchInput";
  const style = document.createElement("style");
  style.textContent = `
    body.touch canvas,#touchInput *{touch-action:none;user-select:none;-webkit-user-select:none;-webkit-touch-callout:none}
    body.touch #touchInput{position:absolute;inset:0;pointer-events:none}
    body.overlay #touchInput,#hud:has(#settings:not([hidden])) #touchInput{display:none}
    #touchInput #stick{position:absolute;left:max(18px,env(safe-area-inset-left));bottom:max(26px,env(safe-area-inset-bottom));width:clamp(92px,21vmin,130px);aspect-ratio:1;border-radius:50%;background:#0d151e77;border:2px solid #e6fffe73;pointer-events:auto;display:grid;place-items:center}
    #stick i{border-radius:50%;width:44%;aspect-ratio:1;background:#e2edee75;box-shadow:0 2px 8px #0005}
    #touchInput #actions{display:grid;grid-template-columns:repeat(4,51px);gap:5px;position:absolute;right:max(14px,env(safe-area-inset-right));bottom:max(14px,env(safe-area-inset-bottom))}
    #actions button.touchKey{pointer-events:auto;min-width:0;padding:0;min-height:46px;border-radius:13px;color:#fff;letter-spacing:0;font:600 11px system-ui;background:#14232cbc;border:1px solid #cedde678;box-shadow:none}
    #actions .touchKey[data-action="fire"]{grid-column:span 2;background:#8b3f28d9;font-size:15px}
    #actions .touchKey[data-action="use"]{grid-column:span 2}
    #actions .touchKey.down{background:#c8e85d;color:black}
    @media(max-width:500px){#touchInput #actions{grid-template-columns:repeat(3,53px);right:8px}#touchInput #stick{left:9px}}
  `;
  document.head.append(style);
  const stick = document.createElement("div"),
    thumb = document.createElement("i");
  stick.id = "stick";
  stick.appendChild(thumb);
  const buttons = document.createElement("div");
  buttons.id = "actions";
  layer.append(stick, buttons);
  hud.append(layer);
  const active = new Map();
  const playing = () =>
    hud.hidden === false &&
    settings.hidden &&
    !document.body.classList.contains("overlay");
  function register(node, begin, move, finish) {
    node.addEventListener("pointerdown", (e) => {
      if (!playing() || active.has(node)) return;
      e.preventDefault();
      node.setPointerCapture(e.pointerId);
      active.set(node, e.pointerId);
      begin(e);
    });
    node.addEventListener("pointermove", (e) => {
      if (active.get(node) === e.pointerId) move(e);
    });
    function release(e) {
      if (active.get(node) !== e.pointerId) return;
      active.delete(node);
      finish();
    }
    for (const kind of ["pointerup", "pointercancel", "lostpointercapture"])
      node.addEventListener(kind, release);
  }
  let x, y;
  function startLook(e) {
    x = e.clientX;
    y = e.clientY;
  }
  function pan(e) {
    look((e.clientX - x) * 1.95, (e.clientY - y) * 1.95);
    startLook(e);
  }
  register(canvas, startLook, pan, () => {});
  function steer(e) {
    const rect = stick.getBoundingClientRect(),
      r = rect.width / 2;
    const dx = e.clientX - rect.left - r,
      dy = e.clientY - rect.top - r;
    const scale = Math.min(1, (r * 0.65) / Math.max(1, Math.hypot(dx, dy)));
    thumb.style.transform =
      "translate(" + dx * scale + "px," + dy * scale + "px)";
    for (const [key, value] of [
      ["KeyA", -dx],
      ["KeyD", dx],
      ["KeyW", -dy],
      ["KeyS", dy],
    ]) {
      if (value > r * 0.26) keys.add(key);
      else keys.delete(key);
    }
  }
  function center() {
    thumb.style.transform = "";
    for (const key of ["KeyA", "KeyD", "KeyW", "KeyS"]) keys.delete(key);
  }
  register(stick, steer, steer, center);
  for (const [id, label] of [
    ["KeyG", "Frag"],
    ["KeyF", "Flash"],
    ["KeyH", "Fumaça"],
    ["KeyV", "Falar"],
    ["cycle", "Arma"],
    ["KeyR", "Recar."],
    ["use", "Usar E"],
    ["aim", "Mira"],
    ["fire", "Atirar"],
  ]) {
    const button = document.createElement("button");
    button.dataset.action = id;
    button.textContent = label;
    button.className = "touchKey";
    buttons.append(button);
    function press(down) {
      button.classList.toggle("down", down);
      if (id === "fire") trigger(down);
      else if (id === "aim") aim(down);
      else if (id === "use") down ? keys.add("KeyE") : keys.delete("KeyE");
      else if (id === "cycle") {
        if (down) cycle();
      } else action(id, down);
    }
    let ax, ay;
    register(
      button,
      (e) => {
        ax = e.clientX;
        ay = e.clientY;
        press(true);
      },
      (e) => {
        if (id === "fire" || id === "aim") {
          look((e.clientX - ax) * 1.95, (e.clientY - ay) * 1.95);
          ax = e.clientX;
          ay = e.clientY;
        }
      },
      () => press(false),
    );
  }
  function reset(event) {
    if (
      playing() &&
      !document.hidden &&
      event?.type !== "blur" &&
      event?.type !== "orientationchange"
    )
      return;
    for (const [node, id] of active)
      if (node.hasPointerCapture(id)) node.releasePointerCapture(id);
    active.clear();
    center();
    cancel();
    for (const b of buttons.children) b.classList.remove("down");
  }
  const observer = new MutationObserver(reset);
  for (const node of [settings, document.body, hud])
    observer.observe(node, {
      attributes: true,
      attributeFilter: ["class", "hidden"],
    });
  document.addEventListener("visibilitychange", reset);
  window.addEventListener("blur", reset);
  window.addEventListener("orientationchange", reset);
  return true;
}
