const COPY = {
  zh: {
    title: "FizzBox — 轮到你了，还告诉你在等什么",
    description:
      "Mac 桌面上的 1:1 OLED 小方屏：实时 Agent 状态、本地 Quota / Token 看板、原生 Liquid Glass、EN / 中切换与 iPhone 局域网副屏。",
    toggle: "EN",
    toggleLabel: "Switch to English",
  },
  en: {
    title: "FizzBox — It’s your turn. And you know what for.",
    description:
      "A 1:1 OLED display for your Mac with live agent status, local Quota / Token dashboards, native Liquid Glass, an EN / 中 switch, and a LAN iPhone mirror.",
    toggle: "中文",
    toggleLabel: "切换为中文",
  },
};

const STORAGE_KEY = "fizzbox-lang";

function setMetaContent(selector, value) {
  document.querySelectorAll(selector).forEach((node) => node.setAttribute("content", value));
}

function applyLanguage(lang, persist) {
  const copy = COPY[lang];
  document.documentElement.dataset.lang = lang;
  document.documentElement.lang = lang === "zh" ? "zh-CN" : "en";
  document.title = copy.title;
  setMetaContent('meta[name="description"]', copy.description);
  setMetaContent('meta[property="og:description"]', copy.description);
  setMetaContent('meta[name="twitter:description"]', copy.description);
  setMetaContent('meta[property="og:title"]', copy.title);
  setMetaContent('meta[name="twitter:title"]', copy.title);
  setMetaContent('meta[property="og:locale"]', lang === "zh" ? "zh_CN" : "en_US");

  document.querySelectorAll("[data-lang-toggle]").forEach((button) => {
    button.textContent = copy.toggle;
    button.setAttribute("aria-label", copy.toggleLabel);
  });

  updateThemeButtonLabel();

  if (persist) {
    try {
      window.localStorage.setItem(STORAGE_KEY, lang);
    } catch {}
  }
}

function initialLanguage() {
  const param = new URLSearchParams(window.location.search).get("lang");
  if (param === "zh" || param === "en") return param;

  try {
    const stored = window.localStorage.getItem(STORAGE_KEY);
    if (stored === "zh" || stored === "en") return stored;
  } catch {}

  return "zh";
}

document.addEventListener("click", (event) => {
  const toggle = event.target.closest("[data-lang-toggle]");
  if (toggle) {
    const next = document.documentElement.dataset.lang === "en" ? "zh" : "en";
    applyLanguage(next, true);
    return;
  }

  const themeToggle = event.target.closest("[data-theme-toggle]");
  if (themeToggle) {
    applyTheme(currentTheme() === "light" ? "dark" : "light", true);
  }
});

applyLanguage(initialLanguage(), false);

const THEME_KEY = "fizzbox-theme";
const AGENT_ICONS = {
  claude: "/fizzbox/agents/claude-color.webp",
  codex: "/fizzbox/agents/codex.webp",
  cursor: "/fizzbox/agents/cursor.webp",
  antigravity: "/fizzbox/agents/antigravity-color.webp",
};

const LIVE_CONFIG = {
  "hero-flip": {
    kind: "flip",
    agent: "claude",
    tag: "T3",
    duration: "18m so far",
    dots: 3,
    activeDot: 1,
    urgentDot: 2,
    status: "yourTurn",
    accent: "#FF6A2B",
    words: ["your", "turn."],
    project: "frontend / 2d",
    title: "迁移测试环境的数据库",
    prompt: "要在 staging 执行迁移吗？",
    label: "FizzBox 正在 your turn. 与 allow. 两个状态之间自动翻面",
  },
  "hero-allow": {
    kind: "allow",
    agent: "claude",
    tag: "T3",
    duration: "18m so far",
    dots: 3,
    activeDot: 1,
    urgentDot: 2,
    status: "yourTurn",
    accent: "#FF6A2B",
    words: ["your", "turn."],
    title: "迁移测试环境的数据库",
    prompt: "要在 staging 执行迁移吗？",
    label: "FizzBox 翻到 allow. 一面，显示等待批准的原因",
  },
  "on-it": {
    kind: "card",
    agent: "claude",
    tag: "T3",
    duration: "2m so far",
    dots: 3,
    activeDot: 0,
    urgentDot: 1,
    status: "onIt",
    accent: "#9D9BFF",
    words: ["on", "it."],
    project: "fizzbox",
    title: "聊天本地优先缓存",
    label: "FizzBox 的 on it. 工作状态，星花正在旋转",
  },
  "your-turn-orange": {
    kind: "orange",
    projectTag: "FRONTEND / 2D",
    time: "14:32",
    title: "迁移测试环境的数据库",
    label: "FizzBox 的 your turn. 橙色强提醒状态",
  },
  "all-set": {
    kind: "card",
    agent: "cursor",
    tag: "T3",
    duration: "took 42m",
    dots: 1,
    activeDot: 0,
    status: "allSet",
    accent: "#7FE65A",
    words: ["all", "set."],
    project: "release-notes",
    title: "发布更新说明",
    label: "FizzBox 的 all set. 完成状态，星花正在呼吸",
  },
  "native-glass": {
    kind: "glass",
    agent: "claude",
    tag: "T3",
    duration: "2m so far",
    dots: 3,
    activeDot: 0,
    urgentDot: 1,
    status: "onIt",
    accent: "#9D9BFF",
    words: ["on", "it."],
    project: "fizzbox",
    title: "聊天本地优先缓存",
    label: "原生玻璃表壳的 FizzBox 方屏和悬停控制条",
  },
  phone: {
    kind: "phone",
    projectTag: "FRONTEND / 2D",
    time: "09:41",
    title: "迁移测试环境的数据库",
    label: "iPhone 副屏上的 your turn. 强提醒",
  },
};

