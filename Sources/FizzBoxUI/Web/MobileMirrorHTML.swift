import Foundation

/// Self-contained single-file HTML/CSS/JS dark OLED 1:1 Glance display for iPhone/iPad via LAN mirror.
public enum MobileMirrorHTML {
    public static let html: String = #"""
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover" />
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black" />
  <meta name="theme-color" content="#000000" />
  <title>FizzBox · Glance</title>
  <style>
    :root {
      --oled: #000000;
      --screen: #060608;
      --cream: #F3EEE2;
      --slate: #7F97B3;
      --on-it: #9D9BFF;
      --your-turn: #FF6A2B;
      --full-orange: #F06A28;
      --orange-ink: #161210;
      --over-to-you: #E39BFF;
      --all-set: #7FE65A;
      --check-in: #FF5247;
      --still-there: #9EA4B2;
    }

    * {
      box-sizing: border-box;
      -webkit-tap-highlight-color: transparent;
      user-select: none;
    }

    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      background: var(--oled);
      color: var(--cream);
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Rounded", "SF Pro Display", system-ui, sans-serif;
      overflow: hidden;
    }

    body {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: env(safe-area-inset-top) 16px env(safe-area-inset-bottom);
      gap: 18px;
    }

    .cube-shell {
      position: relative;
      width: min(86vw, 70vh, 380px);
      aspect-ratio: 1 / 1;
      border-radius: 13%;
      padding: 4.5%;
      background: linear-gradient(145deg, #24252A 0%, #141518 100%);
      box-shadow:
        inset 1px 1px 0 rgba(255, 255, 255, 0.14),
        0 20px 50px rgba(0, 0, 0, 0.85);
      display: flex;
    }

    .cube-screen {
      position: relative;
      flex: 1;
      border-radius: 10%;
      background: var(--screen);
      overflow: hidden;
      padding: 7.5%;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      border: 1px solid rgba(0, 0, 0, 0.9);
      transition: background 0.25s ease;
    }

    .cube-screen.full-orange {
      background: linear-gradient(145deg, #F57230 0%, #F06A28 55%, #E6601F 100%);
      color: var(--orange-ink);
    }

    .top-bar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      font-size: clamp(11px, 3.2vw, 15px);
      font-weight: 600;
      z-index: 2;
    }

    .top-left {
      display: flex;
      align-items: center;
      gap: 7px;
      min-width: 0;
    }

    .agent-pill {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 0.78em;
      font-weight: 800;
      padding: 2px 6px;
      border-radius: 5px;
      background: rgba(243, 238, 226, 0.12);
      color: var(--cream);
      letter-spacing: 0.04em;
    }

    .full-orange .agent-pill {
      background: rgba(22, 18, 16, 0.15);
      color: var(--orange-ink);
    }

    .time-phrase {
      color: var(--slate);
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
    }

    .full-orange .time-phrase {
      color: rgba(22, 18, 16, 0.82);
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    }

    .pager-dots {
      display: flex;
      gap: 5px;
      align-items: center;
    }

    .dot {
      width: 6px;
      height: 6px;
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.24);
    }

    .dot.active {
      background: var(--cream);
      width: 7px;
      height: 7px;
    }

    .dot.urgent {
      background: var(--your-turn);
      box-shadow: 0 0 8px var(--your-turn);
    }

    .hero-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      z-index: 2;
    }

    .hero-text {
      font-size: clamp(30px, 10.5vw, 52px);
      font-weight: 800;
      line-height: 0.92;
      letter-spacing: -0.04em;
    }

    .hero-text.compact {
      font-size: clamp(26px, 8.8vw, 44px);
    }

    .hero-top { color: var(--cream); }
    .full-orange .hero-top, .full-orange .hero-bottom { color: var(--orange-ink); }

    .asterisk-wrap {
      width: clamp(34px, 11vw, 54px);
      height: clamp(34px, 11vw, 54px);
      display: flex;
      align-items: center;
      justify-content: center;
      flex-shrink: 0;
    }

    .asterisk-svg {
      width: 100%;
      height: 100%;
      overflow: visible;
    }

    .spin {
      animation: spinFlower 4.5s linear infinite;
    }

    .pulse {
      animation: pulseFlower 2.4s ease-in-out infinite;
    }

    @keyframes spinFlower {
      from { transform: rotate(0deg); }
      to { transform: rotate(360deg); }
    }

    @keyframes pulseFlower {
      0%, 100% { transform: scale(0.97); opacity: 0.92; }
      50% { transform: scale(1.06); opacity: 1; }
    }

    .allow-wrap {
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      flex: 1;
      padding: 6px 0 2px;
      z-index: 2;
    }

    .allow-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
    }

    .allow-title {
      font-size: clamp(24px, 8vw, 38px);
      font-weight: 800;
      letter-spacing: -0.03em;
      color: var(--your-turn);
    }

    .allow-prompt {
      font-size: clamp(14px, 4.3vw, 19px);
      font-weight: 600;
      line-height: 1.35;
      color: var(--cream);
      display: -webkit-box;
      -webkit-line-clamp: 3;
      -webkit-box-orient: vertical;
      overflow: hidden;
    }

    .footer {
      z-index: 2;
    }

    .project-tag {
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: clamp(10px, 2.7vw, 12px);
      color: var(--slate);
      margin-bottom: 3px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .task-title {
      font-size: clamp(12px, 3.6vw, 16px);
      font-weight: 500;
      line-height: 1.28;
      color: rgba(243, 238, 226, 0.9);
      display: -webkit-box;
      -webkit-line-clamp: 2;
      -webkit-box-orient: vertical;
      overflow: hidden;
    }

    .full-orange .task-title {
      color: var(--orange-ink);
      font-weight: 600;
    }

    .clock-stack {
      font-size: clamp(42px, 14vw, 68px);
      font-weight: 800;
      line-height: 0.88;
      letter-spacing: -0.04em;
      font-variant-numeric: tabular-nums;
    }

    .clock-min { color: rgba(243, 238, 226, 0.74); }
    .clock-date { font-size: clamp(12px, 3.8vw, 16px); font-weight: 600; }
    .clock-day { color: var(--all-set); font-weight: 700; margin-right: 6px; }

    #weatherCanvas {
      position: absolute;
      inset: 0;
      width: 100%;
      height: 100%;
      display: none;
    }

    .controls {
      display: flex;
      gap: 10px;
      flex-wrap: wrap;
      justify-content: center;
    }

    .btn {
      appearance: none;
      border: 1px solid rgba(255, 255, 255, 0.14);
      background: rgba(255, 255, 255, 0.06);
      color: var(--cream);
      font-size: 12px;
      font-weight: 600;
      padding: 8px 14px;
      border-radius: 999px;
      cursor: pointer;
    }

    .btn.active {
      background: rgba(127, 230, 90, 0.16);
      border-color: rgba(127, 230, 90, 0.45);
      color: var(--all-set);
    }

    .pairing-overlay {
      position: fixed;
      inset: 0;
      background: rgba(0, 0, 0, 0.94);
      display: none;
      align-items: center;
      justify-content: center;
      padding: 24px;
      z-index: 30;
    }

    .pairing-overlay.visible {
      display: flex;
    }

    .pairing-card {
      width: 100%;
      max-width: 320px;
      background: #111218;
      border: 1px solid rgba(255, 255, 255, 0.12);
      border-radius: 18px;
      padding: 20px;
      text-align: center;
    }

    .pairing-card h2 {
      margin: 0 0 6px;
      font-size: 17px;
      font-weight: 700;
    }

    .pairing-card p {
      margin: 0 0 14px;
      font-size: 12px;
      color: var(--slate);
    }

    .code-input {
      width: 100%;
      padding: 12px;
      font-size: 22px;
      font-weight: 700;
      letter-spacing: 0.3em;
      text-align: center;
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      color: var(--cream);
      background: #060608;
      border: 1px solid rgba(255, 255, 255, 0.18);
      border-radius: 12px;
      outline: none;
      margin-bottom: 12px;
    }

    .status-meta {
      font-size: 11px;
      color: var(--slate);
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    }
  </style>
