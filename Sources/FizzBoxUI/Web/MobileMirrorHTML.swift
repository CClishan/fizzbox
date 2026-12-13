import Foundation

public enum MobileMirrorHTML {
    private static let mascotOutline = {
        let motion = OctopusMotionLibrary.shared
        return motion.outlinePoints.map { point in
            let horizontal = ((point.x + motion.viewCenterX) * 10_000 / motion.viewWidth).rounded() / 100
            let vertical = ((point.y + motion.viewCenterY) * 10_000 / motion.viewHeight).rounded() / 100
            return "\(horizontal)% \(vertical)%"
        }.joined(separator: ",")
    }()

    private static let agentImages = AgentBrandIcons.encodedPNGs.sorted { $0.key < $1.key }.map { agent, png in
        "\"\(agent)\":\"data:image/png;base64,\(png)\""
    }.joined(separator: ",")

    public static let html: String = #"""
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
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
      --mono: ui-monospace, SFMono-Regular, Menlo, monospace;
      color-scheme: dark;
    }

    * {
      box-sizing: border-box;
      -webkit-tap-highlight-color: transparent;
    }

    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      background: var(--oled);
      color: var(--cream);
      font-family: ui-rounded, "SF Pro Rounded", -apple-system, system-ui, sans-serif;
    }

    body {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      min-height: 100dvh;
      padding: max(12px, env(safe-area-inset-top)) max(16px, env(safe-area-inset-right)) max(12px, env(safe-area-inset-bottom)) max(16px, env(safe-area-inset-left));
    }

    .cube-shell {
      --side: min(calc(100vw - 32px), max(160px, calc(100dvh - 104px - env(safe-area-inset-top) - env(safe-area-inset-bottom))), 416px);
      position: relative;
      width: var(--side);
      max-width: 100%;
      aspect-ratio: 1 / 1;
      border-radius: 13.2%;
      padding: calc(var(--side) * 0.052);
      background: linear-gradient(145deg, #24252A 0%, #141518 100%);
      box-shadow:
        inset 0 0 0 1px #ffffff12,
        0 10px 24px #0008;
      display: flex;
      container-type: inline-size;
      user-select: none;
    }

    .cube-shell[data-bezel="ceramicWhite"] {
      background: linear-gradient(145deg, #EFEFE8, #DCDCD2);
      box-shadow: inset 0 0 0 1px #ffffff9c, 0 10px 24px #0008;
    }

    .cube-shell[data-bezel="framelessGlass"] {
      padding: 2px;
      background: var(--screen);
    }

    .cube-shell[data-bezel="nativeGlass"] {
      padding: 4px;
      border-radius: 16.5%;
      background:
        linear-gradient(150deg, #2a2d38 0%, #171921 48%, #0d0e13 100%);
      backdrop-filter: blur(26px) saturate(190%);
      -webkit-backdrop-filter: blur(26px) saturate(190%);
      box-shadow:
        inset 0 1px 0 #ffffff59,
        inset 0 -1px 0 #ffffff14,
        inset 1px 0 0 #c9d8ff1f,
        inset -1px 0 0 #ffd9f31a,
        0 0 0 1px #ffffff1f,
        0 18px 44px #000a,
        0 2px 8px #0009;
    }

    .cube-shell[data-bezel="nativeGlass"]::before {
      content: "";
      position: absolute;
      inset: 0;
      border-radius: inherit;
      padding: 1px;
      background: conic-gradient(from 210deg, #ffffff08, #cfe0ff8c, #ffffff1f, #ffd6f066, #ffffff08);
      -webkit-mask: linear-gradient(#000 0 0) content-box, linear-gradient(#000 0 0);
      -webkit-mask-composite: xor;
      mask-composite: exclude;
      pointer-events: none;
    }

    .cube-shell[data-bezel="nativeGlass"]::after {
      content: "";
      position: absolute;
      inset: 2%;
      border-radius: inherit;
      background: linear-gradient(115deg, #ffffff2b 0%, #ffffff08 18%, transparent 42%);
      pointer-events: none;
    }

    .cube-screen {
      --u: calc(100cqw / 212);
      --bloom: #7F97B3;
      position: relative;
      flex: 1;
      min-width: 0;
      border-radius: 10.1%;
      background: radial-gradient(ellipse at 78% 45%, color-mix(in srgb, var(--bloom) 11%, transparent), transparent 56%), var(--screen);
      overflow: hidden;
      padding: calc(14 * var(--u));
      display: grid;
      grid-template-rows: auto minmax(0, 1fr) auto;
      grid-template-columns: minmax(0, 1fr);
      box-shadow: 0 0 0 1px #030305, inset 0 1px #ffffff15;
    }

    [data-bezel="nativeGlass"] .cube-screen,
    [data-bezel="framelessGlass"] .cube-screen { border-radius: inherit; }

    [data-bezel="nativeGlass"] .cube-screen {
      background-color: #0e1016;
      box-shadow: inset 0 0 0 1px #ffffff0f;
    }

    [data-grid="true"] .cube-screen::after {
      content: "";
      position: absolute;
      inset: 0;
      z-index: 3;
      pointer-events: none;
      opacity: 0.04;
      background: repeating-linear-gradient(#0008 0 0.5px, transparent 0.5px 3px),
        repeating-linear-gradient(90deg, #0008 0 0.5px, transparent 0.5px 3px);
    }

    .cube-screen.full-orange {
      background: linear-gradient(145deg, #F57230 0%, #F06A28 55%, #E6601F 100%);
      color: var(--orange-ink);
    }

    .top-bar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: calc(4 * var(--u));
      min-width: 0;
      font-size: calc(11 * var(--u));
      font-weight: 600;
      z-index: 2;
    }

    .top-left {
      display: flex;
      align-items: center;
      gap: calc(5.5 * var(--u));
      min-width: 0;
    }

    .agent-mark {
      display: inline-flex;
      align-items: center;
      gap: calc(3 * var(--u));
      flex: none;
    }

    .agent-icon {
      width: calc(15 * var(--u));
      height: calc(15 * var(--u));
      object-fit: contain;
    }

    .agent-icon.template {
      background: var(--agent-ink, #AFC5FD);
      -webkit-mask: var(--mark) center / contain no-repeat;
      mask: var(--mark) center / contain no-repeat;
    }

    .agent-pill {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-family: var(--mono);
      font-size: calc(7.5 * var(--u));
      font-weight: 800;
      padding: calc(1.6 * var(--u)) calc(3.7 * var(--u));
      border-radius: 999px;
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
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .time-phrase strong { color: var(--cream); font-weight: 600; }

    .full-orange .time-phrase {
      color: rgba(22, 18, 16, 0.82);
      font-family: var(--mono);
    }

    .pager-dots {
      display: flex;
      flex: none;
      gap: calc(4 * var(--u));
      align-items: center;
    }

    .dot {
      width: calc(4.2 * var(--u));
      height: calc(4.2 * var(--u));
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.24);
    }

    .dot.active {
      background: var(--cream);
      width: calc(5.2 * var(--u));
      height: calc(5.2 * var(--u));
    }

    .dot.urgent {
      background: var(--your-turn);
      box-shadow: 0 0 8px var(--your-turn);
    }

    #mainContent {
      display: grid;
      align-items: center;
      min-width: 0;
      min-height: 0;
      z-index: 2;
    }

    .hero-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: calc(6 * var(--u));
    }

    .hero-text {
      min-width: 0;
      font-size: calc(41.5 * var(--u));
      font-weight: 750;
      line-height: 0.99;
      letter-spacing: -0.04em;
    }

    .hero-text.compact {
      font-size: calc(34 * var(--u));
    }

    .hero-top { color: var(--cream); }
    .full-orange .hero-top, .full-orange .hero-bottom { color: var(--orange-ink); }
    .full-orange .hero-text { font-size: calc(45 * var(--u)); }

    .asterisk-wrap {
      width: calc(var(--lamp, 35) * var(--u));
      height: calc(var(--lamp, 35) * var(--u));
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

    .sky-svg {
      width: 100%;
      height: 100%;
      overflow: visible;
    }

    .mascot-group {
      display: grid;
      justify-items: center;
      flex: none;
      padding-inline-end: var(--u);
    }

    .mascot {
      --high: #FFFAF0;
      --mid: #F1EADD;
      --low: #CFC5B5;
      --eye: #161513;
      --eye-top: 47%;
      display: block;
      position: relative;
      width: calc(var(--avatar, 52) * var(--u));
      aspect-ratio: 1.08;
      clip-path: polygon(\#(mascotOutline));
      background: radial-gradient(ellipse at 34% 14%, var(--high), var(--mid) 53%, var(--low) 100%);
      transform-origin: 50% 90%;
      animation: mascotBreathe 4s ease-in-out infinite;
    }

    .mascot[data-palette="violet"] { --base: #6438FF; --eye: #FFF8FF; }
    .mascot[data-palette="coral"] { --base: #FF5C48; --eye: #FFF9F5; }
    .mascot[data-palette="mint"] { --base: #0F9F7A; --eye: #F5FFF9; }
    .mascot[data-palette="amber"] { --base: #FFBE3D; --eye: #2B1B00; }
    .mascot[data-palette="statusSync"] { --base: var(--bloom); }

    .mascot:not([data-palette="cream"]) {
      --high: color-mix(in srgb, var(--base), white 28%);
      --mid: color-mix(in srgb, var(--base), black 4%);
      --low: color-mix(in srgb, var(--base), black 48%);
    }

    .mascot::before, .mascot::after {
      content: "";
      position: absolute;
      top: var(--eye-top);
      left: 34%;
      width: 8%;
      height: 13%;
      border-radius: 99px;
      background: var(--eye);
      transform: translate(-50%, -50%);
    }

    .mascot::after { left: 61%; }
    .mascot-group[data-mood="team_work"] .mascot:not(.mini) { --eye-top: 59%; }
    .mascot-group[data-mood="team_work"] .mascot:not(.mini)::before { width: 15%; height: 15%; }
    .mascot-group[data-mood="team_work"] .mascot:not(.mini)::after { width: 11%; height: 11%; }
    .mascot-group[data-mood="still_there"] .mascot { --eye-top: 56%; }
    .mascot-group[data-mood="still_there"] .mascot::before,
    .mascot-group[data-mood="still_there"] .mascot::after { width: 12%; height: 3%; }
    .mascot-group[data-mood="your_turn"] .mascot::before,
    .mascot-group[data-mood="your_turn"] .mascot::after { width: 13%; height: 16%; }
    .mascot-group[data-mood="all_set"] .mascot::before,
    .mascot-group[data-mood="all_set"] .mascot::after {
      width: 15%;
      height: 12%;
      border: calc(1.5 * var(--u)) solid var(--eye);
      border-bottom: 0;
      border-radius: 100% 100% 0 0;
      background: transparent;
    }

    .mascot-crew {
      display: flex;
      align-items: center;
      gap: calc(2 * var(--u));
      margin-top: calc(-1 * var(--u));
      font: 600 calc(8 * var(--u)) var(--mono);
      color: var(--bloom);
    }

    .cloud-crew {
      display: flex;
      align-items: center;
      gap: calc(2 * var(--u));
      margin-top: calc(-5 * var(--u));
      font: 600 calc(8 * var(--u)) var(--mono);
      color: var(--cream);
    }

    .cloud-mini {
      width: calc(15 * var(--u));
      height: calc(15 * var(--u));
      display: block;
    }

    .mascot.mini {
      --avatar: 14;
      animation: mascotGrow 350ms cubic-bezier(0.18, 0.84, 0.26, 1) both;
    }

    @keyframes mascotBreathe {
      0%, 100% { transform: translateY(0) scaleY(1); }
      50% { transform: translateY(-3%) scaleY(1.035); }
    }

    @keyframes mascotGrow {
      from { transform: translateY(-40%) scale(0.25); opacity: 0; }
      to { transform: translateY(0) scale(1); opacity: 1; }
    }

    .spin {
      animation: spinFlower 4.5s linear infinite;
    }

    .pulse {
      animation: pulseFlower 2.4s ease-in-out infinite;
    }

    .cloud-drift {
      animation: cloudDrift 3.8s ease-in-out infinite;
    }

    @keyframes spinFlower {
      from { transform: rotate(0deg); }
      to { transform: rotate(360deg); }
    }

    @keyframes pulseFlower {
      0%, 100% { transform: scale(0.97); opacity: 0.92; }
      50% { transform: scale(1.06); opacity: 1; }
    }

    @keyframes cloudDrift {
      0%, 100% { transform: translateX(-2%); }
      50% { transform: translateX(2%); }
    }

    .allow-wrap {
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: calc(7 * var(--u));
    }

    .allow-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
    }

    .allow-title {
      font-size: calc(26 * var(--u));
      font-weight: 750;
      letter-spacing: -0.03em;
      color: var(--your-turn);
    }

    .allow-prompt {
      font-size: calc(13 * var(--u));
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
      min-width: 0;
    }

    .project-tag {
      font-family: var(--mono);
      font-size: calc(9.5 * var(--u));
      color: var(--slate);
      margin-bottom: calc(2.5 * var(--u));
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .task-title {
      font-size: calc(13 * var(--u));
      font-weight: 600;
      line-height: 1.24;
      color: rgba(243, 238, 226, 0.9);
      display: -webkit-box;
      -webkit-line-clamp: 2;
      -webkit-box-orient: vertical;
      overflow: hidden;
      overflow-wrap: anywhere;
    }

    .full-orange .task-title {
      color: var(--orange-ink);
      font-weight: 600;
    }

    .alert-caret {
      display: inline-block;
      width: calc(2.3 * var(--u));
      height: calc(11 * var(--u));
      border-radius: 2px;
      background: var(--orange-ink);
    }

    .clock-stack {
      font-size: calc(58 * var(--u));
      font-weight: 750;
      line-height: 0.94;
      letter-spacing: -0.04em;
      font-variant-numeric: tabular-nums;
    }

    .clock-min { color: rgba(243, 238, 226, 0.74); }
    .clock-date { font-size: calc(12.5 * var(--u)); font-weight: 600; }
    .clock-day { color: var(--all-set); font-weight: 700; margin-right: 6px; }
    .weather-clock {
      font-size: calc(30 * var(--u));
      font-weight: 750;
      font-variant-numeric: tabular-nums;
    }

    #weatherCanvas {
      position: absolute;
      inset: 0;
      width: 100%;
      height: 100%;
      display: none;
    }

    .controls {
      display: flex;
      align-items: center;
      gap: 2px;
      justify-content: center;
      margin-top: 12px;
      padding: 1px 5px;
      border-radius: 999px;
      background: #ffffff12;
      backdrop-filter: blur(26px) saturate(190%);
      -webkit-backdrop-filter: blur(26px) saturate(190%);
      box-shadow: inset 0 1px 0 #ffffff30, inset 0 0 0 1px #ffffff17, 0 8px 22px #0007;
    }

    .btn {
      appearance: none;
      border: 0;
      background: transparent;
      color: var(--cream);
      font-size: 12px;
      font-weight: 600;
      min-width: 44px;
      min-height: 44px;
      padding: 0 10px;
      border-radius: 999px;
      cursor: pointer;
    }

    .btn.active {
      background: #9D9BFF20;
      color: #B9B8FF;
    }

    .btn:not(:disabled):hover { background-color: #ffffff14; }
    .btn:disabled { color: #7F8594; cursor: default; }
    .btn:focus-visible, .code-input:focus-visible { outline: 2px solid var(--on-it); outline-offset: -2px; }
    .btn svg { display: block; width: 18px; height: 18px; margin: auto; }

    @media (prefers-reduced-motion: reduce) {
      .mascot, .mascot.mini, .spin, .pulse { animation: none; }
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

    .pairing-card .btn { width: 100%; }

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
      margin-bottom: 12px;
    }

    .status-meta {
      font-size: 11px;
      color: var(--slate);
      margin-top: 7px;
      min-height: 14px;
      text-align: center;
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

  <div class="controls" role="group" aria-label="Display controls">
    <button class="btn" id="prevBtn" aria-label="Previous session" title="Previous session"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m15 5-7 7 7 7"/></svg></button>
    <button class="btn" id="nextBtn" aria-label="Next session" title="Next session"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m9 5 7 7-7 7"/></svg></button>
    <button class="btn" id="themeBtn" aria-label="Display theme" title="Display theme"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="14" height="14" rx="3"/><path d="M7 21h11a3 3 0 0 0 3-3V8M10 7v8m-4-4h8"/></svg></button>
    <button class="btn" id="wakeBtn" aria-label="Keep awake" aria-pressed="false" title="Keep awake"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M19 5l-1.5 1.5m-11 11L5 19"/></svg></button>
    <button class="btn" id="pairBtn" aria-label="Pairing code" title="Pairing code"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="5" y="10" width="14" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3m-4 5v2"/></svg></button>
  </div>
  <div class="status-meta" id="connStatus" role="status">Connecting…</div>

  <div class="pairing-overlay" id="pairingOverlay" role="dialog" aria-modal="true" aria-labelledby="pairingTitle">
    <form class="pairing-card" id="pairingForm">
      <h2 id="pairingTitle">FizzBox Pairing</h2>
      <p id="pairingHint">Enter the 6-digit code shown in the FizzBox menu bar.</p>
      <input class="code-input" id="codeInput" type="text" inputmode="numeric" pattern="[0-9]{6}" maxlength="6" autocomplete="off" aria-label="6-digit pairing code" aria-describedby="pairingHint" required />
      <button class="btn active" id="saveCodeBtn" type="submit">Connect</button>
    </form>
  </div>

  <script>
    const ACCENTS = {
      on_it: '#9D9BFF',
      team_work: '#9D9BFF',
      your_turn: '#FF6A2B',
      over_to_you: '#E39BFF',
      all_set: '#7FE65A',
      check_in: '#FF5247',
      still_there: '#9EA4B2',
      idle: '#7F97B3'
    };

    const CLOUD_PALETTES = {
      ink: { body: '#3B3547', eye: '#FFFDF7' },
      cream: { body: '#F1EADD', eye: '#161513' },
      violet: { body: '#6438FF', eye: '#FFF8FF' },
      coral: { body: '#FF5C48', eye: '#FFF9F5' },
      mint: { body: '#0F9F7A', eye: '#F5FFF9' },
      amber: { body: '#FFBE3D', eye: '#2B1B00' }
    };

    const HEADLINES = {
      on_it: ['on', 'it.'],
      team_work: ['team', 'work.'],
      your_turn: ['your', 'turn.'],
      over_to_you: ['over', 'to you.'],
      all_set: ['all', 'set.'],
      check_in: ['check', 'in.'],
      still_there: ['still', 'there?'],
      idle: ['all', 'quiet.']
    };

    const AGENT_IMAGES = {\#(agentImages)};
    const AGENT_TAGS = { claude: 'Claude', codex: 'Codex', antigravity: 'AGY', cursor: 'Cursor', t3: 'T3', generic: 'Agent' };
    const URGENT = ['your_turn', 'over_to_you', 'check_in'];
    const THEMES = ['mirror', 'card', 'weather'];
    const THEME_NAMES = { mirror: 'Follow Mac', card: 'Status Card', weather: 'Agent Weather' };
    const rendered = new WeakMap();
    let state = { sessions: [], preferences: {} };
    let themeOverride = 'mirror';
    let manualSessionID = null;
    let wakeLock = null;
    let keepAwake = false;
    let weatherFrame = null;
    const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)');
    let ws = null;
    let reconnectTimer = null;
    let reconnectDelay = 1000;
    let clockTimer = null;
    let flipTimer = null;
    let weatherLastFrame = 0;
    let weatherWells = null;
    let weatherWellsKey = '';
    let editingPairing = false;
    let pairingRejected = false;
    const initialQuery = new URLSearchParams(location.search);
    let pairingCode = initialQuery.get('code') || localStorage.getItem('fizzbox_code') || '';
    if (initialQuery.has('code')) history.replaceState(null, '', location.pathname + location.hash);

    const shellEl = document.getElementById('cubeTap');
    const screenEl = document.getElementById('screen');
    const topBarEl = document.getElementById('topBar');
    const mainEl = document.getElementById('mainContent');
    const footerEl = document.getElementById('footer');
    const weatherCanvas = document.getElementById('weatherCanvas');
    const connStatusEl = document.getElementById('connStatus');
    const themeBtn = document.getElementById('themeBtn');
    const prevBtn = document.getElementById('prevBtn');
    const nextBtn = document.getElementById('nextBtn');
    const wakeBtn = document.getElementById('wakeBtn');
    const pairBtn = document.getElementById('pairBtn');
    const pairingOverlay = document.getElementById('pairingOverlay');
    const codeInput = document.getElementById('codeInput');
    const pairingHint = document.getElementById('pairingHint');
    const pairingForm = document.getElementById('pairingForm');
    const controls = document.querySelector('.controls');

    function showPairing(visible) {
      pairingOverlay.classList.toggle('visible', visible);
      shellEl.inert = controls.inert = visible;
    }

    function updateMarkup(element, markup) {
      if (rendered.get(element) === markup) return;
      element.innerHTML = markup;
      rendered.set(element, markup);
    }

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

    function cloudSVG(color, cls, eye) {
      const body = 'M13.09 87.25L12.95 82.84L13.40 78.93L15.49 72.33L17.69 68.40L20.51 64.84L23.93 61.72L28.85 58.68L30.00 48.27L31.37 44.08L34.37 38.42L38.85 33.11L43.97 29.18L50.24 26.22L58.43 24.59L65.21 24.91L71.19 26.46L75.03 28.17L81.75 32.47L85.86 31.22L90.16 30.63L94.53 30.74L98.86 31.55L104.79 33.94L108.50 36.39L113.06 40.91L116.64 46.84L118.53 52.98L119.31 61.68L123.94 65.72L127.72 70.99L130.11 76.89L131.07 83.12L130.48 89.83L129.24 93.97L127.61 97.45L123.62 102.87L118.81 106.91L114.95 109.01L108.84 110.92L101.81 111.31L95.76 110.32L93.85 110.93L89.12 114.70L83.65 117.42L77.25 119.11L72.98 119.47L66.83 118.95L60.92 117.24L57.10 115.42L51.79 111.64L50.12 110.96L43.98 112.26L37.36 112.14L32.95 111.17L27.04 108.60L21.55 104.46L17.50 99.56L14.66 93.89Z';
      const eyes = [
        'M60.05 62.65L61.81 63.54L63.20 64.93L64.09 66.69L64.40 68.63L64.40 83.64L64.09 85.58L63.20 87.34L61.81 88.73L60.05 89.62L58.11 89.93L56.16 89.62L54.41 88.73L53.02 87.34L52.12 85.58L51.81 83.64L51.81 68.63L52.12 66.69L53.02 64.93L54.41 63.54L56.16 62.65L58.11 62.34Z',
        'M87.84 62.65L89.59 63.54L90.98 64.93L91.88 66.69L92.19 68.63L92.19 83.64L91.88 85.58L90.98 87.34L89.59 88.73L87.84 89.62L85.89 89.93L83.95 89.62L82.19 88.73L80.80 87.34L79.91 85.58L79.60 83.64L79.60 68.63L79.91 66.69L80.80 64.93L82.19 63.54L83.95 62.65L85.89 62.34Z'
      ];
      const ink = eye || eyeInk(color);
      const eyePaths = eyes.map(d => `<path d="${d}" fill="${ink}"/>`).join('');
      return `<svg class="sky-svg ${cls}" viewBox="11 22 122 100"><path d="${body}" fill="${color}"/>${eyePaths}</svg>`;
    }

    function eyeInk(color) {
      const match = /^#?([0-9a-f]{6})$/i.exec(String(color).trim());
      if (!match) return '#161513';
      const value = parseInt(match[1], 16);
      const r = (value >> 16) / 255;
      const g = ((value >> 8) & 255) / 255;
      const b = (value & 255) / 255;
      return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.42 ? '#161513' : '#FFFDF7';
    }

    function escapeHTML(str) {
      return String(str || '').replace(/[&<>"']/g, s => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[s]));
    }

    function agentMark(session, orange = false) {
      const tag = AGENT_TAGS[session.agent] || AGENT_TAGS.generic;
      const image = Object.hasOwn(AGENT_IMAGES, session.agent) ? AGENT_IMAGES[session.agent] : null;
      const ink = orange ? 'var(--orange-ink)' : (session.agent === 'cursor' ? 'var(--cream)' : '#AFC5FD');
      const logo = image && (orange || session.agent === 'cursor' || session.agent === 'codex')
        ? `<span class="agent-icon template" style="--mark:url(${image});--agent-ink:${ink}"></span>`
        : image ? `<img class="agent-icon" src="${image}" alt="">` : `<span class="agent-pill">${tag}</span>`;
      const badge = session.orchestratedByT3 && session.agent !== 't3' ? '<span class="agent-pill">T3</span>' : '';
      return `<span class="agent-mark" role="img" aria-label="${tag}${badge ? ' via T3' : ''}">${logo}${badge}</span>`;
    }

    function companion(session, accent, compact = false, allow = false) {
      const count = session.status === 'team_work' && Number.isInteger(session.activeSubagentCount)
        ? Math.max(session.activeSubagentCount, 0) : 0;
      const style = state.preferences.heroIndicatorStyle;
      const animation = ['on_it', 'team_work'].includes(session.status) ? 'spin' :
        (['all_set', 'your_turn', 'over_to_you'].includes(session.status) ? 'pulse' : '');
      if (style === 'cloud') {
        const size = allow ? 36 : compact ? 62 : 74;
        const visible = Math.min(count, 4);
        const cloudClass = animation === 'pulse' ? 'pulse' : 'cloud-drift';
        const palette = CLOUD_PALETTES[state.preferences.cloudPalette];
        const body = palette ? palette.body : accent;
        const eye = palette ? palette.eye : eyeInk(accent);
        const crew = visible
          ? `<div class="cloud-crew">${Array.from({ length: visible }, () =>
              `<span class="cloud-mini">${cloudSVG(body, '', eye)}</span>`
            ).join('')}${count > visible ? `<span>+${count - visible}</span>` : ''}</div>`
          : '';
        return `<div class="mascot-group" data-mood="${escapeHTML(session.status)}" style="--avatar:${size}" aria-hidden="true">
          <div class="asterisk-wrap" style="--lamp:${size}">${cloudSVG(body, cloudClass, eye)}</div>
          ${crew}
        </div>`;
      }
      if (style !== 'octopus') {
        const size = allow ? 19 : compact ? 30 : 35;
        return `<div class="asterisk-wrap" style="--lamp:${size}" aria-hidden="true">${asteriskSVG(accent, animation)}</div>`;
      }
      const palette = ['cream', 'statusSync', 'violet', 'coral', 'mint', 'amber'].includes(state.preferences.octopusPalette)
        ? state.preferences.octopusPalette : 'cream';
      const visible = Math.min(count, 4);
      const minis = '<span class="mascot mini" data-palette="violet"></span>'.repeat(visible);
      const extra = count > visible ? `<span>+${count - visible}</span>` : '';
      const mascotSize = allow ? 26 : compact ? 52 : 60;
      return `<div class="mascot-group" data-mood="${escapeHTML(session.status)}" style="--avatar:${mascotSize}" aria-hidden="true">
        <span class="mascot" data-palette="${palette}"></span>
        ${visible ? `<div class="mascot-crew">${minis}${extra}</div>` : ''}
      </div>`;
    }

    function formatClock(d) {
      const hh = String(d.getHours()).padStart(2, '0');
      const mm = String(d.getMinutes()).padStart(2, '0');
      return { hh, mm, full: `${hh}:${mm}` };
    }

    function formatDuration(session) {
      let secs = session.durationSeconds;
      if (secs == null || !['all_set', 'check_in'].includes(session.status)) {
        const startMs = session.startedAt ? new Date(session.startedAt).getTime() : Date.now();
        const endMs = session.completedAt ? new Date(session.completedAt).getTime() : Date.now();
        const start = Number.isFinite(startMs) ? startMs : Date.now();
        const end = Number.isFinite(endMs) ? endMs : Date.now();
        secs = Math.max(0, Math.floor((end - start) / 1000));
      }
      if (secs < 60) return '<1m';
      const mins = Math.floor(secs / 60);
      if (mins < 60) return `${mins}m`;
      const h = Math.floor(mins / 60);
      const rm = mins % 60;
      return rm === 0 ? `${h}h` : `${h}h ${rm}m`;
    }

    function activeSession() {
      return state.sessions.find(session => session.id === manualSessionID)
        || state.sessions.find(session => session.id === state.selectedSessionID)
        || state.sessions[0];
    }

    function displayTheme() {
      if (themeOverride !== 'mirror') return themeOverride;
      if (state.preferences.pinnedIdleTheme) return 'clock';
      return state.preferences.workTheme === 'agentWeather' ? 'weather' : 'card';
    }

    function stepSession(direction) {
      const list = state.sessions;
      if (list.length < 2) return;
      const current = list.findIndex(session => session.id === activeSession()?.id);
      manualSessionID = list[(current + direction + list.length) % list.length].id;
      render();
    }

    function render() {
      const now = new Date();
      const clock = formatClock(now);
      const sess = activeSession();
      const list = state.sessions;
      const theme = displayTheme();
      const bezel = state.preferences.bezelStyle || 'obsidianBlack';
      shellEl.dataset.bezel = bezel;
      shellEl.dataset.grid = String(bezel !== 'nativeGlass' && state.preferences.showPixelGridOverlay !== false);
      prevBtn.disabled = nextBtn.disabled = list.length < 2;
      themeBtn.classList.toggle('active', themeOverride !== 'mirror');
      themeBtn.title = `Display: ${THEME_NAMES[themeOverride]}`;
      themeBtn.setAttribute('aria-label', themeBtn.title);
      const isClock = !sess || theme === 'clock';
      const isWeather = !isClock && theme === 'weather';
      const isFullOrange = !isClock && !isWeather && sess.status === 'your_turn' && state.preferences.alertCardStyle === 'fullOrange';
      const accent = isClock ? ACCENTS.idle : (ACCENTS[sess.status] || ACCENTS.on_it);
      weatherCanvas.style.display = isWeather ? 'block' : 'none';
      if (isWeather && weatherFrame === null && !document.hidden) {
        weatherFrame = requestAnimationFrame(drawWeatherLoop);
      } else if (!isWeather && weatherFrame !== null) {
        cancelAnimationFrame(weatherFrame);
        weatherFrame = null;
      }
      screenEl.classList.toggle('full-orange', isFullOrange);
      screenEl.style.setProperty('--bloom', accent);

      if (isClock) {
        const days = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
        const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
        updateMarkup(topBarEl, `<div class="top-left"><div class="asterisk-wrap" style="--lamp:13" aria-hidden="true">${asteriskSVG(ACCENTS.idle, '')}</div><span class="time-phrase">${sess ? 'standby' : 'no sessions'}</span></div>`);
        updateMarkup(mainEl, `
          <div class="hero-row">
            <div class="clock-stack">
              <div>${clock.hh}</div>
              <div class="clock-min">${clock.mm}</div>
            </div>
            <div class="asterisk-wrap" style="--lamp:50" aria-hidden="true">${asteriskSVG('#353D4B', '')}</div>
          </div>`);
        updateMarkup(footerEl, `<div class="clock-date"><span class="clock-day">${days[now.getDay()]}</span><span>${months[now.getMonth()]} ${now.getDate()}</span></div>`);
        return;
      }

      if (isWeather) {
        const urgent = list.filter(s => URGENT.includes(s.status)).length;
        const working = list.filter(s => s.status === 'on_it' || s.status === 'team_work').length;
        const label = urgent ? `${urgent} ask you` : working ? `${working} working` : 'all quiet';
        updateMarkup(topBarEl, `<div class="top-left"><div class="asterisk-wrap" style="--lamp:12" aria-hidden="true">${asteriskSVG(urgent ? ACCENTS.your_turn : ACCENTS.on_it, '')}</div><span style="color:${urgent ? 'var(--your-turn)' : 'var(--on-it)'}">${label}</span></div>`);
        updateMarkup(mainEl, '');
        updateMarkup(footerEl, `<div class="weather-clock">${clock.full}</div>`);
        return;
      }

      if (isFullOrange) {
        const tag = (sess.projectName || AGENT_TAGS[sess.agent] || 'Agent').toUpperCase();
        updateMarkup(topBarEl, `<div class="top-left">${agentMark(sess, true)}<span class="time-phrase">${escapeHTML(tag)}</span></div><span class="time-phrase">${clock.full}</span>`);
        updateMarkup(mainEl, '<div class="hero-row"><div class="hero-text"><div class="hero-top">your</div><div class="hero-bottom">turn.</div></div></div>');
        updateMarkup(footerEl, `<div class="task-title">${escapeHTML(sess.title)} <span class="alert-caret" aria-hidden="true"></span></div>`);
        return;
      }

      const dur = escapeHTML(formatDuration(sess));
      const completed = ['all_set', 'check_in'].includes(sess.status);
      let phrase = completed ? `took <strong>${dur}</strong>` : `<strong>${dur}</strong> so far`;
      if (sess.status === 'team_work' && sess.activeSubagentCount > 0) {
        const count = sess.activeSubagentCount;
        phrase = count === 1 ? '<strong>1 subagent</strong>' : `<strong>${escapeHTML(count)} subagents</strong>`;
      }
      const dots = list.length > 1
        ? `<div class="pager-dots" aria-hidden="true">${list.slice(0, 5).map(item => {
            const cls = item.id === sess.id ? 'active' : (URGENT.includes(item.status) ? 'urgent' : '');
            return `<span class="dot ${cls}"></span>`;
          }).join('')}</div>`
        : '';

      updateMarkup(topBarEl, `<div class="top-left">${agentMark(sess)}<span class="time-phrase">${phrase}</span></div>${dots}`);

      const canFlip = sess.status === 'your_turn' && sess.promptSummary && sess.promptSummary.trim().length > 0;
      const showAllow = canFlip && (Math.floor(Date.now() / 3500) % 2 === 1);

      if (showAllow) {
        updateMarkup(mainEl, `
          <div class="allow-wrap">
            <div class="allow-head">
              <div class="allow-title">allow.</div>
              ${companion(sess, accent, true, true)}
            </div>
            <div class="allow-prompt">${escapeHTML(sess.promptSummary)}</div>
          </div>`);
        updateMarkup(footerEl, `<div class="project-tag">${escapeHTML(sess.title)}</div>`);
      } else {
        const [topWord, bottomWord] = HEADLINES[sess.status] || ['on', 'it.'];
        const compact = ['over_to_you', 'still_there', 'team_work'].includes(sess.status);
        updateMarkup(mainEl, `
          <div class="hero-row">
            <div class="hero-text${compact ? ' compact' : ''}">
              <div class="hero-top">${escapeHTML(topWord)}</div>
              <div class="hero-bottom" style="color:${accent}">${escapeHTML(bottomWord)}</div>
            </div>
            ${companion(sess, accent, compact)}
          </div>`);
        updateMarkup(footerEl, `
          ${sess.projectName ? `<div class="project-tag">${escapeHTML(sess.projectName)}</div>` : ''}
          <div class="task-title">${escapeHTML(sess.title)}</div>`);
      }
    }

    function canFlipActive() {
      const sess = activeSession();
      if (!sess) return false;
      const theme = displayTheme();
      if (theme === 'clock' || theme === 'weather') return false;
      if (sess.status !== 'your_turn') return false;
      if (state.preferences.alertCardStyle === 'fullOrange') return false;
      return Boolean(sess.promptSummary && sess.promptSummary.trim().length);
    }

    function scheduleFlip() {
      clearTimeout(flipTimer);
      flipTimer = null;
      if (!canFlipActive() || document.hidden) return;
      const delay = 3500 - (Date.now() % 3500) + 20;
      flipTimer = setTimeout(() => {
        render();
        scheduleFlip();
      }, delay);
    }

    function scheduleClockTick() {
      clearTimeout(clockTimer);
      const now = new Date();
      const delay = 60000 - now.getSeconds() * 1000 - now.getMilliseconds() + 30;
      clockTimer = setTimeout(() => {
        render();
        scheduleClockTick();
      }, delay);
    }

    function drawWeatherLoop(ts) {
      if (!document.hidden) {
        if (ts - weatherLastFrame < 33) {
          weatherFrame = requestAnimationFrame(drawWeatherLoop);
          return;
        }
        weatherLastFrame = ts;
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
        const phase = reduceMotion.matches ? 0 : ts / 1000;

        const wellsKey = `${w}x${h}x${cols}x${rows}`;
        if (weatherWellsKey !== wellsKey || weatherWells === null) {
          const wells = new Path2D();
          for (let row = 0; row < rows; row++) {
            for (let col = 0; col < cols; col++) {
              const cx = (col + 0.5) * cw;
              const cy = (row + 0.5) * ch;
              wells.moveTo(cx + r, cy);
              wells.arc(cx, cy, r, 0, Math.PI * 2);
            }
          }
          weatherWells = wells;
          weatherWellsKey = wellsKey;
        }

        const heads = new Array(cols);
        for (let col = 0; col < cols; col++) {
          const speed = 5.0 + ((col * 7) % 5) * 1.3;
          const offset = ((col * 13 + 5) % 19) * 1.1;
          heads[col] = ((phase * speed + offset) % 22) - 2;
        }

        ctx.fillStyle = 'rgba(255,255,255,0.045)';
        ctx.fill(weatherWells);

        for (let row = 0; row < rows; row++) {
          for (let col = 0; col < cols; col++) {
            const cx = (col + 0.5) * cw;
            const cy = (row + 0.5) * ch;
            const dist = heads[col] - row;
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
      weatherFrame = document.hidden || reduceMotion.matches ? null : requestAnimationFrame(drawWeatherLoop);
    }

    function updateWakeButton(active) {
      wakeBtn.classList.toggle('active', active);
      wakeBtn.setAttribute('aria-pressed', String(active));
    }

    async function requestWakeLock() {
      if (!keepAwake || wakeLock || document.hidden) return;
      try {
        const lock = await navigator.wakeLock.request('screen');
        if (!keepAwake) {
          await lock.release();
          return;
        }
        wakeLock = lock;
        updateWakeButton(true);
        lock.addEventListener('release', () => {
          if (wakeLock !== lock) return;
          wakeLock = null;
          updateWakeButton(false);
        }, { once: true });
      } catch (_) {
        keepAwake = false;
        updateWakeButton(false);
        connStatusEl.textContent = 'Could not keep the screen awake.';
      }
    }

    function applySnapshot(payload) {
      const snapshot = payload?.snapshot ?? payload;
      if (!Array.isArray(snapshot?.sessions)) return;
      const selected = snapshot.sessions.find(session => session.id === snapshot.selectedSessionID);
      if ((state.selectedSessionID !== selected?.id && URGENT.includes(selected?.status)) ||
          !snapshot.sessions.some(session => session.id === manualSessionID)) {
        manualSessionID = null;
      }
      state = { ...snapshot, preferences: payload.preferences ?? snapshot.preferences ?? {} };
      render();
      scheduleFlip();
    }

    async function pollState() {
      if (!pairingCode || editingPairing || pairingRejected) return;
      if (ws?.readyState === WebSocket.OPEN) return;
      const code = pairingCode;
      try {
        const res = await fetch(`/api/state?code=${encodeURIComponent(code)}`);
        if (code !== pairingCode || editingPairing) return;
        if (res.status === 401 || res.status === 403) {
          pairingRejected = true;
          closeSocket();
          showPairing(true);
          pairingHint.textContent = 'That code did not match. Check the code on your Mac.';
          connStatusEl.textContent = 'Pairing required.';
          return;
        }
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        const data = await res.json();
        if (code !== pairingCode || editingPairing) return;
        applySnapshot(data);
        showPairing(false);
        connStatusEl.textContent = '';
      } catch (_) {
        if (code === pairingCode && ws?.readyState !== WebSocket.OPEN) {
          connStatusEl.textContent = 'Reconnecting to your Mac…';
        }
      }
    }

    function closeSocket() {
      clearTimeout(reconnectTimer);
      const socket = ws;
      ws = null;
      if (socket) socket.close();
    }

    function connectWS() {
      closeSocket();
      if (!pairingCode || pairingRejected) return;
      const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
      const socket = new WebSocket(`${proto}//${location.host}/ws?code=${encodeURIComponent(pairingCode)}`);
      ws = socket;
      socket.onopen = () => {
        if (socket !== ws || editingPairing) return;
        reconnectDelay = 1000;
        showPairing(false);
        connStatusEl.textContent = '';
      };
      socket.onmessage = (event) => {
        if (socket !== ws) return;
        try {
          applySnapshot(JSON.parse(event.data));
        } catch (_) {
          connStatusEl.textContent = 'Could not read the live update.';
        }
      };
      socket.onclose = () => {
        if (socket !== ws) return;
        ws = null;
        reconnectTimer = setTimeout(connectWS, reconnectDelay);
        reconnectDelay = Math.min(15000, reconnectDelay * 2);
        pollState();
      };
    }

    shellEl.addEventListener('click', () => stepSession(1));
    prevBtn.addEventListener('click', () => stepSession(-1));
    nextBtn.addEventListener('click', () => stepSession(1));

    themeBtn.addEventListener('click', () => {
      themeOverride = THEMES[(THEMES.indexOf(themeOverride) + 1) % THEMES.length];
      if (themeOverride === 'mirror') manualSessionID = null;
      render();
      scheduleFlip();
    });

    if (!('wakeLock' in navigator)) {
      wakeBtn.disabled = true;
      wakeBtn.title = 'Keep awake is unavailable in this browser or connection';
      wakeBtn.setAttribute('aria-label', wakeBtn.title);
    }
    wakeBtn.addEventListener('click', async () => {
      keepAwake = !keepAwake;
      if (keepAwake) await requestWakeLock();
      else if (wakeLock) await wakeLock.release();
    });

    pairBtn.addEventListener('click', () => {
      editingPairing = true;
      codeInput.value = pairingCode;
      showPairing(true);
      codeInput.focus();
    });

    function cancelPairing() {
      if (!editingPairing) return;
      editingPairing = false;
      showPairing(false);
      pairBtn.focus();
    }
    pairingOverlay.addEventListener('click', event => {
      if (event.target === pairingOverlay) cancelPairing();
    });
    pairingOverlay.addEventListener('keydown', event => {
      if (event.key === 'Escape') cancelPairing();
    });

    pairingForm.addEventListener('submit', event => {
      event.preventDefault();
      const val = codeInput.value.trim();
      if (!/^[0-9]{6}$/.test(val)) return;
      editingPairing = pairingRejected = false;
      pairingCode = val;
      localStorage.setItem('fizzbox_code', val);
      codeInput.blur();
      pairingHint.textContent = 'Connecting to your Mac…';
      pollState();
      connectWS();
    });

    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) {
        pollState();
        requestWakeLock();
        if (displayTheme() === 'weather' && weatherFrame === null) {
          weatherLastFrame = 0;
          weatherFrame = requestAnimationFrame(drawWeatherLoop);
        }
      } else if (weatherFrame !== null) {
        cancelAnimationFrame(weatherFrame);
        weatherFrame = null;
      }
    });

    scheduleClockTick();
    scheduleFlip();
    render();
    if (pairingCode) {
      localStorage.setItem('fizzbox_code', pairingCode);
      pollState();
      connectWS();
    } else {
      showPairing(true);
    }
  </script>
</body>
</html>
"""#
}