const MINI = {
  fireflies: {
    label: "萤火虫画面：黑暗草地和缓慢飞行的光点。",
    top: '<span class="star">✳</span>2 ask you',
    topRight: '<span class="mini-green">4 aglow</span>',
    bottom: "",
  },
  "agent-weather": {
    label: "Agent 天气画面：像素雨和当前时间。",
    top: '<span class="star">✳</span>2 ask you',
    topRight: "",
    bottom: '<span class="mini-clock" data-mini-clock>14:32</span><span class="mini-accent" aria-hidden="true">◌</span>',
  },
  sokoban: {
    label: "推箱子画面：三个小型推箱子关卡。",
    top: '<span class="mini-muted" data-mini-clock>14:32</span>',
    topRight: '<span class="mini-green">3 pushing</span>',
    bottom: '<span class="mini-accent">2 asks you</span>',
  },
  aquarium: {
    label: "鱼缸画面：纯黑背景里的像素鱼和水草。",
    top: '<span class="mini-muted" data-mini-clock>14:32</span>',
    topRight: '<span class="mini-muted">10 fish</span>',
    bottom: "",
  },
  garden: {
    label: "花园画面：像素花朵生长，显示 9 个已完成会话。",
    top: '<span class="mini-muted" data-mini-clock>14:32</span>',
    topRight: '<span class="mini-muted" data-mini-date>Nov 7</span>',
    bottom: '<span class="mini-count">9 grown<small>2 asked you</small></span>',
  },
  sky: {
    label: "天空画面：蓝黑点阵天空和当前时间。",
    top: '<span class="mini-muted">daylight</span>',
    topRight: "",
    bottom: '<span class="mini-clock" data-mini-clock>14:32</span>',
  },
  lava: {
    label: "熔岩灯画面：橙色暖光团在暗色点阵中缓慢移动。",
    top: '<span class="mini-muted" data-mini-clock>14:32</span>',
    topRight: '<span class="mini-green">cpu 34%</span>',
    bottom: "",
  },
  matrix: {
    label: "代码雨画面：绿色字符在黑色点阵上落下。",
    top: '<span class="star" style="color:var(--green)">✳</span>quiet',
    topRight: '<span class="mini-muted" data-mini-clock>14:32</span>',
    bottom: "",
  },
  clock: {
    label: "时钟画面：大号数字时间、日期和花形图案。",
  },
};

const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const canvasEntries = [];
const canvasInfo = new WeakMap();
let canvasObserver = null;
let canvasFrame = null;
let resizeFrame = null;
let clockTimer = null;
let clockNodes = { hours: [], minutes: [], weekday: [], date: [], miniClock: [], miniDate: [] };

function currentTheme() {
  return document.documentElement.dataset.theme === "light" ? "light" : "dark";
}

function updateThemeButtonLabel() {
  const isZh = document.documentElement.dataset.lang !== "en";
  const next = currentTheme() === "light" ? "dark" : "light";
  const label = isZh
    ? next === "light"
      ? "切换到浅色模式"
      : "切换到深色模式"
    : next === "light"
      ? "Switch to light mode"
      : "Switch to dark mode";

  document.querySelectorAll("[data-theme-toggle]").forEach((button) => {
    button.setAttribute("aria-label", label);
    button.setAttribute("title", label);
  });
}

function applyTheme(theme, persist) {
  const next = theme === "light" ? "light" : "dark";
  document.documentElement.dataset.theme = next;
  setMetaContent('meta[name="theme-color"]', next === "light" ? "#f5efe4" : "#000000");
  updateThemeButtonLabel();

  if (persist) {
    try {
      window.localStorage.setItem(THEME_KEY, next);
    } catch {}
  }
}

function flowerSVG(color, className = "") {
  let lines = "";
  for (let index = 0; index < 8; index += 1) {
    const angle = (index * Math.PI) / 4;
    const x1 = 50 + Math.cos(angle) * 15;
    const y1 = 50 + Math.sin(angle) * 15;
    const x2 = 50 + Math.cos(angle) * 43;
    const y2 = 50 + Math.sin(angle) * 43;
    lines += `<line x1="${x1.toFixed(2)}" y1="${y1.toFixed(2)}" x2="${x2.toFixed(2)}" y2="${y2.toFixed(2)}" stroke="${color}" stroke-width="14.5" stroke-linecap="round"/>`;
  }
  return `<svg class="live-flower ${className}" viewBox="0 0 100 100" aria-hidden="true">${lines}<circle cx="50" cy="50" r="8.5" fill="${color}"/></svg>`;
}

function agentMarkup(config) {
  const icon = AGENT_ICONS[config.agent];
  return `<span class="live-agent">${icon ? `<img src="${icon}" alt="">` : ""}${config.tag ? `<span class="live-pill">${config.tag}</span>` : ""}</span>`;
}

function dotsMarkup(config) {
  if (!config.dots) return "";
  return `<span class="live-dots">${Array.from({ length: config.dots }, (_, index) => {
    const classes = [index === config.activeDot ? "is-active" : "", index === config.urgentDot ? "is-urgent" : ""]
      .filter(Boolean)
      .join(" ");
    return `<i class="${classes}"></i>`;
  }).join("")}</span>`;
}

function topBar(config) {
  return `<div class="live-top">${agentMarkup(config)}<span class="live-duration">${config.duration}</span>${dotsMarkup(config)}</div>`;
}

function heroBlock(config) {
  const animation = config.status === "onIt" ? "is-spinning" : "is-pulsing";
  return `<div class="live-mid"><div class="live-hero"><div class="live-words"><span class="live-word-top">${config.words[0]}</span><span class="live-word-bottom">${config.words[1]}</span></div>${flowerSVG(config.accent, animation)}</div></div>`;
}

function footBlock(config) {
  return `<div class="live-foot">${config.project ? `<span class="live-project">${config.project}</span>` : ""}<span class="live-title">${config.title}</span></div>`;
}

function backFaceMarkup(config) {
  return `<div class="live-face live-face--back"><div class="live-mid"><div class="live-allow-row"><span class="live-allow">allow.</span>${flowerSVG("#FF6A2B", "is-pulsing")}</div><p class="live-prompt">${config.prompt}</p></div><div class="live-foot"><span class="live-title">${config.title}</span></div></div>`;
}

function orangeScreenMarkup(config, isPhone = false) {
  return `<div class="live-screen live-screen--orange${isPhone ? " live-screen--phone" : ""}"><div class="live-top"><span class="live-orange-mark"><span class="live-orange-star" aria-hidden="true">✳</span><span class="live-orange-tag">${config.projectTag}</span></span><span class="live-duration">${config.time}</span></div><div class="live-mid"><div class="live-hero"><div class="live-words"><span class="live-word-top">your</span><span class="live-word-bottom">turn.</span></div></div></div><div class="live-foot"><div class="live-title-row"><span class="live-title">${config.title}</span><span class="live-caret" aria-hidden="true"></span></div></div></div>`;
}

function clockScreenMarkup() {
  return `<div class="live-screen live-screen--clock"><div class="live-top"><span class="live-mini-star" aria-hidden="true">✳</span><span class="live-duration">no sessions</span></div><div class="live-clock-row"><div class="live-clock-stack"><span data-clock-hours>14</span><span class="live-clock-minutes" data-clock-minutes>32</span></div>${flowerSVG("#353D4B", "live-clock-flower")}</div><div class="live-clock-date"><b data-clock-weekday>Fri</b><span data-clock-date>Nov 7</span></div></div>`;
}