</head>
<body>
  <div class="cube-shell" id="cubeTap">
    <div class="cube-screen" id="screen">
      <canvas id="weatherCanvas"></canvas>
      <div class="top-bar" id="topBar"></div>
      <div id="mainContent"></div>
      <div class="footer" id="footer"></div>
    </div>
  </div>

  <div class="controls">
    <button class="btn" id="themeBtn">Card</button>
    <button class="btn" id="wakeBtn">Keep Awake</button>
    <button class="btn" id="pairBtn">Pair Code</button>
  </div>
  <div class="status-meta" id="connStatus">connecting…</div>

  <div class="pairing-overlay" id="pairingOverlay">
    <div class="pairing-card">
      <h2>FizzBox Pairing</h2>
      <p>Enter the 6-digit code shown in the FizzBox menu bar.</p>
      <input class="code-input" id="codeInput" type="tel" maxlength="6" inputmode="numeric" placeholder="000000" />
      <button class="btn active" id="saveCodeBtn" style="width:100%;padding:11px;">Connect</button>
    </div>
  </div>

  <script>
    const ACCENTS = {
      on_it: '#9D9BFF',
      your_turn: '#FF6A2B',
      over_to_you: '#E39BFF',
      all_set: '#7FE65A',
      check_in: '#FF5247',
      still_there: '#9EA4B2',
      idle: '#7F97B3'
    };

    const HEADLINES = {
      on_it: ['on', 'it.'],
      your_turn: ['your', 'turn.'],
      over_to_you: ['over', 'to you.'],
      all_set: ['all', 'set.'],
      check_in: ['check', 'in.'],
      still_there: ['still', 'there?'],
      idle: ['all', 'quiet.']
    };

    let state = {
      sessions: [],
      selectedSessionID: null,
      alertCardStyle: 'darkFlip'
    };
    let displayTheme = 'card'; // 'card' | 'weather'
    let manualSessionIndex = null;
    let wakeLock = null;
    let ws = null;
    let pairingCode = new URLSearchParams(location.search).get('code') || localStorage.getItem('fizzbox_code') || '';

    const screenEl = document.getElementById('screen');
    const topBarEl = document.getElementById('topBar');
    const mainEl = document.getElementById('mainContent');
    const footerEl = document.getElementById('footer');
    const weatherCanvas = document.getElementById('weatherCanvas');
    const connStatusEl = document.getElementById('connStatus');
    const themeBtn = document.getElementById('themeBtn');
    const wakeBtn = document.getElementById('wakeBtn');
    const pairBtn = document.getElementById('pairBtn');
    const pairingOverlay = document.getElementById('pairingOverlay');
    const codeInput = document.getElementById('codeInput');
    const saveCodeBtn = document.getElementById('saveCodeBtn');

    function asteriskSVG(color, cls) {
      let lines = '';
      for (let i = 0; i < 8; i++) {
        const a = (i * Math.PI) / 4;
        const x1 = 50 + Math.cos(a) * 14;
        const y1 = 50 + Math.sin(a) * 14;
        const x2 = 50 + Math.cos(a) * 42;
        const y2 = 50 + Math.sin(a) * 42;
        lines += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${color}" stroke-width="15" stroke-linecap="round"/>`;
      }
      return `<svg class="asterisk-svg ${cls}" viewBox="0 0 100 100" style="filter:drop-shadow(0 0 10px ${color}66)">${lines}<circle cx="50" cy="50" r="9" fill="${color}"/></svg>`;
    }

    function escapeHTML(str) {
      return String(str || '').replace(/[&<>"']/g, s => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[s]));
    }

    function formatClock(d) {
      const hh = String(d.getHours()).padStart(2, '0');
      const mm = String(d.getMinutes()).padStart(2, '0');
      return { hh, mm, full: `${hh}:${mm}` };
    }

    function formatDuration(session) {
      let secs = session.durationSeconds;
      if (secs == null || (session.status !== 'all_set' && session.status !== 'check_in')) {
        const start = session.startedAt ? new Date(session.startedAt).getTime() : Date.now();
        secs = Math.max(0, Math.floor((Date.now() - start) / 1000));
      }
      if (secs < 60) return '<1m';
      const mins = Math.floor(secs / 60);
      if (mins < 60) return `${mins}m`;
      const h = Math.floor(mins / 60);
      const rm = mins % 60;
      return rm === 0 ? `${h}h` : `${h}h ${rm}m`;
    }

    function activeSession() {
      const list = state.sessions || [];
      if (!list.length) return null;
      if (manualSessionIndex != null && list[manualSessionIndex]) return list[manualSessionIndex];
      return list.find(s => s.id === state.selectedSessionID) || list[0];
    }

    function render() {
      const now = new Date();
      const clock = formatClock(now);
      const sess = activeSession();
      const list = state.sessions || [];

      weatherCanvas.style.display = (displayTheme === 'weather' && sess) ? 'block' : 'none';
      themeBtn.textContent = displayTheme === 'card' ? 'Card' : 'Weather';

      if (!sess) {
        screenEl.className = 'cube-screen';
        const days = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
        const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
        topBarEl.innerHTML = `<div class="top-left"><span style="color:var(--slate)">✳</span><span class="time-phrase">no sessions</span></div>`;
        mainEl.innerHTML = `
          <div class="hero-row">
            <div class="clock-stack">
              <div>${clock.hh}</div>
              <div class="clock-min">${clock.mm}</div>
            </div>
            <div class="asterisk-wrap">${asteriskSVG('#333A48', '')}</div>
          </div>`;
        footerEl.innerHTML = `<div class="clock-date"><span class="clock-day">${days[now.getDay()]}</span><span>${months[now.getMonth()]} ${now.getDate()}</span></div>`;
        return;
      }

      if (displayTheme === 'weather') {
        screenEl.className = 'cube-screen';
        const urgent = list.filter(s => ['your_turn', 'over_to_you', 'check_in'].includes(s.status)).length;
        const working = list.filter(s => s.status === 'on_it').length;
        topBarEl.innerHTML = `<div class="top-left"><span style="color:${urgent ? 'var(--your-turn)' : 'var(--on-it)'}">${urgent ? urgent + ' ask you' : Math.max(1, working) + ' working'}</span></div>`;
        mainEl.innerHTML = '';
        footerEl.innerHTML = `<div style="font-family:ui-monospace,monospace;font-size:clamp(22px,7vw,34px);font-weight:800;">${clock.full}</div>`;
        return;
      }

      const isFullOrange = sess.status === 'your_turn' && state.alertCardStyle === 'fullOrange';
      screenEl.className = isFullOrange ? 'cube-screen full-orange' : 'cube-screen';

      const agentTag = (sess.agent || 'agent').toUpperCase();
      if (isFullOrange) {
        const tag = (sess.projectName || agentTag).toUpperCase();
        topBarEl.innerHTML = `<div class="top-left"><span class="agent-pill">${escapeHTML(tag)}</span></div><span class="time-phrase">${clock.full}</span>`;
        mainEl.innerHTML = `<div class="hero-row"><div class="hero-text"><div class="hero-top">your</div><div class="hero-bottom">turn.</div></div></div>`;
        footerEl.innerHTML = `<div class="task-title">${escapeHTML(sess.title)} ▍</div>`;
        return;
      }

      const dur = formatDuration(sess);
      const phrase = (sess.status === 'all_set' || sess.status === 'check_in') ? `took ${dur}` : `${dur} so far`;
      const dots = list.length > 1
        ? `<div class="pager-dots">${list.slice(0, 5).map(item => {
            const cls = item.id === sess.id ? 'active' : (['your_turn','over_to_you','check_in'].includes(item.status) ? 'urgent' : '');
            return `<span class="dot ${cls}"></span>`;
          }).join('')}</div>`
        : '';

      topBarEl.innerHTML = `<div class="top-left"><span class="agent-pill">${escapeHTML(agentTag)}</span><span class="time-phrase">${escapeHTML(phrase)}</span></div>${dots}`;

      const canFlip = sess.status === 'your_turn' && sess.promptSummary && sess.promptSummary.trim().length > 0;
      const showAllow = canFlip && (Math.floor(Date.now() / 3500) % 2 === 1);
      const accent = ACCENTS[sess.status] || '#9D9BFF';

      if (showAllow) {
        mainEl.innerHTML = `
          <div class="allow-wrap">
            <div class="allow-head">
              <div class="allow-title">allow.</div>
              <div class="asterisk-wrap" style="width:28px;height:28px;">${asteriskSVG('#FF6A2B', 'pulse')}</div>
            </div>
            <div class="allow-prompt">${escapeHTML(sess.promptSummary)}</div>
          </div>`;
        footerEl.innerHTML = `<div class="project-tag">${escapeHTML(sess.title)}</div>`;
      } else {
        const [topWord, bottomWord] = HEADLINES[sess.status] || ['on', 'it.'];
        const compact = (sess.status === 'over_to_you' || sess.status === 'still_there') ? 'compact' : '';
        const animCls = sess.status === 'on_it' ? 'spin' : (['all_set','your_turn','over_to_you'].includes(sess.status) ? 'pulse' : '');
        mainEl.innerHTML = `
          <div class="hero-row">
            <div class="hero-text ${compact}">
              <div class="hero-top">${escapeHTML(topWord)}</div>
              <div class="hero-bottom" style="color:${accent}">${escapeHTML(bottomWord)}</div>
            </div>
            <div class="asterisk-wrap">${asteriskSVG(accent, animCls)}</div>
          </div>`;
        footerEl.innerHTML = `
          ${sess.projectName ? `<div class="project-tag">${escapeHTML(sess.projectName)}</div>` : ''}
          <div class="task-title">${escapeHTML(sess.title)}</div>`;
      }
    }

    function drawWeatherLoop(ts) {
      if (displayTheme === 'weather' && activeSession()) {
        const rect = weatherCanvas.getBoundingClientRect();
        const dpr = Math.min(2, window.devicePixelRatio || 1);
        if (weatherCanvas.width !== Math.floor(rect.width * dpr)) {
          weatherCanvas.width = Math.floor(rect.width * dpr);
          weatherCanvas.height = Math.floor(rect.height * dpr);
        }
        const ctx = weatherCanvas.getContext('2d');
        const w = weatherCanvas.width;
        const h = weatherCanvas.height;
        ctx.clearRect(0, 0, w, h);

        const cols = 22, rows = 20;
        const cw = w / cols, ch = h / rows;
        const r = Math.min(cw, ch) * 0.31;
        const phase = ts / 1000;

        for (let row = 0; row < rows; row++) {
          for (let col = 0; col < cols; col++) {
            const cx = (col + 0.5) * cw;
            const cy = (row + 0.5) * ch;
            ctx.fillStyle = 'rgba(255,255,255,0.045)';
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.fill();

            const speed = 5.0 + ((col * 7) % 5) * 1.3;
            const offset = ((col * 13 + 5) % 19) * 1.1;
            const headY = ((phase * speed + offset) % 22) - 2;
            const dist = headY - row;
            if (dist >= 0 && dist <= 4.2) {
              const alpha = Math.pow(1 - dist / 4.2, 1.3);
              ctx.fillStyle = dist < 0.9 ? `rgba(107, 228, 255, ${alpha})` : `rgba(98, 123, 255, ${alpha})`;
              ctx.beginPath();
              ctx.arc(cx, cy, r * 1.05, 0, Math.PI * 2);
              ctx.fill();
            }
          }
        }
      }
      requestAnimationFrame(drawWeatherLoop);
    }

    async function requestWakeLock() {
      if (!('wakeLock' in navigator)) {
        wakeBtn.textContent = 'No WakeLock';
        return;
      }
      try {
        wakeLock = await navigator.wakeLock.request('screen');
        wakeBtn.classList.add('active');
        wakeBtn.textContent = 'Awake On';
        wakeLock.addEventListener('release', () => {
          wakeBtn.classList.remove('active');
          wakeBtn.textContent = 'Keep Awake';
        });
      } catch (_) {}
    }

    function applySnapshot(payload) {
      if (!payload) return;
      if (payload.snapshot) {
        state.sessions = payload.snapshot.sessions || [];
        state.selectedSessionID = payload.snapshot.selectedSessionID;
      } else if (Array.isArray(payload.sessions)) {
        state.sessions = payload.sessions;
        state.selectedSessionID = payload.selectedSessionID;
      }
      if (payload.preferences && payload.preferences.alertCardStyle) {
        state.alertCardStyle = payload.preferences.alertCardStyle;
      }
      render();
    }

    async function pollState() {
      try {
        const qs = pairingCode ? `?code=${encodeURIComponent(pairingCode)}` : '';
        const res = await fetch(`/api/state${qs}`);
        if (res.status === 401 || res.status === 403) {
          pairingOverlay.classList.add('visible');
          connStatusEl.textContent = 'pairing required';
          return;
        }
        if (res.ok) {
          const data = await res.json();
          applySnapshot(data);
          connStatusEl.textContent = `connected · ${new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`;
        }
      } catch (_) {
        connStatusEl.textContent = 'reconnecting…';
      }
    }

    function connectWS() {
      if (!pairingCode) {
        pairingOverlay.classList.add('visible');
        return;
      }
      if (ws) { try { ws.close(); } catch (_) {} }
      const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
      ws = new WebSocket(`${proto}//${location.host}/ws?code=${encodeURIComponent(pairingCode)}`);
      ws.onopen = () => {
        pairingOverlay.classList.remove('visible');
        connStatusEl.textContent = 'live · websocket';
      };
      ws.onmessage = (ev) => {
        try {
          applySnapshot(JSON.parse(ev.data));
        } catch (_) {}
      };
      ws.onclose = () => {
        connStatusEl.textContent = 'polling fallback';
        setTimeout(connectWS, 3000);
      };
    }

    document.getElementById('cubeTap').addEventListener('click', () => {
      if (!state.sessions || state.sessions.length < 2) return;
      if (manualSessionIndex == null) {
        const cur = state.sessions.findIndex(s => s.id === state.selectedSessionID);
        manualSessionIndex = ((cur >= 0 ? cur : 0) + 1) % state.sessions.length;
      } else {
        manualSessionIndex = (manualSessionIndex + 1) % state.sessions.length;
      }
      render();
    });

    themeBtn.addEventListener('click', () => {
      displayTheme = displayTheme === 'card' ? 'weather' : 'card';
      render();
    });

    wakeBtn.addEventListener('click', requestWakeLock);

    pairBtn.addEventListener('click', () => {
      codeInput.value = pairingCode;
      pairingOverlay.classList.add('visible');
    });

    saveCodeBtn.addEventListener('click', () => {
      const val = codeInput.value.trim();
      if (!val) return;
      pairingCode = val;
      localStorage.setItem('fizzbox_code', val);
      pairingOverlay.classList.remove('visible');
      pollState();
      connectWS();
    });

    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && wakeLock == null) {
        requestWakeLock();
      }
    });

    setInterval(render, 500);
    setInterval(pollState, 4000);
    requestAnimationFrame(drawWeatherLoop);
    render();
    if (pairingCode) {
      localStorage.setItem('fizzbox_code', pairingCode);
      pollState();
      connectWS();
    } else {
      pairingOverlay.classList.add('visible');
    }
  </script>
</body>
</html>
"""#
}
