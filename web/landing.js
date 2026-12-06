const COPY = {
  zh: {
    title: "FizzBox — 轮到你了，还告诉你在等什么",
    description:
      "Mac 桌面上的 1:1 OLED 小方屏，实时查看 T3 Code、Codex、Antigravity、Claude Code 与 Cursor 的 Agent 状态。本地运行，只读采集，支持 iPhone 局域网副屏。",
    toggle: "EN",
    toggleLabel: "Switch to English",
  },
  en: {
    title: "FizzBox — It’s your turn. And you know what for.",
    description:
      "A 1:1 OLED display for your Mac that shows live T3 Code, Codex, Antigravity, Claude Code, and Cursor agent status. Local-first, read-only, with a LAN iPhone mirror.",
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

  if (persist) {
    try {
      window.localStorage.setItem(STORAGE_KEY, lang);
    } catch {
      /* Storage can be unavailable in private or embedded contexts. */
    }
  }
}

function initialLanguage() {
  const param = new URLSearchParams(window.location.search).get("lang");
  if (param === "zh" || param === "en") return param;

  try {
    const stored = window.localStorage.getItem(STORAGE_KEY);
    if (stored === "zh" || stored === "en") return stored;
  } catch {
    /* Fall through to Chinese. */
  }

  return "zh";
}

document.addEventListener("click", (event) => {
  const toggle = event.target.closest("[data-lang-toggle]");
  if (!toggle) return;
  const next = document.documentElement.dataset.lang === "en" ? "zh" : "en";
  applyLanguage(next, true);
});

applyLanguage(initialLanguage(), false);