function dockMarkup() {
  return `<div class="live-dock" aria-hidden="true"><span><svg viewBox="0 0 24 24" fill="none"><path d="M15 5 8 12l7 7" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><svg viewBox="0 0 24 24" fill="none"><path d="m9 5 7 7-7 7" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><svg viewBox="0 0 24 24" fill="none"><rect x="4.5" y="5.5" width="15" height="10" rx="2.4" stroke="currentColor" stroke-width="1.6"/><path d="M8 19.2h8" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/></svg></span><span class="is-active"><svg viewBox="0 0 24 24" fill="none"><circle cx="12" cy="12" r="7.6" stroke="currentColor" stroke-width="1.6"/><path d="M9 10.2h.01M15 10.2h.01M9.2 14c.8 1 1.7 1.5 2.8 1.5s2-.5 2.8-1.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg></span><span><svg viewBox="0 0 24 24" fill="none"><path d="M7 17 17 7M9 7h8v8" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span></div>`;
}

function liveScreenMarkup(config) {
  if (config.kind === "flip") {
    return `<div class="live-screen live-screen--flip" style="--accent:${config.accent}">${topBar(config)}<div class="live-stage"><div class="live-face live-face--front">${heroBlock(config)}${footBlock(config)}</div>${backFaceMarkup(config)}</div></div>`;
  }

  if (config.kind === "allow") {
    return `<div class="live-screen live-screen--allow" style="--accent:${config.accent}">${topBar(config)}<div class="live-stage">${backFaceMarkup(config)}</div></div>`;
  }

  if (config.kind === "card" || config.kind === "glass") {
    return `<div class="live-screen" style="--accent:${config.accent}">${topBar(config)}${heroBlock(config)}${footBlock(config)}</div>`;
  }

  if (config.kind === "orange") {
    return orangeScreenMarkup(config);
  }

  if (config.kind === "phone") {
    return orangeScreenMarkup(config, true);
  }

  return clockScreenMarkup();
}

function miniMarkup(key) {
  if (key === "clock") {
    return `<div class="live-screen live-screen--mini live-screen--clock-mini"><div class="mini-ui"><div class="mini-row"><div class="mini-label"><span class="star" style="color:#7f97b3">✳</span>no sessions</div></div><div class="mini-clockrow"><div class="mini-clockstack"><span data-clock-hours>14</span><span data-clock-minutes>32</span></div><span class="mini-clockflower" aria-hidden="true">✳</span></div><div class="mini-date"><b data-clock-weekday>Fri</b> <span data-clock-date>Nov 7</span></div></div></div>`;
  }

  const config = MINI[key];
  return `<div class="live-screen live-screen--mini"><canvas class="mini-canvas" aria-hidden="true"></canvas><div class="mini-ui"><div class="mini-row"><div class="mini-label">${config.top || ""}</div><div>${config.topRight || ""}</div></div><div class="mini-row mini-row--bottom"><div>${config.bottom || ""}</div></div></div></div>`;
}

function mountLiveDevice(node) {
  const key = node.dataset.live;
  const config = LIVE_CONFIG[key];
  if (!config) return;

  const mount = document.createElement("div");
  mount.className = config.kind === "glass" ? "live-mount live-mount--glass" : "live-mount";
  const glassClass = config.kind === "glass" ? " live-cube--glass" : "";
  const label = config.label || "FizzBox live screen";
  mount.innerHTML = `<div class="live-cube${glassClass}" role="img" aria-label="${label}">${liveScreenMarkup(config)}</div>${config.kind === "glass" ? dockMarkup() : ""}`;
  const caption = node.querySelector(":scope > figcaption");
  if (caption) node.insertBefore(mount, caption);
  else node.append(mount);
  node.classList.add("is-live");

  const fallback = node.querySelector(".live-fallback");
  if (fallback) fallback.setAttribute("aria-hidden", "true");
}

function mountMini(node) {
  const key = node.dataset.liveMini;
  const config = MINI[key];
  if (!config) return;

  const mount = document.createElement("div");
  mount.className = "live-mount";
  mount.innerHTML = `<div class="live-cube" role="img" aria-label="${config.label}">${miniMarkup(key)}</div>`;
  const caption = node.querySelector(":scope > figcaption");
  if (caption) node.insertBefore(mount, caption);
  else node.append(mount);
  node.classList.add("is-live");

  const fallback = node.querySelector(".live-fallback");
  if (fallback) fallback.setAttribute("aria-hidden", "true");

  const canvas = mount.querySelector("canvas");
  if (canvas) registerCanvas(canvas, key);
}

function initLiveScreens() {
  document.querySelectorAll("[data-live]").forEach(mountLiveDevice);
  document.querySelectorAll("[data-live-mini]").forEach(mountMini);

  canvasEntries.forEach((entry) => {
    if (resizeCanvas(entry)) drawCanvas(entry, 2.4);
  });

  if (!("IntersectionObserver" in window)) {
    canvasEntries.forEach((entry) => {
      entry.visible = true;
      if (resizeCanvas(entry)) drawCanvas(entry, reducedMotion ? 2.4 : performance.now() / 1000);
    });
    ensureCanvasLoop();
    return;
  }

  canvasObserver = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        const info = canvasInfo.get(entry.target);
        if (!info) return;
        info.visible = entry.isIntersecting;
        if (entry.isIntersecting) {
          if (resizeCanvas(info)) drawCanvas(info, reducedMotion ? 2.4 : performance.now() / 1000);
        }
      });
      ensureCanvasLoop();
    },
    { rootMargin: "180px 0px" }
  );

  canvasEntries.forEach((entry) => canvasObserver.observe(entry.canvas));
}

function registerCanvas(canvas, key) {
  const entry = {
    canvas,
    key,
    ctx: canvas.getContext("2d"),
    visible: false,
    last: 0,
    width: 0,
    height: 0,
    dpr: 1,
    gradients: {},
  };
  canvasEntries.push(entry);
  canvasInfo.set(canvas, entry);
}

function resizeCanvas(entry) {
  const rect = entry.canvas.getBoundingClientRect();
  if (rect.width < 2 || rect.height < 2) return false;

  const dpr = Math.min(2, window.devicePixelRatio || 1);
  const pixelWidth = Math.max(1, Math.round(rect.width * dpr));
  const pixelHeight = Math.max(1, Math.round(rect.height * dpr));

  if (entry.canvas.width !== pixelWidth || entry.canvas.height !== pixelHeight) {
    entry.canvas.width = pixelWidth;
    entry.canvas.height = pixelHeight;
    entry.gradients = {};
  }

  entry.width = rect.width;
  entry.height = rect.height;
  entry.dpr = dpr;
  entry.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return true;
}

function drawCanvas(entry, time) {
  const draw = DRAWERS[entry.key];
  if (!draw) return;
  entry.ctx.setTransform(entry.dpr, 0, 0, entry.dpr, 0, 0);
  entry.ctx.clearRect(0, 0, entry.width, entry.height);
  draw(entry.ctx, entry.width, entry.height, time, entry.gradients);
}

