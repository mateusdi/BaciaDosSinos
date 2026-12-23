import { items } from "/rules.js";

const $ = (id) => document.getElementById(id);
const modes = { 0: "Demolição", 1: "Solo", 2: "Duo", 5: "Squad" };
function element(tag, text, className = "") {
  const node = document.createElement(tag);
  node.textContent = text;
  node.className = className;
  return node;
}

export function setupLobby({ ws, send, lock }) {
  let me,
    roomCode,
    register = false,
    username,
    accountEnabled = false;
  let lastInventory = "",
    view = "",
    hideLog;
  const refresh = () => {
    send({ type: "rooms" });
    send({ type: "ranking" });
  };
  function connected() {
    $("connection").textContent = "Online";
    refresh();
  }
  if (ws.readyState === 1) connected();
  ws.addEventListener("open", connected);
  ws.addEventListener("close", () => {
    $("connection").textContent = "Desconectado";
    $("room").hidden = true;
    closeOverlay(false);
    $("chat").hidden = true;
  });
  $("refresh").onclick = refresh;
  $("nick").value = localStorage.getItem("nick") || "";
  $("code").value =
    location.pathname.match(/^\/s\/([a-f0-9]{8})$/i)?.[1] ||
    new URLSearchParams(location.search).get("room") ||
    "";
  function enter(type, code = $("code").value) {
    const name = $("nick").value.trim();
    localStorage.setItem("nick", name);
    $("message").textContent = "";
    send({
      type,
      name,
      code,
      mode: Number($("mode").value),
      title: $("title").value.trim(),
      private: $("private").checked,
    });
  }
  $("newRoom").onsubmit = (e) => {
    e.preventDefault();
    enter("create");
  };
  $("invite").onsubmit = (e) => {
    e.preventDefault();
    enter("join");
  };
  $("start").onclick = () => send({ type: "start" });
  function left() {
    $("room").hidden = true;
    roomCode = null;
    $("account").disabled = false;
    $("log").replaceChildren();
    closeOverlay(false);
    $("chat").hidden = true;
    refresh();
  }
  $("leave").onclick = () => {
    send({ type: "leave" });
    left();
  };
  $("leaveGame").addEventListener("click", left);
  $("copy").onclick = async () => {
    const url = new URL("/s/" + roomCode, location.origin);
    try {
      await navigator.clipboard.writeText(url.href);
      $("message").textContent = "Convite copiado";
    } catch {
      $("code").value = roomCode;
      $("message").textContent = "Compartilhe o código " + roomCode;
    }
  };
  function listRooms(rooms) {
    $("rooms").replaceChildren();
    if (!rooms.length)
      $("rooms").append(
        element(
          "p",
          "Nenhuma sala pública. Crie uma partida ou use um convite.",
          "row",
        ),
      );
    for (const r of rooms) {
      const row = element("div", "", "row"),
        name = element("div", r.title || r.code);
      name.append(element("small", modes[r.mode] + " · " + r.code));
      const join = element(
        "button",
        r.phase !== "lobby"
          ? "Em jogo"
          : r.code === roomCode
            ? "Na sala"
            : "Entrar",
      );
      join.disabled =
        r.phase !== "lobby" || r.count >= r.capacity || r.code === roomCode;
      join.onclick = () => enter("join", r.code);
      row.append(name, element("span", r.count + " / " + r.capacity), join);
      $("rooms").append(row);
    }
  }
  $("account").onclick = () => {
    if (username) {
      send({ type: "logout" });
      return;
    }
    $("authMessage").textContent = accountEnabled
      ? ""
      : "O servidor está em modo visitante.";
    $("login").showModal();
  };
  $("closeLogin").onclick = $("guest").onclick = () => $("login").close();
  $("login").onclose = () => {
    $("credentials").reset();
    if (register) $("switchAuth").click();
  };
  $("switchAuth").onclick = () => {
    register = !register;
    $("loginLabel").textContent = register ? "Login" : "Login ou e-mail";
    $("username").maxLength = register ? 24 : 254;
    $("username").placeholder = register ? "De 3 a 24 caracteres" : "Seu login ou e-mail";
    $("mailField").hidden = $("email").disabled = !register;
    $("nicknameField").hidden = $("nickname").disabled = !register;
    $("email").required = register;
    $("password").value = "";
    $("authTitle").textContent = $("authSubmit").textContent = register
      ? "Criar conta"
      : "Entrar";
    $("switchAuth").textContent = register ? "Já tenho conta" : "Criar conta";
    $("password").autocomplete = register ? "new-password" : "current-password";
    $("authMessage").textContent = "";
  };
  $("credentials").onsubmit = (e) => {
    e.preventDefault();
    send({
      type: register ? "register" : "login",
      name: $("username").value.trim(),
      email: register ? $("email").value.trim() : undefined,
      nickname: register ? $("nickname").value.trim() : undefined,
      password: $("password").value,
    });
    $("password").value = "";
  };
  function configure(m) {
    accountEnabled = m.accounts;
    $("credentials").hidden = $("switchAuth").hidden = !accountEnabled;
  }
  function closeOverlay(resume = true) {
    view = "";
    $("say").hidden = $("shop").hidden = true;
    $("text").value = "";
    document.body.classList.remove("overlay");
    if (resume) lock();
  }
  function openOverlay(next, team = false) {
    if (!$("lobby").hidden) return;
    document.body.classList.add("overlay");
    if (document.pointerLockElement) document.exitPointerLock();
    $("settings").hidden = true;
    view = next;
    $("shop").hidden = next !== "shop";
    $("say").hidden = next !== "chat";
    $("shopMessage").textContent = "";
    if (next === "chat") {
      $("chat").hidden = false;
      $("channel").value = team ? "team" : "all";
      $("text").focus();
    }
  }
  $("openShop").onclick = $("buy").onclick = () => openOverlay("shop");
  $("chatButton").onclick = () => openOverlay("chat");
  $("closeChat").onclick = () => closeOverlay();
  function resizeChat() {
    const viewport = window.visualViewport;
    if (!viewport) return;
    $("chat").style.setProperty("--visible-height", viewport.height + "px");
    $("chat").style.setProperty("--visible-top", viewport.offsetTop + "px");
  }
  window.visualViewport?.addEventListener("resize", resizeChat);
  window.visualViewport?.addEventListener("scroll", resizeChat);
  resizeChat();
  $("closeShop").onclick = () => closeOverlay();
  document.addEventListener(
    "keydown",
    (e) => {
      if (!$("lobby").hidden) return;
      if (view) {
        if (
          e.code === "Escape" ||
          (view === "shop" && e.code === "KeyB" && !e.repeat)
        ) {
          e.preventDefault();
          closeOverlay();
        }
        e.stopImmediatePropagation();
        return;
      }
      if (e.repeat || !document.pointerLockElement) return;
      if (["KeyB", "KeyY", "KeyU"].includes(e.code)) {
        e.preventDefault();
        e.stopImmediatePropagation();
        openOverlay(e.code === "KeyB" ? "shop" : "chat", e.code === "KeyU");
      }
    },
    true,
  );
  $("say").onsubmit = (e) => {
    e.preventDefault();
    const text = $("text").value.trim();
    if (text) send({ type: "chat", team: $("channel").value === "team", text });
    closeOverlay();
  };
  function shop(m) {
    const inventory = m.inventory || [];
    const key = [m.buySeconds, m.money, m.hp > 0, m.armor, ...inventory].join(
      ",",
    );
    if (key === lastInventory) return;
    lastInventory = key;
    $("cash").textContent =
      "$" +
      m.money +
      " · " +
      (m.buySeconds > 0 ? m.buySeconds + " s" : "Encerrada");
    $("items").replaceChildren();
    for (const item of items) {
      const owned =
        inventory.includes(item.id) || (item.id === "armor" && m.armor > 0);
      const button = element(
        "button",
        (Number.isInteger(item.slot) ? item.slot + 1 + " · " : "") + item.label,
      );
      button.append(
        element("span", owned ? "Equipado" : "$" + item.price, "price"),
      );
      button.disabled =
        owned || m.money < item.price || m.buySeconds <= 0 || m.hp <= 0;
      button.onclick = () => send({ type: "buy", item: item.id });
      $("items").append(button);
    }
  }
  for (const key of [
    "sensitivity",
    "sensitivityX",
    "sensitivityY",
    "quality",
    "volume",
  ]) {
    const input = $(key),
      saved = localStorage.getItem(key);
    if (saved !== null) {
      input.value = saved;
      input.dispatchEvent(new Event("change"));
    }
    const readout = element("output", "");
    if (input.type === "range") input.before(readout);
    input.oninput = () => {
      localStorage.setItem(key, input.value);
      readout.textContent = " · " + input.value;
    };
    input.oninput();
  }
  ws.addEventListener("message", (event) => {
    const m = JSON.parse(event.data);
    switch (m.type) {
      case "id":
        me = m.id;
        break;
      case "config":
        configure(m);
        break;
      case "account":
        username = m.name;
        $("adminBadge").hidden = $("adminHelp").hidden = !(
          username && m.admin === true
        );
        $("nick").disabled = !!username;
        $("nick").value = username || "";
        $("account").textContent = username
          ? username + " · Sair"
          : "Entrar ou cadastrar";
        $("login").close();
        refresh();
        break;
      case "ranking":
        $("ranking").replaceChildren();
        if (!m.rows.length)
          $("ranking").append(element("li", "Nenhum abate registrado"));
        m.rows.slice(0, 10).forEach((r, i) => {
          const li = element("li", "");
          li.append(
            element("span", i + 1 + ". " + r.name),
            element("b", r.kills),
          );
          $("ranking").append(li);
        });
        break;
      case "rooms":
        listRooms(m.rooms);
        break;
      case "lobby":
        roomCode = m.code;
        $("account").disabled = true;
        $("room").hidden = false;
        $("roster").textContent =
          modes[m.mode] +
          " · " +
          roomCode +
          " · " +
          m.players.map((p) => p[1]).join(", ");
        $("start").hidden = m.host !== me;
        $("room").scrollIntoView({ block: "nearest" });
        break;
      case "state":
        shop(m);
        break;
      case "start":
        $("log").replaceChildren();
        $("chat").hidden = false;
        break;
      case "end":
        closeOverlay(false);
        $("chat").hidden = true;
        refresh();
        break;
      case "error":
        $(
          $("login").open
            ? "authMessage"
            : view === "shop"
              ? "shopMessage"
              : "message",
        ).textContent = m.message;
        break;
      case "chat":
        $("log").append(
          element("div", (m.team ? "[Equipe] " : "") + m.name + " › " + m.text),
        );
        if ($("log").childElementCount > 5) $("log").firstElementChild.remove();
        clearTimeout(hideLog);
        hideLog = setTimeout(() => $("log").replaceChildren(), 12000);
        break;
    }
  });
}