function ensureCanvasLoop() {
  if (reducedMotion || document.hidden || canvasFrame !== null) return;
  if (!canvasEntries.some((entry) => entry.visible)) return;
  canvasFrame = window.requestAnimationFrame(canvasTick);
}

function canvasTick(now) {
  canvasFrame = null;
  if (document.hidden) return;
  let hasVisible = false;

  canvasEntries.forEach((entry) => {
    if (!entry.visible) return;
    hasVisible = true;
    if (now - entry.last < 31) return;
    entry.last = now;
    drawCanvas(entry, now / 1000);
  });

  if (hasVisible) canvasFrame = window.requestAnimationFrame(canvasTick);
}

window.addEventListener("resize", () => {
  if (resizeFrame !== null) return;
  resizeFrame = window.requestAnimationFrame(() => {
    resizeFrame = null;
    canvasEntries.forEach((entry) => {
      if (!entry.visible) return;
      if (resizeCanvas(entry)) drawCanvas(entry, reducedMotion ? 2.4 : performance.now() / 1000);
    });
  });
});

function updateClocks() {
  const now = new Date();
  const hours = String(now.getHours()).padStart(2, "0");
  const minutes = String(now.getMinutes()).padStart(2, "0");
  const weekday = WEEKDAYS[now.getDay()];
  const date = `${MONTHS[now.getMonth()]} ${now.getDate()}`;

  clockNodes.hours.forEach((node) => {
    node.textContent = hours;
  });
  clockNodes.minutes.forEach((node) => {
    node.textContent = minutes;
  });
  clockNodes.weekday.forEach((node) => {
    node.textContent = weekday;
  });
  clockNodes.date.forEach((node) => {
    node.textContent = date;
  });
  clockNodes.miniClock.forEach((node) => {
    node.textContent = `${hours}:${minutes}`;
  });
  clockNodes.miniDate.forEach((node) => {
    node.textContent = date;
  });
}

function cacheClockNodes() {
  clockNodes = {
    hours: [...document.querySelectorAll("[data-clock-hours]")],
    minutes: [...document.querySelectorAll("[data-clock-minutes]")],
    weekday: [...document.querySelectorAll("[data-clock-weekday]")],
    date: [...document.querySelectorAll("[data-clock-date]")],
    miniClock: [...document.querySelectorAll("[data-mini-clock]")],
    miniDate: [...document.querySelectorAll("[data-mini-date]")],
  };
}

function scheduleClockTick() {
  if (document.hidden) return;
  if (clockTimer !== null) window.clearTimeout(clockTimer);
  const now = new Date();
  const delay = (60 - now.getSeconds()) * 1000 - now.getMilliseconds() + 50;
  clockTimer = window.setTimeout(() => {
    clockTimer = null;
    updateClocks();
    scheduleClockTick();
  }, delay);
}

function hash(value) {
  const result = Math.sin(value * 127.1 + 311.7) * 43758.5453;
  return result - Math.floor(result);
}

function roundedRect(ctx, x, y, width, height, radius) {
  if (typeof ctx.roundRect === "function") {
    ctx.beginPath();
    ctx.roundRect(x, y, width, height, radius);
    return;
  }
  const r = Math.min(radius, width / 2, height / 2);
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + width, y, x + width, y + height, r);
  ctx.arcTo(x + width, y + height, x, y + height, r);
  ctx.arcTo(x, y + height, x, y, r);
  ctx.arcTo(x, y, x + width, y, r);
  ctx.closePath();
}

function cachedLinearGradient(ctx, cache, key, coords, stops) {
  if (!cache[key]) {
    const gradient = ctx.createLinearGradient(...coords);
    for (const [offset, color] of stops) gradient.addColorStop(offset, color);
    cache[key] = gradient;
  }
  return cache[key];
}

function cachedRadialGradient(ctx, cache, key, coords, stops) {
  if (!cache[key]) {
    const gradient = ctx.createRadialGradient(...coords);
    for (const [offset, color] of stops) gradient.addColorStop(offset, color);
    cache[key] = gradient;
  }
  return cache[key];
}

function cachedDotGridPath(cache, key, width, height, radiusScale) {
  if (!cache[key]) {
    const padding = Math.min(width, height) * 0.075;
    const cols = 22;
    const rows = 20;
    const cellWidth = (width - padding * 2) / cols;
    const cellHeight = (height - padding * 2) / rows;
    const radius = Math.min(cellWidth, cellHeight) * radiusScale;
    const path = new Path2D();
    for (let row = 0; row < rows; row += 1) {
      for (let col = 0; col < cols; col += 1) {
        const x = padding + (col + 0.5) * cellWidth;
        const y = padding + (row + 0.5) * cellHeight;
        path.moveTo(x + radius, y);
        path.arc(x, y, radius, 0, Math.PI * 2);
      }
    }
    cache[key] = path;
  }
  return cache[key];
}

function drawWeather(ctx, width, height, time, cache) {
  ctx.fillStyle = "#060608";
  ctx.fillRect(0, 0, width, height);

  const padding = Math.min(width, height) * 0.075;
  const cols = 22;
  const rows = 20;
  const cellWidth = (width - padding * 2) / cols;
  const cellHeight = (height - padding * 2) / rows;
  const radius = Math.min(cellWidth, cellHeight) * 0.31;
  const palette = ["#4E7BFF", "#39C9FF", "#E39BFF", "#FF6A2B"];
  const colX = new Array(cols);
  const colHead = new Array(cols);
  const rowY = new Array(rows);

  for (let col = 0; col < cols; col += 1) {
    const speed = 5 + ((col * 7) % 5) * 1.3;
    const offset = ((col * 13 + 5) % 19) * 1.1;
    colX[col] = padding + (col + 0.5) * cellWidth;
    colHead[col] = ((time * speed + offset) % (rows + 4)) - 2;
  }
  for (let row = 0; row < rows; row += 1) {
    rowY[row] = padding + (row + 0.5) * cellHeight;
  }

  ctx.fillStyle = "rgba(255,255,255,0.045)";
  ctx.fill(cachedDotGridPath(cache, "weather-grid", width, height, 0.31));

  for (let row = 0; row < rows; row += 1) {
    for (let col = 0; col < cols; col += 1) {
      const distance = colHead[col] - row;
      if (distance >= 0 && distance <= 4.2) {
        const alpha = Math.pow(1 - distance / 4.2, 1.2);
        ctx.globalAlpha = 0.22 + alpha * 0.78;
        ctx.fillStyle = palette[(col + row) % palette.length];
        ctx.beginPath();
        ctx.arc(colX[col], rowY[row], radius * (0.72 + alpha * 0.4), 0, Math.PI * 2);
        ctx.fill();
        ctx.globalAlpha = 1;
      }
    }
  }

  for (let index = 0; index < 3; index += 1) {
    const progress = (time * 0.45 + index * 0.31) % 1;
    const x = width * (0.24 + index * 0.24);
    const y = height * 0.87;
    ctx.strokeStyle = `rgba(120, 180, 255, ${0.22 * (1 - progress)})`;
    ctx.lineWidth = Math.max(1, width * 0.003);
    ctx.beginPath();
    ctx.arc(x, y, progress * width * 0.09, 0, Math.PI * 2);
    ctx.stroke();
  }
}

function drawFireflies(ctx, width, height, time, cache) {
  const sky = cachedLinearGradient(ctx, cache, "sky", [0, 0, 0, height], [
    [0, "#04050a"],
    [1, "#070705"],
  ]);
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, width, height);

  for (let index = 0; index < 26; index += 1) {
    const x = hash(index * 3 + 1) * width;
    const y = hash(index * 7 + 2) * height * 0.56;
    const alpha = 0.18 + 0.42 * (0.5 + 0.5 * Math.sin(time * 1.7 + index));
    ctx.fillStyle = `rgba(255,255,255,${alpha})`;
    ctx.beginPath();
    ctx.arc(x, y, 0.6 + hash(index) * 1.2, 0, Math.PI * 2);
    ctx.fill();
  }

  const moonX = width * 0.82;
  const moonY = height * 0.18;
  const moon = cachedRadialGradient(ctx, cache, "moon", [moonX, moonY, 0, moonX, moonY, width * 0.18], [
    [0, "rgba(255,240,200,0.9)"],
    [0.2, "rgba(255,230,170,0.35)"],
    [1, "rgba(255,230,170,0)"],
  ]);
  ctx.fillStyle = moon;
  ctx.beginPath();
  ctx.arc(moonX, moonY, width * 0.18, 0, Math.PI * 2);
  ctx.fill();

  const ground = height * 0.94;
  ctx.strokeStyle = "#1f4a20";
  ctx.lineWidth = Math.max(1, width * 0.006);
  for (let index = 0; index < 28; index += 1) {
    const x = ((index + 0.5) / 28) * width + (hash(index) - 0.5) * width * 0.03;
    const bladeHeight = height * (0.08 + hash(index + 10) * 0.18);
    const sway = Math.sin(time * 1.2 + index) * width * 0.012;
    ctx.beginPath();
    ctx.moveTo(x, ground);
    ctx.quadraticCurveTo(x + sway, ground - bladeHeight * 0.55, x + sway * 1.6, ground - bladeHeight);
    ctx.stroke();
  }

  for (let index = 0; index < 7; index += 1) {
    const x = width * (0.15 + 0.7 * (0.5 + 0.42 * Math.sin(time * (0.42 + 0.06 * index) + index * 1.9)));
    const y = height * (0.35 + 0.35 * (0.5 + 0.42 * Math.cos(time * (0.55 + 0.05 * index) + index * 1.3)));
    const color = index % 3 === 0 ? "#FFB347" : index % 3 === 1 ? "#8EE66A" : "#C48BFF";
    const glow = ctx.createRadialGradient(x, y, 0, x, y, width * 0.07);
    glow.addColorStop(0, color);
    glow.addColorStop(0.24, `${color}88`);
    glow.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = glow;
    ctx.beginPath();
    ctx.arc(x, y, width * 0.07, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = "#fff8e8";
    ctx.beginPath();
    ctx.arc(x, y, width * (0.008 + 0.004 * hash(index)), 0, Math.PI * 2);
    ctx.fill();
  }
}

function drawSokoban(ctx, width, height, time) {
  ctx.fillStyle = "#050505";
  ctx.fillRect(0, 0, width, height);

  const left = width * 0.1;
  const right = width * 0.9;

  for (let lane = 0; lane < 3; lane += 1) {
    const y = height * (0.27 + lane * 0.22);

    ctx.setLineDash([width * 0.012, width * 0.022]);
    ctx.strokeStyle = "rgba(255,255,255,0.1)";
    ctx.lineWidth = Math.max(1, width * 0.004);
    ctx.beginPath();
    ctx.moveTo(left, y);
    ctx.lineTo(right, y);
    ctx.stroke();
    ctx.setLineDash([]);

    const targetX = width * 0.82;
    const targetRadius = width * 0.028;
    ctx.strokeStyle = "rgba(124,227,168,0.78)";
    ctx.lineWidth = Math.max(1, width * 0.005);
    ctx.beginPath();
    ctx.arc(targetX, y, targetRadius, 0, Math.PI * 2);
    ctx.stroke();

    const cycle = (time * 0.09 + lane * 0.31) % 1;
    const x = left + (right - left) * 0.62 * cycle;
    const bob = Math.abs(Math.sin(time * 3 + lane)) * -height * 0.008;
    const size = Math.min(width, height) * 0.075;
    const color = lane === 1 ? "#F06A28" : lane === 2 ? "#9D9BFF" : "#7FE65A";

    ctx.fillStyle = color;
    roundedRect(ctx, x - size / 2, y - size / 2 + bob, size, size, size * 0.22);
    ctx.fill();

    ctx.fillStyle = "rgba(6,6,8,0.78)";
    roundedRect(ctx, x - size * 0.22, y - size * 0.22 + bob, size * 0.44, size * 0.44, size * 0.08);
    ctx.fill();

    if (lane === 0) {
      ctx.fillStyle = "#F3EEE2";
      ctx.beginPath();
      ctx.arc(x + width * 0.085, y - height * 0.025 + bob, width * 0.014, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = "rgba(6,6,8,0.7)";
      ctx.beginPath();
      ctx.arc(x + width * 0.09, y - height * 0.028 + bob, width * 0.0035, 0, Math.PI * 2);
      ctx.fill();
    }
  }
}

function drawFish(ctx, x, y, size, direction, color) {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(direction, 1);
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.ellipse(0, 0, size * 0.55, size * 0.3, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(-size * 0.5, 0);
  ctx.lineTo(-size * 0.9, -size * 0.28);
  ctx.lineTo(-size * 0.9, size * 0.28);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = "rgba(2,6,12,0.8)";
  ctx.beginPath();
  ctx.arc(size * 0.25, -size * 0.06, size * 0.06, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawAquarium(ctx, width, height, time, cache) {
  const water = cachedLinearGradient(ctx, cache, "water", [0, 0, 0, height], [
    [0, "#061225"],
    [1, "#02050b"],
  ]);
  ctx.fillStyle = water;
  ctx.fillRect(0, 0, width, height);

  for (let index = 0; index < 16; index += 1) {
    const x = width * (0.08 + 0.84 * hash(index));
    const speed = 0.02 + 0.02 * hash(index + 3);
    const progress = (time * speed + hash(index + 7)) % 1;
    const y = height * (0.9 - progress * 0.8);
    const radius = width * (0.004 + 0.006 * hash(index + 11));
    ctx.strokeStyle = "rgba(120,210,255,0.35)";
    ctx.lineWidth = Math.max(1, width * 0.0025);
    ctx.beginPath();
    ctx.arc(x + Math.sin(time * 2 + index) * width * 0.006, y, radius, 0, Math.PI * 2);
    ctx.stroke();
  }

  for (let index = 0; index < 10; index += 1) {
    const x = width * (0.06 + index * 0.1);
    ctx.strokeStyle = `rgba(${40 + index * 4}, ${140 + index * 4}, ${80 + index * 3}, 0.7)`;
    ctx.lineWidth = Math.max(1, width * 0.006);
    ctx.beginPath();
    for (let step = 0; step <= 8; step += 1) {
      const y = height * (0.95 - step * 0.06);
      const sway = x + Math.sin(time * 1.5 + index + step * 0.6) * width * 0.012;
      if (step === 0) ctx.moveTo(sway, y);
      else ctx.lineTo(sway, y);
    }
    ctx.stroke();
  }

  const palette = ["#67D7FF", "#FFB347", "#E39BFF", "#7FE65A", "#4E7BFF"];
  for (let index = 0; index < 10; index += 1) {
    const direction = index % 2 === 0 ? 1 : -1;
    const speed = 0.035 + hash(index + 20) * 0.03;
    const x =
      direction < 0
        ? (1 - ((time * speed + hash(index + 2) + 0.5) % 1)) * width
        : ((time * speed + hash(index + 2)) % 1) * width;
    const y = height * (0.2 + 0.62 * hash(index + 5)) + Math.sin(time * 2 + index) * height * 0.02;
    drawFish(ctx, x, y, width * 0.035, direction, palette[index % palette.length]);
  }
}

function drawGarden(ctx, width, height, time, cache) {
  const sky = cachedLinearGradient(ctx, cache, "sky", [0, 0, 0, height], [
    [0, "#030407"],
    [1, "#070705"],
  ]);
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, width, height);

  for (let index = 0; index < 20; index += 1) {
    const x = hash(index * 4 + 3) * width;
    const y = hash(index * 8 + 2) * height * 0.62;
    const alpha = 0.16 + 0.28 * (0.5 + 0.5 * Math.sin(time * 1.5 + index));
    ctx.fillStyle = `rgba(255,255,255,${alpha})`;
    ctx.beginPath();
    ctx.arc(x, y, 0.6 + hash(index + 5) * 1.2, 0, Math.PI * 2);
    ctx.fill();
  }

  ctx.fillStyle = "rgba(20,40,20,0.5)";
  ctx.fillRect(0, height * 0.92, width, height * 0.08);

  const palette = [
    ["#7FE65A", "#FFD166"],
    ["#E39BFF", "#FF8FB1"],
    ["#67D7FF", "#FFF3B0"],
    ["#FFB347", "#FF6A2B"],
    ["#B5A6FF", "#F3EEE2"],
  ];

  for (let index = 0; index < 9; index += 1) {
    const x = width * (0.08 + 0.84 * (index / 8));
    const base = height * 0.94;
    const stemHeight = height * (0.18 + 0.2 * hash(index + 1));
    const sway = Math.sin(time * 1.5 + index * 1.1) * width * 0.012;
    const color = palette[index % palette.length];

    ctx.strokeStyle = index % 3 === 0 ? "#3C7A3C" : "#2E6B34";
    ctx.lineWidth = Math.max(1, width * 0.005);
    ctx.beginPath();
    ctx.moveTo(x, base);
    ctx.quadraticCurveTo(x + sway * 0.5, base - stemHeight * 0.6, x + sway, base - stemHeight);
    ctx.stroke();

    ctx.fillStyle = "rgba(90,160,80,0.5)";
    ctx.beginPath();
    ctx.ellipse(x - sway * 0.4, base - stemHeight * 0.45, width * 0.015, height * 0.006, -0.6, 0, Math.PI * 2);
    ctx.fill();

    const bloomX = x + sway;
    const bloomY = base - stemHeight;
    for (let petal = 0; petal < 5; petal += 1) {
      const angle = (petal / 5) * Math.PI * 2;
      ctx.fillStyle = color[0];
      ctx.beginPath();
      ctx.arc(bloomX + Math.cos(angle) * width * 0.012, bloomY + Math.sin(angle) * width * 0.012, width * 0.009, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.fillStyle = color[1];
    ctx.beginPath();
    ctx.arc(bloomX, bloomY, width * 0.006, 0, Math.PI * 2);
    ctx.fill();
  }
}

function drawSky(ctx, width, height, time, cache) {
  ctx.fillStyle = "#040814";
  ctx.fillRect(0, 0, width, height);

  const padding = Math.min(width, height) * 0.075;
  const cols = 22;
  const rows = 20;
  const cellWidth = (width - padding * 2) / cols;
  const cellHeight = (height - padding * 2) / rows;
  const radius = Math.min(cellWidth, cellHeight) * 0.31;
  const sunX = width * 0.56;
  const sunY = height * 0.36;

  const bloom = cachedRadialGradient(ctx, cache, "bloom", [sunX, sunY, 0, sunX, sunY, width * 0.38], [
    [0, "rgba(255,190,100,0.16)"],
    [1, "rgba(255,190,100,0)"],
  ]);
  ctx.fillStyle = bloom;
  ctx.fillRect(0, 0, width, height);

  for (let row = 0; row < rows; row += 1) {
    for (let col = 0; col < cols; col += 1) {
      const x = padding + (col + 0.5) * cellWidth;
      const y = padding + (row + 0.5) * cellHeight;
      const dx = (x - sunX) / width;
      const dy = (y - sunY) / height;
      const glow = Math.exp(-(dx * dx + dy * dy) * 14);
      const horizon = 1 - y / height;
      const twinkle = 0.5 + 0.5 * Math.sin(time * 2.2 + col + row);

      let color = `rgba(70, 130, 220, ${0.12 + 0.34 * horizon})`;
      if (hash(col * 17 + row * 31) > 0.86) {
        color = `rgba(180, 220, 255, ${0.18 + 0.48 * twinkle})`;
      }
      if (glow > 0.18) {
        color = `rgba(255, ${Math.round(170 + 70 * glow)}, 100, ${0.2 + 0.8 * glow})`;
      }

      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.arc(x, y, radius * (0.72 + glow * 0.35), 0, Math.PI * 2);
      ctx.fill();
    }
  }
}

function drawLava(ctx, width, height, time, cache) {
  ctx.fillStyle = "#060506";
  ctx.fillRect(0, 0, width, height);

  const ambient = cachedRadialGradient(
    ctx,
    cache,
    "ambient",
    [width * 0.5, height * 0.48, 0, width * 0.5, height * 0.48, width * 0.5],
    [
      [0, "rgba(240,106,40,0.18)"],
      [1, "rgba(0,0,0,0)"],
    ]
  );
  ctx.fillStyle = ambient;
  ctx.fillRect(0, 0, width, height);

  const blobs = [
    { x: width * (0.5 + 0.12 * Math.sin(time * 0.35)), y: height * (0.45 + 0.08 * Math.cos(time * 0.3)), r: width * 0.2 },
    { x: width * (0.38 + 0.1 * Math.cos(time * 0.31 + 1.2)), y: height * (0.62 + 0.08 * Math.sin(time * 0.38)), r: width * 0.17 },
    { x: width * (0.66 + 0.08 * Math.sin(time * 0.27 + 2.4)), y: height * (0.38 + 0.1 * Math.cos(time * 0.41)), r: width * 0.16 },
    { x: width * (0.52 + 0.09 * Math.cos(time * 0.24 + 3.6)), y: height * (0.62 + 0.09 * Math.sin(time * 0.29 + 1.8)), r: width * 0.14 },
  ];

  const padding = Math.min(width, height) * 0.075;
  const cols = 22;
  const rows = 20;
  const cellWidth = (width - padding * 2) / cols;
  const cellHeight = (height - padding * 2) / rows;
  const radius = Math.min(cellWidth, cellHeight) * 0.31;

  ctx.fillStyle = "rgba(255,255,255,0.045)";
  ctx.fill(cachedDotGridPath(cache, "lava-grid", width, height, 0.31 * 0.72));

  for (let row = 0; row < rows; row += 1) {
    for (let col = 0; col < cols; col += 1) {
      const x = padding + (col + 0.5) * cellWidth;
      const y = padding + (row + 0.5) * cellHeight;
      let heat = 0;
      for (let blobIndex = 0; blobIndex < blobs.length; blobIndex += 1) {
        const blob = blobs[blobIndex];
        const dx = (x - blob.x) / blob.r;
        const dy = (y - blob.y) / blob.r;
        const distSq = dx * dx + dy * dy;
        if (distSq < 1) {
          const candidate = 1 - Math.sqrt(distSq);
          if (candidate > heat) heat = candidate;
        }
      }
      if (heat <= 0.04) continue;

      const pulse = 0.88 + 0.12 * Math.sin(time * 2 + col * 0.7 + row * 0.4);
      ctx.fillStyle = `rgba(255, ${Math.round(90 + 125 * heat)}, ${Math.round(30 + 55 * heat)}, ${(0.18 + 0.82 * heat) * pulse})`;
      ctx.beginPath();
      ctx.arc(x, y, radius * (0.72 + heat * 0.34), 0, Math.PI * 2);
      ctx.fill();
    }
  }
}

function drawMatrix(ctx, width, height, time, cache) {
  ctx.fillStyle = "#030503";
  ctx.fillRect(0, 0, width, height);

  const padding = Math.min(width, height) * 0.075;
  const cols = 22;
  const rows = 20;
  const cellWidth = (width - padding * 2) / cols;
  const cellHeight = (height - padding * 2) / rows;
  const characters = "01アイウエオカキクケコサシスセソタチツテト";
  const colX = new Array(cols);
  const colHead = new Array(cols);
  const rowY = new Array(rows);

  for (let col = 0; col < cols; col += 1) {
    const speed = 1.6 + ((col * 7) % 5) * 0.5;
    const offset = (col * 13 + 5) % 19;
    colX[col] = padding + (col + 0.5) * cellWidth;
    colHead[col] = ((time * speed + offset) % (rows + 6)) - 3;
  }
  for (let row = 0; row < rows; row += 1) {
    rowY[row] = padding + (row + 0.5) * cellHeight;
  }

  ctx.fillStyle = "rgba(255,255,255,0.045)";
  ctx.fill(cachedDotGridPath(cache, "matrix-grid", width, height, 0.31));

  ctx.font = `${Math.max(7, Math.round(cellHeight * 0.92))}px "SF Mono", ui-monospace, monospace`;
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";

  for (let col = 0; col < cols; col += 1) {
    for (let row = 0; row < rows; row += 1) {
      const distance = colHead[col] - row;
      if (distance < 0 || distance >= 7) continue;
      const alpha = Math.pow(1 - distance / 7, 1.35);
      const character = characters[(col * 7 + row * 3 + Math.floor(time * 2.4)) % characters.length];
      ctx.fillStyle = distance < 0.8 ? `rgba(225,255,230,${alpha})` : `rgba(94,255,132,${alpha})`;
      ctx.fillText(character, colX[col], rowY[row]);
    }
  }
}

const DRAWERS = {
  "agent-weather": drawWeather,
  fireflies: drawFireflies,
  sokoban: drawSokoban,
  aquarium: drawAquarium,
  garden: drawGarden,
  sky: drawSky,
  lava: drawLava,
  matrix: drawMatrix,
};

const USAGE_SHARE = {
  "1d": { codex: 42, deepseek: 11, claude: 8, antigravity: 16, cursor: 23 },
  "1w": { codex: 38, deepseek: 18, claude: 9, antigravity: 14, cursor: 21 },
  "1m": { codex: 35, deepseek: 24, claude: 10, antigravity: 13, cursor: 18 },
  "1y": { codex: 31, deepseek: 29, claude: 12, antigravity: 11, cursor: 17 },
};

const usageHeatEntries = [];

function usageIntensity(col, row, mode, seed, time) {
  const noise = hash(col * 37 + row * 11 + seed);
  const shimmer = 0.035 * (0.5 + 0.5 * Math.sin(time * 1.4 + col * 0.7 + row));

  if (mode === "weekly") {
    const groupNoise = hash(Math.floor(col / 3) * 19 + row * 7 + seed);
    return Math.min(1, 0.13 + Math.pow(groupNoise, 1.25) * 0.78 + shimmer);
  }

  if (mode === "cumulative") {
    const growth = 0.08 + ((col + 1) / 36) * 0.74;
    return Math.min(1, growth * (0.62 + noise * 0.38) + shimmer * 0.6);
  }

  return Math.min(1, 0.1 + Math.pow(noise, 1.55) * 0.86 + shimmer);
}

function drawUsageHeat(entry, time) {
  if (!entry.width || !entry.height) return;

  const { ctx, width, height } = entry;
  const cols = 36;
  const rows = 7;
  const padX = 4;
  const padY = 4;
  const cellWidth = (width - padX * 2) / cols;
  const cellHeight = (height - padY * 2) / rows;
  const radius = Math.max(0.7, Math.min(cellWidth, cellHeight) * 0.28);

  ctx.clearRect(0, 0, width, height);

  for (let row = 0; row < rows; row += 1) {
    for (let col = 0; col < cols; col += 1) {
      const intensity = usageIntensity(col, row, entry.mode, entry.seed, time);
      const x = padX + (col + 0.5) * cellWidth;
      const y = padY + (row + 0.5) * cellHeight;
      ctx.fillStyle = `rgba(248, 250, 255, ${0.08 + intensity * 0.9})`;
      ctx.beginPath();
      ctx.arc(x, y, radius * (0.72 + intensity * 0.42), 0, Math.PI * 2);
      ctx.fill();
    }
  }

  if (entry.key === "pulse") {
    const glow = ctx.createLinearGradient(0, 0, width, 0);
    glow.addColorStop(0, "rgba(43, 144, 255, 0)");
    glow.addColorStop(0.42, "rgba(0, 210, 211, 0.08)");
    glow.addColorStop(0.78, "rgba(168, 85, 247, 0.09)");
    glow.addColorStop(1, "rgba(16, 229, 122, 0)");
    ctx.fillStyle = glow;
    ctx.fillRect(0, 0, width, height);
  }
}

function resizeUsageCanvas(entry) {
  const rect = entry.canvas.getBoundingClientRect();
  if (rect.width < 2 || rect.height < 2) return false;

  const dpr = Math.min(2, window.devicePixelRatio || 1);
  const pixelWidth = Math.max(1, Math.round(rect.width * dpr));
  const pixelHeight = Math.max(1, Math.round(rect.height * dpr));

  if (entry.canvas.width !== pixelWidth || entry.canvas.height !== pixelHeight) {
    entry.canvas.width = pixelWidth;
    entry.canvas.height = pixelHeight;
  }

  entry.width = rect.width;
  entry.height = rect.height;
  entry.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return true;
}

function drawUsageCanvas(entry) {
  if (!resizeUsageCanvas(entry)) return;
  drawUsageHeat(entry, reducedMotion ? 2.4 : performance.now() / 1000);
}

function drawVisibleUsageCanvases() {
  usageHeatEntries.forEach((entry) => {
    if (entry.canvas.getClientRects().length) drawUsageCanvas(entry);
  });
}

function activateUsageTab(root, name) {
  const tabs = [...root.querySelectorAll("[data-usage-tab]")];
  tabs.forEach((tab) => {
    const active = tab.dataset.usageTab === name;
    tab.classList.toggle("is-active", active);
    tab.setAttribute("aria-selected", active ? "true" : "false");
    tab.tabIndex = active ? 0 : -1;
  });

  root.querySelectorAll("[data-usage-panel]").forEach((panel) => {
    const active = panel.dataset.usagePanel === name;
    panel.hidden = !active;
    panel.classList.toggle("is-active", active);
  });

  window.requestAnimationFrame(drawVisibleUsageCanvases);
}

function setUsageShareRange(root, range) {
  const data = USAGE_SHARE[range];
  const chart = root.querySelector("[data-share-chart]");
  if (!data || !chart) return;

  chart.dataset.range = range;
  root.querySelectorAll("[data-usage-range]").forEach((button) => {
    const active = button.dataset.usageRange === range;
    button.classList.toggle("is-active", active);
    button.setAttribute("aria-pressed", active ? "true" : "false");
  });

  chart.querySelectorAll("[data-share-source]").forEach((segment) => {
    const value = data[segment.dataset.shareSource];
    segment.style.setProperty("--w", value);
    const label = segment.querySelector("b");
    if (label) label.textContent = value >= 16 ? `${value}%` : "";
  });

  root.querySelectorAll("[data-share-legend]").forEach((item) => {
    const value = data[item.dataset.shareLegend];
    const label = item.querySelector("b");
    if (label) label.textContent = `${value}%`;
  });
}

function setUsageHeatMode(root, target, mode) {
  const entry = usageHeatEntries.find((item) => item.key === target);
  if (!entry) return;
  entry.mode = mode;

  root.querySelectorAll(`[data-heat-target="${target}"]`).forEach((button) => {
    const active = button.dataset.heatMode === mode;
    button.classList.toggle("is-active", active);
    button.setAttribute("aria-pressed", active ? "true" : "false");
  });

  if (entry.canvas.getClientRects().length) drawUsageCanvas(entry);
}

function initUsageShowcase() {
  const root = document.querySelector("#usage");
  if (!root) return;

  const tabs = [...root.querySelectorAll("[data-usage-tab]")];
  tabs.forEach((tab) => {
    tab.addEventListener("click", () => activateUsageTab(root, tab.dataset.usageTab));
    tab.addEventListener("keydown", (event) => {
      if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return;
      event.preventDefault();
      const offset = event.key === "ArrowRight" ? 1 : -1;
      const current = tabs.indexOf(tab);
      const next = tabs[(current + offset + tabs.length) % tabs.length];
      activateUsageTab(root, next.dataset.usageTab);
      next.focus();
    });
  });

  root.querySelectorAll("[data-usage-range]").forEach((button) => {
    button.addEventListener("click", () => setUsageShareRange(root, button.dataset.usageRange));
  });

  root.querySelectorAll("[data-heat-mode]").forEach((button) => {
    button.addEventListener("click", () => {
      setUsageHeatMode(root, button.dataset.heatTarget, button.dataset.heatMode);
    });
  });

  root.querySelectorAll("canvas[data-usage-heat]").forEach((canvas) => {
    usageHeatEntries.push({
      canvas,
      ctx: canvas.getContext("2d"),
      key: canvas.dataset.usageHeat,
      mode: canvas.dataset.defaultMode || "daily",
      seed: canvas.dataset.usageHeat === "codex" ? 41 : canvas.dataset.usageHeat === "pulse" ? 17 : 7,
      width: 0,
      height: 0,
    });
  });

  setUsageShareRange(root, "1d");
  window.requestAnimationFrame(() => window.requestAnimationFrame(drawVisibleUsageCanvases));
}

applyTheme(currentTheme(), false);
initLiveScreens();
initUsageShowcase();
cacheClockNodes();
updateClocks();
scheduleClockTick();

window.addEventListener("resize", () => {
  window.requestAnimationFrame(drawVisibleUsageCanvases);
});

document.addEventListener("visibilitychange", () => {
  if (document.hidden) {
    if (clockTimer !== null) {
      window.clearTimeout(clockTimer);
      clockTimer = null;
    }
    if (canvasFrame !== null) {
      window.cancelAnimationFrame(canvasFrame);
      canvasFrame = null;
    }
    return;
  }
  updateClocks();
  scheduleClockTick();
  ensureCanvasLoop();
});
