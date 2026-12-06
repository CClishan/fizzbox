/* FizzBox landing — vanilla ES module. No runtime fetch, no external dependencies. */

const COPY = {
  repoUrl: "https://github.com/CClishan/fizzbox",
  zh: {
    meta: {
      title: "FizzBox — 跑着谁、等谁批、谁改完了，一眼看清。",
      description:
        "给桌面摆一块 1:1 OLED 小方屏：只读采集 T3 Code、Codex、Antigravity 并可选接入 Claude Code、Cursor，支持 macOS 26 原生 Liquid Glass、3D 小章鱼与局域网 iPhone 副屏。",
    },
    nav: {
      skip: "跳到主要内容",
      label: "主导航",
      views: "十种画面",
      mirror: "手机副屏",
      features: "工程细节",
      interactions: "桌面交互",
      faq: "常见问题",
      backHome: "koroo.top",
      githubCta: "GitHub 源码",
      langSwitch: "EN",
      langAria: "Switch to English",
    },
    hero: {
      lead: "跑着谁、等谁批、谁改完了。",
      rest: "给桌面摆一块 1:1 OLED 小方屏，也把同一个状态镜像到旁边的 iPhone。",
      primaryCta: "下载 macOS 公开版",
      secondaryCta: "GitHub 源码",
      note: "Apple Silicon · macOS 15+ · macOS 26 原生 Liquid Glass",
      stageCaption: "FizzBox 桌面方屏交互预览 — 切换材质、状态、十种画面与 3D 小章鱼",
      controls: {
        skinLabel: "表壳",
        statusLabel: "状态",
        screenLabel: "画面",
        mascotLabel: "指示物",
        cycleScreenBtn: "轮巡十屏",
        toggleMascotBtn: "星花 / 小章鱼",
        pokeBtn: "戳一下小章鱼",
        skins: {
          obsidianBlack: "哑光黑",
          ceramicWhite: "温润白",
          framelessGlass: "无边框",
          nativeGlass: "原生玻璃",
        },
        statuses: {
          on_it: "在跑",
          your_turn: "轮到你了",
          over_to_you: "等你回答",
          all_set: "跑完了",
          check_in: "这轮失败",
          still_there: "状态未知",
        },
        screenNames: {
          glanceCard: "状态大字卡",
          agentWeather: "Agent 天气",
          fireflies: "萤火虫",
          sokoban: "推箱子",
          clock: "时钟",
          aquarium: "鱼缸",
          garden: "花园",
          lavaLamp: "熔岩灯",
          matrixRain: "代码雨",
          sky: "天空",
        },
        mascot: {
          asterisk: "星花",
          octopus: "3D 小章鱼",
        },
      },
      sampleCards: {
        on_it: {
          agent: "antigravity",
          agentLabel: "Antigravity",
          orchestratedByT3: true,
          status: "on_it",
          headlineTop: "on",
          headlineBottom: "it.",
          timePhrase: "4m so far",
          projectName: "fizzbox",
          title: "梳理着陆页结构与双语文案规范",
          promptSummary: "",
        },
        your_turn: {
          agent: "claude",
          agentLabel: "Claude Code",
          orchestratedByT3: false,
          status: "your_turn",
          headlineTop: "your",
          headlineBottom: "turn.",
          timePhrase: "1m so far",
          projectName: "koroo-blog",
          title: "需要确认是否执行发布前验证命令",
          promptSummary: "Allow bash: swift test --filter HookInstallerTests",
        },
        over_to_you: {
          agent: "t3",
          agentLabel: "T3 Code",
          orchestratedByT3: true,
          status: "over_to_you",
          headlineTop: "over",
          headlineBottom: "to you.",
          timePhrase: "2m so far",
          projectName: "fizzbox",
          title: "等待选择表壳默认尺寸与弹窗提醒样式",
          promptSummary: "",
        },
        all_set: {
          agent: "codex",
          agentLabel: "Codex",
          orchestratedByT3: true,
          status: "all_set",
          headlineTop: "all",
          headlineBottom: "set.",
          timePhrase: "took 6m",
          projectName: "fizzdeck",
          title: "补全只读 SQLite 轮询测试并通过全量校验",
          promptSummary: "",
        },
        check_in: {
          agent: "cursor",
          agentLabel: "Cursor",
          orchestratedByT3: false,
          status: "check_in",
          headlineTop: "check",
          headlineBottom: "in.",
          timePhrase: "took 3m",
          projectName: "repo-dashboard",
          title: "本地构建命令退出码非零，等待查看报错",
          promptSummary: "",
        },
        still_there: {
          agent: "claude",
          agentLabel: "Claude Code",
          orchestratedByT3: false,
          status: "still_there",
          headlineTop: "still",
          headlineBottom: "there?",
          timePhrase: "5m so far",
          projectName: "notes-sync",
          title: "超过 5 分钟未见新的 Hook 事件回传",
          promptSummary: "",
        },
      },
    },
    showcase: {
      lead: "把切来切去的焦虑收进小方屏。",
      rest: "10 种画面、4 套表壳、1 只会盯住光标的小章鱼。",
      hint: "FizzBox 实机画面截图",
      tiles: [
        {
          id: "screens",
          lead: "十种 OLED 画面。",
          rest: "干活时看状态大字卡、Agent 天气、萤火虫或推箱子；全部闲下来，自动切换成时钟、鱼缸、花园、熔岩灯、代码雨或天空。",
          alt: "FizzBox 实机截图：状态大字卡、Agent 天气像素雨、萤火虫草地、推箱子以及满屏橙色 your turn 强提醒。",
        },
        {
          id: "chassis",
          lead: "四套硬件表壳。",
          rest: "哑光黑、温润白、无边框玻璃，以及 macOS 26 原生 Liquid Glass；可选 164 / 212 / 260pt 三挡尺寸和极淡 3px OLED 微网格纹理。",
          alt: "FizzBox 实机截图：哑光黑、温润白、无边框玻璃与 macOS 26 原生 Liquid Glass 折射表壳。",
        },
        {
          id: "octopus",
          lead: "星花或 3D 小章鱼。",
          rest: "3D 放样小章鱼自带 28 条动作与 9 种表情，支持 6 套配色；光标靠近会转头盯着你看，轻点一下还会眨眼、点头、弹跳或转圈。",
          alt: "FizzBox 实机截图：状态大字卡右侧的 3D 小章鱼伴侣随状态变换表情并响应鼠标凝视。",
        },
      ],
    },
    mirror: {
      kicker: "手机副屏",
      lead: "桌面有方屏，手机架上也能亮着。",
      rest: "内置 :41731 本地服务与 WebSocket 实时推送，iPhone Safari 输一次 6 位配对码即可同步纯黑 OLED 副屏。",
      note: "127.0.0.1:41731 · Bonjour _fizzbox._tcp · 添加到主屏幕启用常亮",
      stageAlt: "示意图：Mac 桌面上的 FizzBox 方屏与 MagSafe 支架上的 iPhone 纯黑 OLED 副屏保持实时同步。",
      pairingLabel: "配对码",
      liveBadge: "WebSocket 实时",
      wakeLockLabel: "常亮已开启",
      macLabel: "Mac 桌面方屏",
      phoneLabel: "iPhone OLED 副屏",
    },
    grid: {
      lead: "不抢焦点，不写脏配置，只干这一件事。",
      rest: "约 4.1 MB 原生 Swift 6 菜单栏应用，零第三方 SwiftPM 依赖。",
      items: [
        {
          icon: "cube",
          lead: "4.1 MB 纯原生 Swift 6。",
          rest: "零第三方 SwiftPM 依赖，MenuBarExtra 常驻菜单栏搭配独立 1:1 悬浮方屏，不进 Dock 也不占空间。",
        },
        {
          icon: "shield",
          lead: "只读 SQLite，绝不写库。",
          rest: "通过 SQLITE_OPEN_READONLY 自动读取 T3 Code statev2.sqlite、Codex state_5.sqlite 与 rollout 尾日志，以及 Antigravity conversation_summaries.db。",
        },
        {
          icon: "terminal",
          lead: "非破坏性一键 Hook。",
          rest: "Claude Code 与 Cursor 可选一键接入；写入前自动生成时间戳备份，保留原有 Otty、CodeGraph 或 Orca 等配置，卸载即还原。",
        },
        {
          icon: "activity",
          lead: "7 种真实状态按优先级排序。",
          rest: "覆盖 on it.、your turn.、over to you.、all set.、check in.、still there? 与 idle；多会话每 9 秒轮播，遇到需确认状态或手动选中即锁定。",
        },
        {
          icon: "layers",
          lead: "4 个工作屏 + 6 个待机屏。",
          rest: "工作态含状态大字卡、Agent 天气、萤火虫与推箱子；闲置自动切至时钟、鱼缸、花园、熔岩灯、代码雨或天空，也能手动固定。",
        },
        {
          icon: "glass",
          lead: "四款表壳与三挡尺寸。",
          rest: "哑光黑、温润白、无边框玻璃与 macOS 26 原生 Liquid Glass（macOS 15 自动回退 HUD 磨砂）；支持 164pt、212pt、260pt 与 3px OLED 微网格。",
        },
        {
          icon: "octopus",
          lead: "3D 放样小章鱼。",
          rest: "还原 Avatar Lab 放样几何体，内置 28 条动作曲线、9 种眼神表情与 6 套配色；随光标凝视追踪，点击触发眨眼、点头、弹跳或转圈。",
        },
        {
          icon: "sparkles",
          lead: "官方图标与无遮挡 T3 徽标。",
          rest: "内嵌 LobeHub 96×96 品牌图标，T3 Code 编排的子会话并排显示独立 T3 小胶囊；your turn. 支持 3 秒翻面显示 allow. 详情或满屏橙色强提醒。",
        },
        {
          icon: "mouse",
          lead: "方屏下方悬停控制条。",
          rest: "OLED 画面本身不堆任何按钮，闲置时下方区域完全点穿；仅在鼠标悬停时浮出上/下会话、轮巡十屏、切星花/小章鱼与一键跳转目标应用。",
        },
        {
          icon: "wifi",
          lead: "内置 :41731 局域网服务。",
          rest: "基于系统 Network.framework 提供 HTTP、WebSocket 推送与 Bonjour _fizzbox._tcp 广播，无需额外安装 Node 或后台守护进程。",
        },
        {
          icon: "smartphone",
          lead: "iPhone 纯黑 OLED 副屏。",
          rest: "菜单栏一键复制带 6 位配对码的局域网链接；单页 PWA 自动适配纯黑 OLED 背景并请求 Screen Wake Lock，架在桌边常亮不息屏。",
        },
        {
          icon: "clock",
          lead: "不抢键盘焦点的悬浮。",
          rest: "采用 non-activating NSPanel，写代码打字时绝不抢走焦点；可切置顶悬浮或桌面底层，拖拽贴近屏幕四边或显示器底部居中自动磁吸。",
        },
      ],
    },
    interactions: {
      badges: ["拖拽磁吸", "下方悬停条", "轻点小章鱼"],
      lead: "平时安静贴边，需要时一点直达。",
      rest: "方屏本身随时可以拖到屏幕四边或显示器底部居中磁吸；把鼠标停上去才在下方滑出极简控制条，切会话、巡十屏、唤回目标 IDE；正在等你的会话直接点一下画面就能跳回去。",
      boundary: "只读本机 SQLite · 仅局域网配对可见 · 零遥测无账号",
    },
    faq: {
      title: "常见问题。",
      subtitle: "权限安全、Hook 共存与本机运行细节。",
      items: [
        {
          q: "FizzBox 会修改我的项目数据库或上传对话内容吗？",
          aLead: "不会。FizzBox 只有本机进程，没有云端后端，也不收集任何遥测。",
          aRest: "对 T3 Code（statev2.sqlite）、Codex（state_5.sqlite 与 rollout 尾日志）和 Antigravity（conversation_summaries.db）均使用 SQLITE_OPEN_READONLY 只读打开；Hook 事件也只接受 127.0.0.1 回环请求。",
        },
        {
          q: "一键安装 Claude Code / Cursor Hooks 会覆盖我现有的 Hook 吗？",
          aLead: "不会覆盖，安装与卸载前都会自动生成带时间戳的备份文件。",
          aRest: "它只向 ~/.claude/settings.json 或 ~/.cursor/hooks.json 追加带有 fizzbox-hook 标识的条目，已有 Otty、CodeGraph、Orca 等规则会原样保留；点击卸载也只移除 FizzBox 自己的条目。",
        },
        {
          q: "哪些编码 Agent 开箱即用，哪些需要安装 Hook？",
          aLead: "T3 Code、Codex 与 Antigravity 检测到本机数据库即自动生效，Claude Code 与 Cursor 在菜单栏一键接入。",
          aRest: "此外本地服务还开放了回环地址 http://127.0.0.1:41731/api/event，任何自定义脚本或 CLI 都可以 POST JSON 上报状态。",
        },
        {
          q: "悬浮在屏幕上的小方屏会打断输入法或抢走键盘焦点吗？",
          aLead: "不会。桌面方屏基于无边界 non-activating NSPanel 实现。",
          aRest: "无论点击画面跳回工作区还是悬停操作下方控制条，都不会破坏当前窗口的输入上下文；也可以在菜单栏切到「桌面底层」或随时隐藏。",
        },
        {
          q: "macOS 15 和 macOS 26 的「原生玻璃」表壳有什么区别？",
          aLead: "macOS 26 直接调用系统原生的 NSGlassEffectView 呈现 Liquid Glass 折射材质。",
          aRest: "在 macOS 15 Sequoia 上会自动回退为系统级 NSVisualEffectView 磨砂质感，其余哑光黑、温润白和无边框玻璃在两个系统上表现一致。",
        },
        {
          q: "手机 OLED 副屏会把我的任务标题暴露到公网吗？",
          aLead: "不会。服务只运行在你的局域网内，并默认启用 6 位数字配对码校验。",
          aRest: "iPhone Safari 仅在同局域网下通过 IP:41731 与配对码访问 /api/state 和 /ws；在菜单栏可以随时刷新配对码，添加到主屏幕后即可触发常亮。",
        },
        {
          q: "首次打开提示「无法验证开发者」怎么办？FizzBox 收费吗？",
          aLead: "FizzBox 开源免费；公开打包默认使用 ad-hoc 签名，首次打开会被 Gatekeeper 拦一次。",
          aRest: "信任源码或安装包后，可在「系统设置 → 隐私与安全性」点「仍要打开」；也可以克隆仓库直接运行 ./scripts/build-app.sh --install 本机编译安装。",
        },
      ],
    },
    footer: {
      madeForMac: "专为 Mac 打造",
      copyright: "© 2026 FizzBox · 源码托管于 GitHub",
      colProduct: "页面导航",
      colLinks: "项目与源码",
      linksProduct: [
        { label: "十种 OLED 画面", href: "#views" },
        { label: "iPhone 副屏镜像", href: "#mirror" },
        { label: "工程与安全细节", href: "#features" },
        { label: "常见问题", href: "#faq" },
      ],
      linksExternal: [
        { label: "GitHub 仓库", href: "https://github.com/CClishan/fizzbox" },
        { label: "Releases 下载", href: "https://github.com/CClishan/fizzbox/releases" },
        { label: "反馈问题", href: "https://github.com/CClishan/fizzbox/issues" },
        { label: "返回 koroo.top", href: "/" },
      ],
    },
  },
  en: {
    meta: {
      title: "FizzBox — Know who’s running, waiting, or done.",
      description:
        "A 1:1 OLED desktop cube for macOS that watches T3 Code, Codex, Antigravity, Claude Code, and Cursor—with Native Liquid Glass on macOS 26, a 3D octopus, and a LAN iPhone mirror.",
    },
    nav: {
      skip: "Skip to content",
      label: "Main navigation",
      views: "Screens",
      mirror: "Phone Mirror",
      features: "Details",
      interactions: "Gestures",
      faq: "FAQ",
      backHome: "koroo.top",
      githubCta: "GitHub",
      langSwitch: "中文",
      langAria: "切换为中文",
    },
    hero: {
      lead: "Know who’s running, waiting, or done.",
      rest: "A 1:1 OLED desktop cube for your coding agents, mirrored live to the iPhone on your stand.",
      primaryCta: "Download for Mac",
      secondaryCta: "View on GitHub",
      note: "Apple Silicon · macOS 15+ · Native Liquid Glass on macOS 26",
      stageCaption: "Interactive FizzBox cube preview — switch skins, statuses, 10 screens, and the 3D octopus",
      controls: {
        skinLabel: "Skin",
        statusLabel: "Status",
        screenLabel: "Screen",
        mascotLabel: "Hero",
        cycleScreenBtn: "Cycle 10 screens",
        toggleMascotBtn: "Asterisk / Octopus",
        pokeBtn: "Poke octopus",
        skins: {
          obsidianBlack: "Obsidian Black",
          ceramicWhite: "Ceramic White",
          framelessGlass: "Frameless Glass",
          nativeGlass: "Native Liquid Glass",
        },
        statuses: {
          on_it: "on it.",
          your_turn: "your turn.",
          over_to_you: "over to you.",
          all_set: "all set.",
          check_in: "check in.",
          still_there: "still there?",
        },
        screenNames: {
          glanceCard: "Glance Card",
          agentWeather: "Agent Weather",
          fireflies: "Fireflies",
          sokoban: "Sokoban",
          clock: "Clock",
          aquarium: "Aquarium",
          garden: "Garden",
          lavaLamp: "Lava Lamp",
          matrixRain: "Matrix Rain",
          sky: "Sky",
        },
        mascot: {
          asterisk: "Asterisk",
          octopus: "3D Octopus",
        },
      },
      sampleCards: {
        on_it: {
          agent: "antigravity",
          agentLabel: "Antigravity",
          orchestratedByT3: true,
          status: "on_it",
          headlineTop: "on",
          headlineBottom: "it.",
          timePhrase: "4m so far",
          projectName: "fizzbox",
          title: "Drafting bilingual landing copy & spec",
          promptSummary: "",
        },
        your_turn: {
          agent: "claude",
          agentLabel: "Claude Code",
          orchestratedByT3: false,
          status: "your_turn",
          headlineTop: "your",
          headlineBottom: "turn.",
          timePhrase: "1m so far",
          projectName: "koroo-blog",
          title: "Waiting to run pre-release test command",
          promptSummary: "Allow bash: swift test --filter HookInstallerTests",
        },
        over_to_you: {
          agent: "t3",
          agentLabel: "T3 Code",
          orchestratedByT3: true,
          status: "over_to_you",
          headlineTop: "over",
          headlineBottom: "to you.",
          timePhrase: "2m so far",
          projectName: "fizzbox",
          title: "Choose default cube size & alert style",
          promptSummary: "",
        },
        all_set: {
          agent: "codex",
          agentLabel: "Codex",
          orchestratedByT3: true,
          status: "all_set",
          headlineTop: "all",
          headlineBottom: "set.",
          timePhrase: "took 6m",
          projectName: "fizzdeck",
          title: "Added read-only SQLite polling tests",
          promptSummary: "",
        },
        check_in: {
          agent: "cursor",
          agentLabel: "Cursor",
          orchestratedByT3: false,
          status: "check_in",
          headlineTop: "check",
          headlineBottom: "in.",
          timePhrase: "took 3m",
          projectName: "repo-dashboard",
          title: "Build script exited non-zero; inspect log",
          promptSummary: "",
        },
        still_there: {
          agent: "claude",
          agentLabel: "Claude Code",
          orchestratedByT3: false,
          status: "still_there",
          headlineTop: "still",
          headlineBottom: "there?",
          timePhrase: "5m so far",
          projectName: "notes-sync",
          title: "No new hook event received for 5+ min",
          promptSummary: "",
        },
      },
    },
    showcase: {
      lead: "Stop tab-hopping just to check a spinner.",
      rest: "Ten screens, four bezels, and a tiny 3D octopus that watches your cursor.",
      hint: "Captured from the live macOS app",
      tiles: [
        {
          id: "screens",
          lead: "Ten OLED screens.",
          rest: "Work themes show Glance Card, Agent Weather, Fireflies, or Sokoban; when sessions clear, it shifts to Clock, Aquarium, Garden, Lava Lamp, Matrix Rain, or Sky.",
          alt: "FizzBox screenshots showing Glance Card, Agent Weather pixel rain, Fireflies meadow, Sokoban crates, and full-orange your turn alert.",
        },
        {
          id: "chassis",
          lead: "Four bezel finishes.",
          rest: "Pick Obsidian Black, Ceramic White, Frameless Glass, or Native Liquid Glass on macOS 26—across 164, 212, and 260pt sizes with an optional 3px OLED pixel grid.",
          alt: "FizzBox screenshots comparing Obsidian Black, Ceramic White, Frameless Glass, and macOS 26 Native Liquid Glass bezels.",
        },
        {
          id: "octopus",
          lead: "Asterisk or 3D octopus.",
          rest: "A 3D-lofted Avatar Lab octopus with 28 motion clips, 9 expressions, and 6 palettes—it tracks your cursor and blinks, nods, bounces, or spins when poked.",
          alt: "Close-up of FizzBox Glance Card with the 3D octopus mascot changing expressions and tracking cursor gaze.",
        },
      ],
    },
    mirror: {
      kicker: "iPhone Mirror",
      lead: "On your Mac. Or upright on your MagSafe stand.",
      rest: "A built-in server on port 41731 pushes live snapshots over WebSocket—open the URL in iPhone Safari once with a 6-digit pairing code.",
      note: "127.0.0.1:41731 · Bonjour _fizzbox._tcp · Add to Home Screen for Wake Lock",
      stageAlt: "Illustration: the macOS FizzBox desktop cube synced live with a pure-black OLED PWA mirror on an iPhone stand.",
      pairingLabel: "Pairing code",
      liveBadge: "WebSocket Live",
      wakeLockLabel: "Awake On",
      macLabel: "Mac Cube",
      phoneLabel: "iPhone OLED Mirror",
    },
    grid: {
      lead: "Quiet by default. Built to stay out of your way.",
      rest: "A ~4.1 MB native Swift 6 menu bar app with zero third-party dependencies.",
      items: [
        {
          icon: "cube",
          lead: "~4.1 MB native Swift 6.",
          rest: "Zero third-party SwiftPM dependencies. Runs as a lightweight MenuBarExtra utility paired with a 1:1 floating hardware-style cube.",
        },
        {
          icon: "shield",
          lead: "Strictly read-only SQLite.",
          rest: "Opens T3 Code statev2.sqlite, Codex state_5.sqlite plus rollout tail, and Antigravity conversation_summaries.db with SQLITE_OPEN_READONLY.",
        },
        {
          icon: "terminal",
          lead: "Non-destructive 1-click hooks.",
          rest: "Opt-in hooks for Claude Code and Cursor back up settings with timestamps and preserve existing entries such as Otty, CodeGraph, or Orca.",
        },
        {
          icon: "activity",
          lead: "Seven real statuses, priority-sorted.",
          rest: "Tracks on it., your turn., over to you., all set., check in., still there?, and idle. Multi-session rotation pauses every 9s when pinned or urgent.",
        },
        {
          icon: "layers",
          lead: "4 work + 6 standby screens.",
          rest: "Watch Glance Card, Agent Weather, Fireflies, or Sokoban while busy; settle into Clock, Aquarium, Garden, Lava Lamp, Matrix Rain, or Sky when idle.",
        },
        {
          icon: "glass",
          lead: "Four bezels, three sizes.",
          rest: "Obsidian Black, Ceramic White, Frameless Glass, and macOS 26 Native Liquid Glass (with HUD frost fallback on macOS 15) in 164, 212, or 260pt.",
        },
        {
          icon: "octopus",
          lead: "3D-lofted octopus companion.",
          rest: "Built with 28 motion clips, 9 eye expressions, and 6 color palettes—tracks continuous cursor gaze and reacts to pokes with blink, nod, bounce, or spin.",
        },
        {
          icon: "sparkles",
          lead: "Crisp brand marks & T3 pill.",
          rest: "Embeds official 96×96 LobeHub agent icons with an unobstructed T3 badge for orchestrated runs; your turn. flips to allow. details or full-orange alert.",
        },
        {
          icon: "mouse",
          lead: "Below-cube hover capsule.",
          rest: "Zero buttons cluttering the OLED face and click-through when idle. Hover to step sessions, cycle all 10 screens, swap asterisk/octopus, or focus the app.",
        },
        {
          icon: "wifi",
          lead: "Built-in :41731 LAN server.",
          rest: "Native Network.framework HTTP, WebSocket broadcast, and Bonjour _fizzbox._tcp discovery—no Node daemon or extra runtime required.",
        },
        {
          icon: "smartphone",
          lead: "Pure-black iPhone OLED PWA.",
          rest: "Copy the pairing link from the menu bar to mirror onto iPhone or iPad, gated by a 6-digit code and kept awake via the Screen Wake Lock API.",
        },
        {
          icon: "clock",
          lead: "Never steals keyboard focus.",
          rest: "Uses a borderless non-activating NSPanel that floats or rests at desktop level, snapping magnetically to screen edges and bottom-center monitor mounts.",
        },
      ],
    },
    interactions: {
      badges: ["Magnetic Snap", "Below-Cube Dock", "Poke the Octopus"],
      lead: "Tucked at the edge until you need to jump back in.",
      rest: "Drag the cube anywhere to snap along screen edges or bottom-center; hover to surface the floating capsule for cycling sessions and all 10 screens; click the face once to activate T3 Code, Cursor, Antigravity, or your terminal.",
      boundary: "Read-only local SQLite · LAN pairing code · ~4.1 MB zero-dependency Swift 6",
    },
    faq: {
      title: "Questions? Answers.",
      subtitle: "Privacy boundaries, hook safety, and local runtime details.",
      items: [
        {
          q: "Does FizzBox ever upload my code, prompts, or transcripts?",
          aLead: "No. FizzBox is 100% local with no cloud backend, no accounts, and zero telemetry.",
          aRest: "Collectors open T3 Code (statev2.sqlite), Codex (state_5.sqlite + rollout tail), and Antigravity (conversation_summaries.db) with SQLITE_OPEN_READONLY, and the local ingest endpoint accepts loopback requests only.",
        },
        {
          q: "Will installing Claude Code or Cursor hooks overwrite my existing hooks?",
          aLead: "No. FizzBox backs up your JSON file with a timestamp before every change.",
          aRest: "It only appends or removes entries referencing fizzbox-hook inside ~/.claude/settings.json or ~/.cursor/hooks.json, leaving Otty, CodeGraph, Orca, and any custom hooks untouched.",
        },
        {
          q: "Which agents work out of the box versus opt-in hooks?",
          aLead: "T3 Code, Codex, and Antigravity are picked up automatically when their local databases exist; Claude Code and Cursor use 1-click opt-in hooks.",
          aRest: "Any custom script or CLI can also POST JSON status payloads directly to http://127.0.0.1:41731/api/event on the same Mac.",
        },
        {
          q: "Does the floating cube steal focus while I am typing?",
          aLead: "Never. The cube lives inside a borderless non-activating NSPanel.",
          aRest: "Clicking the below-cube controls or dragging the panel leaves your active editor focused until you explicitly click the cube face or Focus App button. You can also switch window level to Desktop.",
        },
        {
          q: "How does Native Liquid Glass differ between macOS 26 and macOS 15?",
          aLead: "On macOS 26+, Native Liquid Glass uses Apple’s hardware NSGlassEffectView.",
          aRest: "On macOS 15 Sequoia, the same bezel option falls back cleanly to a HUD frosted NSVisualEffectView, alongside Obsidian Black, Ceramic White, and Frameless Glass.",
        },
        {
          q: "Is the iPhone OLED mirror exposed outside my local network?",
          aLead: "No. It runs on your Mac’s local port 41731 and requires a 6-digit pairing code for LAN devices.",
          aRest: "Open the link in iPhone Safari on the same Wi-Fi, enter or pass the pairing code, and add it to your Home Screen to engage Screen Wake Lock. You can rotate the code anytime from the menu bar.",
        },
        {
          q: "Why does macOS ask about an unidentified developer on first launch, and is it free?",
          aLead: "FizzBox is free and open source; public builds use ad-hoc signing so Gatekeeper checks once.",
          aRest: "If you trust the release, choose Open Anyway in System Settings → Privacy & Security, or build straight from source via ./scripts/build-app.sh --install.",
        },
      ],
    },
    footer: {
      madeForMac: "Made for Mac",
      copyright: "© 2026 FizzBox · Source on GitHub",
      colProduct: "Explore",
      colLinks: "Project",
      linksProduct: [
        { label: "Ten OLED Screens", href: "#views" },
        { label: "iPhone Mirror", href: "#mirror" },
        { label: "Engineering Details", href: "#features" },
        { label: "FAQ", href: "#faq" },
      ],
      linksExternal: [
        { label: "GitHub Repository", href: "https://github.com/CClishan/fizzbox" },
        { label: "Releases", href: "https://github.com/CClishan/fizzbox/releases" },
        { label: "Issues", href: "https://github.com/CClishan/fizzbox/issues" },
        { label: "Back to koroo.top", href: "/" },
      ],
    },
  },
};

const RELEASES_URL = "https://github.com/CClishan/fizzbox/releases/latest";
const STORAGE_KEY = "fizzbox-lang";

const SKIN_ORDER = ["obsidianBlack", "ceramicWhite", "framelessGlass", "nativeGlass"];
const STATUS_ORDER = ["on_it", "your_turn", "over_to_you", "all_set", "check_in", "still_there"];
const SCREEN_ORDER = [
  "glanceCard",
  "agentWeather",
  "fireflies",
  "sokoban",
  "clock",
  "aquarium",
  "garden",
  "lavaLamp",
  "matrixRain",
  "sky",
];
const SCREEN_IMAGES = {
  agentWeather: "/fizzbox/screens/agent-weather.webp",
  fireflies: "/fizzbox/screens/fireflies.webp",
  sokoban: "/fizzbox/screens/sokoban.webp",
  aquarium: "/fizzbox/screens/idle-aquarium.webp",
  garden: "/fizzbox/screens/idle-garden.webp",
  lavaLamp: "/fizzbox/screens/idle-lava.webp",
  matrixRain: "/fizzbox/screens/idle-matrix.webp",
  sky: "/fizzbox/screens/idle-sky.webp",
};
const STATUS_ACCENT = {
  on_it: "#9d9bff",
  your_turn: "#f06a28",
  over_to_you: "#ffc24b",
  all_set: "#7ce3a8",
  check_in: "#ff7a6b",
  still_there: "#b9c0c9",
};
const OCTOPUS_PALETTE = {
  on_it: { base: "#8f8aff", deep: "#5b53e6", light: "#d9d6ff" },
  your_turn: { base: "#2b1810", deep: "#160c06", light: "#8a5836" },
  over_to_you: { base: "#f3b350", deep: "#b5771c", light: "#ffe0a3" },
  all_set: { base: "#7fe0aa", deep: "#2e9b62", light: "#c9f7dd" },
  check_in: { base: "#ff8172", deep: "#c2382a", light: "#ffc7bf" },
  still_there: { base: "#9ba3ae", deep: "#5b6470", light: "#d4dae1" },
};

const state = {
  lang: "zh",
  skin: "obsidianBlack",
  status: "on_it",
  screen: "glanceCard",
  mascot: "octopus",
  faqOpen: 0,
  pokeCount: 0,
};

const UI = {
  zh: { prev: "上一个会话", next: "下一个会话", dock: "方屏悬停控制条", stage: "FizzBox 方屏" },
  en: { prev: "Previous session", next: "Next session", dock: "Cube hover dock", stage: "FizzBox cube" },
};

const ICONS = {
  cube:
    '<path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z"/><path d="m3.3 7 8.7 5 8.7-5"/><path d="M12 22V12"/>',
  shield:
    '<path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/>',
  terminal: '<path d="m4 17 6-6-6-6"/><path d="M12 19h8"/>',
  activity: '<path d="M22 12h-4l-3 9L9 3l-3 9H2"/>',
  layers:
    '<path d="m12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83Z"/><path d="m22 17.65-9.17 4.16a2 2 0 0 1-1.66 0L2 17.65"/><path d="m22 12.65-9.17 4.16a2 2 0 0 1-1.66 0L2 12.65"/>',
  glass:
    '<path d="M12 3c3.6 4.3 6 7.4 6 10.1A6 6 0 0 1 6 13.1C6 10.4 8.4 7.3 12 3Z"/><path d="M9 14.2a3 3 0 0 0 3 2.8"/>',
  octopus:
    '<path d="M6.5 11.5a5.5 5.5 0 0 1 11 0v1.2c0 1.1-.5 2-1.4 2.6"/><path d="M8 14.5c0 2.4-1.2 4.2-3 5.5"/><path d="M11 15.5c0 2.2-.6 4-1.8 5.5"/><path d="M14 15.5c0 2.2.6 4 1.8 5.5"/><path d="M17 14.5c0 2.4 1.2 4.2 3 5.5"/><circle cx="10" cy="11" r=".7" fill="currentColor" stroke="none"/><circle cx="14" cy="11" r=".7" fill="currentColor" stroke="none"/>',
  sparkles:
    '<path d="m12 3-1.9 5.8a2 2 0 0 1-1.287 1.288L3 12l5.8 1.9a2 2 0 0 1 1.288 1.287L12 21l1.9-5.8a2 2 0 0 1 1.287-1.288L21 12l-5.8-1.9a2 2 0 0 1-1.288-1.287Z"/>',
  mouse:
    '<path d="M12 2a7 7 0 0 0-7 7v6a7 7 0 0 0 14 0V9a7 7 0 0 0-7-7Z"/><path d="M12 6v4"/>',
  wifi:
    '<path d="M12 20h.01"/><path d="M2 8.82a15 15 0 0 1 20 0"/><path d="M5 12.859a10 10 0 0 1 14 0"/><path d="M8.5 16.429a5 5 0 0 1 7 0"/>',
  smartphone: '<rect width="14" height="20" x="5" y="2" rx="2"/><path d="M12 18h.01"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
  chevronLeft: '<path d="m15 18-6-6 6-6"/>',
  chevronRight: '<path d="m9 18 6-6-6-6"/>',
  grid:
    '<rect width="7" height="7" x="3" y="3" rx="1.5"/><rect width="7" height="7" x="14" y="3" rx="1.5"/><rect width="7" height="7" x="3" y="14" rx="1.5"/><rect width="7" height="7" x="14" y="14" rx="1.5"/>',
  asterisk:
    '<path d="M12 3v18"/><path d="M3 12h18"/><path d="m5.6 5.6 12.8 12.8"/><path d="M18.4 5.6 5.6 18.4"/>',
  arrowUpRight: '<path d="M7 17 17 7"/><path d="M7 7h10v10"/>',
  plus: '<path d="M5 12h14"/><path d="M12 5v14"/>',
  x: '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
  download: '<path d="M12 3v12"/><path d="m7 10 5 5 5-5"/><path d="M5 21h14"/>',
  apple:
    '<path fill="currentColor" stroke="none" d="M16.36 12.7c0-2.16 1.76-3.2 1.84-3.25-1-1.46-2.56-1.66-3.11-1.68-1.31-.14-2.58.78-3.25.78-.68 0-1.71-.77-2.82-.75-1.43.02-2.77.85-3.51 2.13-1.52 2.63-.39 6.5 1.07 8.63.73 1.04 1.58 2.2 2.7 2.16 1.09-.04 1.5-.7 2.82-.7 1.31 0 1.69.7 2.82.68 1.17-.02 1.91-1.05 2.61-2.1.85-1.22 1.19-2.42 1.21-2.48-.03-.01-2.38-.91-2.38-3.42ZM14.23 6.38c.59-.73.99-1.72.88-2.73-.85.04-1.91.57-2.52 1.29-.54.63-1.03 1.65-.9 2.62.95.07 1.94-.46 2.54-1.18Z"/>',
  github:
    '<path fill="currentColor" stroke="none" d="M12 .5C5.65.5.5 5.65.5 12c0 5.08 3.29 9.39 7.86 10.91.58.11.79-.25.79-.56v-2.17c-3.2.7-3.87-1.36-3.87-1.36-.52-1.33-1.28-1.68-1.28-1.68-1.04-.71.08-.7.08-.7 1.15.08 1.76 1.18 1.76 1.18 1.03 1.75 2.69 1.25 3.35.95.1-.74.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.68 0-1.25.45-2.28 1.18-3.08-.12-.29-.51-1.46.11-3.05 0 0 .96-.31 3.15 1.18a10.9 10.9 0 0 1 5.74 0c2.19-1.49 3.15-1.18 3.15-1.18.62 1.59.23 2.76.11 3.05.73.8 1.18 1.83 1.18 3.08 0 4.41-2.69 5.39-5.25 5.67.41.36.78 1.06.78 2.14v3.17c0 .31.21.68.8.56A11.51 11.51 0 0 0 23.5 12C23.5 5.65 18.35.5 12 .5Z"/>',
};

function esc(value) {
  return String(value == null ? "" : value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function icon(name, size = 18, className = "") {
  const body = ICONS[name] || ICONS.cube;
  const cls = className ? ` class="${className}"` : "";
  return `<svg${cls} width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;
}

function asteriskMarkup(className = "mascot-asterisk", size = null) {
  const dims = size ? ` width="${size}" height="${size}"` : "";
  return `<svg class="${className}"${dims} viewBox="0 0 100 100" aria-hidden="true"><g stroke="currentColor" stroke-width="9" stroke-linecap="round"><line x1="50" y1="8" x2="50" y2="92"/><line x1="8" y1="50" x2="92" y2="50"/><line x1="20.3" y1="20.3" x2="79.7" y2="79.7"/><line x1="79.7" y1="20.3" x2="20.3" y2="79.7"/></g></svg>`;
}

function octopusMarkup(status, uid, label) {
  const p = OCTOPUS_PALETTE[status] || OCTOPUS_PALETTE.on_it;
  const bodyId = `ob-${uid}-${status}`;
  const tentId = `ot-${uid}-${status}`;
  return `<svg class="octo" viewBox="0 0 200 200" role="img" aria-label="${esc(label)}" data-octo>
    <defs>
      <radialGradient id="${bodyId}" cx="36%" cy="26%" r="80%">
        <stop offset="0" stop-color="${p.light}"/>
        <stop offset="0.45" stop-color="${p.base}"/>
        <stop offset="1" stop-color="${p.deep}"/>
      </radialGradient>
      <linearGradient id="${tentId}" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="${p.base}"/>
        <stop offset="1" stop-color="${p.deep}"/>
      </linearGradient>
    </defs>
    <ellipse cx="100" cy="181" rx="47" ry="7" fill="rgba(0,0,0,.3)"/>
    <g fill="none" stroke="url(#${tentId})" stroke-linecap="round">
      <path d="M66 122 C50 130 40 141 34 154" stroke-width="11" opacity=".9"/>
      <path d="M134 122 C150 130 160 141 166 154" stroke-width="11" opacity=".9"/>
      <path d="M72 136 C56 147 42 153 36 171" stroke-width="13"/>
      <path d="M82 144 C70 160 58 167 54 183" stroke-width="13"/>
      <path d="M92 148 C88 166 78 175 74 187" stroke-width="11.5"/>
      <path d="M108 148 C112 166 122 175 126 187" stroke-width="11.5"/>
      <path d="M118 144 C130 160 142 167 146 183" stroke-width="13"/>
      <path d="M128 136 C144 147 158 153 164 171" stroke-width="13"/>
    </g>
    <g fill="${p.light}" opacity=".4">
      <circle cx="57" cy="158" r="2.1"/><circle cx="50" cy="167" r="1.9"/>
      <circle cx="68" cy="166" r="2"/><circle cx="62" cy="174" r="1.8"/>
      <circle cx="143" cy="158" r="2.1"/><circle cx="150" cy="167" r="1.9"/>
      <circle cx="132" cy="166" r="2"/><circle cx="138" cy="174" r="1.8"/>
    </g>
    <path d="M100 46 C64 46 52 76 52 106 C52 132 70 150 100 150 C130 150 148 132 148 106 C148 76 136 46 100 46 Z" fill="url(#${bodyId})"/>
    <path d="M128 60 C142 72 148 88 147 107 C146 128 134 143 118 148 C138 137 144 118 141 98 C139 81 135 69 128 60 Z" fill="${p.deep}" opacity=".22"/>
    <ellipse cx="77" cy="79" rx="15" ry="21" transform="rotate(-18 77 79)" fill="#ffffff" opacity=".22"/>
    <path d="M74 62 C85 55 115 55 126 62" fill="none" stroke="${p.light}" stroke-opacity=".42" stroke-width="3" stroke-linecap="round"/>
    <ellipse cx="67" cy="124" rx="6" ry="3" fill="${p.deep}" opacity=".16"/>
    <ellipse cx="133" cy="124" rx="6" ry="3" fill="${p.deep}" opacity=".16"/>
    <g class="octo-eyes">
      <ellipse cx="80" cy="104" rx="13" ry="14.5" fill="#fffdf7"/>
      <ellipse cx="120" cy="104" rx="13" ry="14.5" fill="#fffdf7"/>
      <circle class="octo-pupil" cx="80" cy="105" r="6" fill="#161210"/>
      <circle class="octo-pupil" cx="120" cy="105" r="6" fill="#161210"/>
      <circle cx="82.6" cy="102" r="1.7" fill="#ffffff" opacity=".9"/>
      <circle cx="122.6" cy="102" r="1.7" fill="#ffffff" opacity=".9"/>
    </g>
    <path d="M94 130 Q100 136.5 106 130" fill="none" stroke="${p.deep}" stroke-width="3.4" stroke-linecap="round"/>
  </svg>`;
}

function mascotGlyph(kind) {
  if (kind === "asterisk") {
    return `<svg viewBox="0 0 100 100" aria-hidden="true"><g stroke="currentColor" stroke-width="11" stroke-linecap="round"><line x1="50" y1="10" x2="50" y2="90"/><line x1="10" y1="50" x2="90" y2="50"/><line x1="21.7" y1="21.7" x2="78.3" y2="78.3"/><line x1="78.3" y1="21.7" x2="21.7" y2="78.3"/></g></svg>`;
  }
  return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONS.octopus}</svg>`;
}

function glanceMarkup(t, uid) {
  const card = t.hero.sampleCards[state.status] || t.hero.sampleCards.on_it;
  const mascotLabel = t.hero.controls.mascot[state.mascot];
  const art =
    state.mascot === "octopus"
      ? octopusMarkup(state.status, uid, mascotLabel)
      : asteriskMarkup("mascot-asterisk");
  return `<div class="glance" data-status="${esc(state.status)}">
    <div class="glance-top">
      <span class="glance-mascot" aria-hidden="true">${mascotGlyph(state.mascot)}</span>
      <span class="glance-agent">${esc(card.agentLabel)}</span>
      ${card.orchestratedByT3 ? '<span class="t3-pill">T3</span>' : ""}
      <span class="glance-time">${esc(card.timePhrase)}</span>
    </div>
    <div class="glance-main">
      <h3 class="glance-headline"><span>${esc(card.headlineTop)}</span><span>${esc(card.headlineBottom)}</span></h3>
      <button class="glance-art" type="button" data-action="poke" aria-label="${esc(t.hero.controls.pokeBtn)}">${art}</button>
    </div>
    <div class="glance-foot">
      <span class="glance-project">${esc(card.projectName)}</span>
      <span class="glance-title">${esc(card.title)}</span>
      ${card.promptSummary ? `<span class="glance-prompt">${esc(card.promptSummary)}</span>` : ""}
    </div>
  </div>`;
}

function clockMarkup(t) {
  const card = t.hero.sampleCards[state.status] || t.hero.sampleCards.on_it;
  return `<div class="clock-screen" style="--st-accent:${STATUS_ACCENT[state.status] || STATUS_ACCENT.on_it}">
    <div class="clock-top"><span class="clock-dot"></span><span>${esc(card.agentLabel)}</span></div>
    <div class="clock-main">
      <span class="clock-time" data-clock-time>--:--:--</span>
      <span class="clock-date" data-clock-date></span>
    </div>
    <div class="clock-foot">${esc(t.hero.controls.statuses[state.status])}</div>
  </div>`;
}

function screenMarkup(t, uid) {
  if (state.screen === "glanceCard") return glanceMarkup(t, uid);
  if (state.screen === "clock") return clockMarkup(t);
  const src = SCREEN_IMAGES[state.screen];
  if (!src) throw new Error(`Unknown FizzBox screen: ${state.screen}`);
  return `<div class="screen-media"><img src="${src}" alt="" loading="lazy" decoding="async"></div>`;
}

function stripThumb(key) {
  if (key === "clock") {
    return `<span class="mini-clock"><time data-clock-mini>--:--</time></span>`;
  }
  const src = key === "glanceCard" ? "/fizzbox/screens/on-it-obsidian.webp" : SCREEN_IMAGES[key];
  return `<img src="${src}" alt="" loading="lazy" decoding="async">`;
}

function cubeMarkup(uid) {
  return `<div class="cube" data-cube data-skin="${state.skin}">
    <div class="cube-screen" data-screen-host data-uid="${uid}">${screenMarkup(COPY[state.lang], uid)}</div>
  </div>`;
}

function seg(action, values, labels, active) {
  return values
    .map(
      (value) =>
        `<button class="seg-btn" type="button" data-action="${action}" data-value="${value}" aria-pressed="${value === active}">${esc(labels[value])}</button>`
    )
    .join("");
}

function renderControls(t) {
  const c = t.hero.controls;
  return `<div class="stage-controls" role="group" aria-label="${esc(t.hero.stageCaption)}">
    <div class="control-group"><span class="control-label">${esc(c.skinLabel)}</span><div class="seg">${seg("skin", SKIN_ORDER, c.skins, state.skin)}</div></div>
    <div class="control-group"><span class="control-label">${esc(c.mascotLabel)}</span><div class="seg">${seg("mascot", ["asterisk", "octopus"], c.mascot, state.mascot)}</div></div>
    <div class="control-group"><span class="control-label">${esc(c.statusLabel)}</span><div class="seg">${seg("status", STATUS_ORDER, c.statuses, state.status)}</div></div>
    <div class="control-group"><span class="control-label">${esc(c.screenLabel)}</span><div class="seg">${seg("screen", SCREEN_ORDER, c.screenNames, state.screen)}</div></div>
    <div class="control-actions">
      <button class="stage-action stage-action--poke" type="button" data-action="poke">${esc(c.pokeBtn)}</button>
      <button class="stage-action" type="button" data-action="cycleScreen">${esc(c.cycleScreenBtn)}</button>
    </div>
  </div>`;
}

function renderDock(t) {
  const u = UI[state.lang];
  return `<div class="cube-dock" role="toolbar" aria-label="${esc(u.dock)}">
    <button class="dock-btn" type="button" data-action="prevStatus" aria-label="${esc(u.prev)}" title="${esc(u.prev)}">${icon("chevronLeft", 17)}</button>
    <button class="dock-btn" type="button" data-action="nextStatus" aria-label="${esc(u.next)}" title="${esc(u.next)}">${icon("chevronRight", 17)}</button>
    <button class="dock-btn" type="button" data-action="cycleScreen" aria-label="${esc(t.hero.controls.cycleScreenBtn)}" title="${esc(t.hero.controls.cycleScreenBtn)}">${icon("grid", 17)}</button>
    <button class="dock-btn" type="button" data-action="toggleMascot" aria-pressed="${state.mascot === "octopus"}" aria-label="${esc(t.hero.controls.toggleMascotBtn)}" title="${esc(t.hero.controls.toggleMascotBtn)}">${icon("asterisk", 17)}</button>
    <button class="dock-btn" type="button" data-action="focusApp" aria-label="Focus App" title="Focus App">${icon("arrowUpRight", 17)}</button>
  </div>`;
}

function renderNav(t) {
  return `<div class="pill-nav-wrap" data-nav>
    <header class="pill-nav">
      <a class="brand-link" href="#top" aria-label="FizzBox">
        <img src="/fizzbox/wordmark.svg" alt="FizzBox" width="125" height="24" />
      </a>
      <nav class="pill-links" aria-label="${esc(t.nav.label)}">
        <a href="#views">${esc(t.nav.views)}</a>
        <a href="#mirror">${esc(t.nav.mirror)}</a>
        <a href="#features">${esc(t.nav.features)}</a>
        <a href="#interactions">${esc(t.nav.interactions)}</a>
        <a href="#faq">${esc(t.nav.faq)}</a>
      </nav>
      <div class="pill-actions">
        <a class="docs-link" href="/">${esc(t.nav.backHome)}</a>
        <button class="lang-pill" type="button" data-action="lang" aria-label="${esc(t.nav.langAria)}">${esc(t.nav.langSwitch)}</button>
        <a class="pill-cta" href="${COPY.repoUrl}" target="_blank" rel="noreferrer" aria-label="${esc(t.nav.githubCta)}">
          ${icon("github", 14)}
          <span>${esc(t.nav.githubCta)}</span>
        </a>
      </div>
    </header>
  </div>`;
}

function renderHero(t) {
  const c = t.hero.controls;
  return `<section class="hero container" id="top">
    <div class="hero-brand-bar">
      <a class="brand-link" href="#top" aria-label="FizzBox">
        <img src="/fizzbox/wordmark.svg" alt="FizzBox" width="125" height="24" />
      </a>
      <div class="hero-links">
        <a class="docs-link" href="/">${esc(t.nav.backHome)}</a>
        <button class="lang-quiet" type="button" data-action="lang" aria-label="${esc(t.nav.langAria)}">${esc(t.nav.langSwitch)}</button>
      </div>
    </div>
    <div class="hero-editorial">
      <h1 class="two-tone-h1"><span class="ink-strong">${esc(t.hero.lead)}</span> <span class="ink-faint">${esc(t.hero.rest)}</span></h1>
      <div class="hero-ctas">
        <a class="btn-solid" href="${RELEASES_URL}" target="_blank" rel="noreferrer">${icon("apple", 15)}<span>${esc(t.hero.primaryCta)}</span></a>
        <a class="btn-soft" href="${COPY.repoUrl}" target="_blank" rel="noreferrer">${icon("github", 15)}<span>${esc(t.hero.secondaryCta)}</span></a>
      </div>
      <p class="hero-spec">${esc(t.hero.note)}</p>
    </div>
    <div class="hero-gallery-well" id="playground" data-zoom>
      <div class="hero-zoom-inner">
        <div class="hero-stage">
          <div class="stage-menubar" aria-hidden="true">
            <span class="stage-traffic"><i></i><i></i><i></i></span>
            <span class="stage-menubar-title">FizzBox</span>
            <span class="stage-menubar-status"><i style="background:${STATUS_ACCENT[state.status]}"></i><span data-menubar-label>${esc(c.statuses[state.status])}</span></span>
          </div>
          <div class="stage-canvas" role="group" aria-label="${esc(t.hero.stageCaption)}" data-canvas>
            <div class="cube-anchor">
              ${cubeMarkup("hero")}
              ${renderDock(t)}
            </div>
          </div>
          ${renderControls(t)}
        </div>
      </div>
    </div>
  </section>`;
}

function renderViews(t) {
  const tileMedia = (id, index) => {
    const alt = esc(t.showcase.tiles[index].alt);
    if (id === "screens") {
      return `<div class="showcase-media" role="img" aria-label="${alt}">
        <div class="media-grid">
          <img src="/fizzbox/screens/your-turn-orange.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/agent-weather.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/fireflies.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/sokoban.webp" alt="" loading="lazy" decoding="async">
        </div>
      </div>`;
    }
    if (id === "chassis") {
      return `<div class="showcase-media" role="img" aria-label="${alt}">
        <div class="media-grid">
          <img src="/fizzbox/screens/on-it-obsidian.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/on-it-ceramic.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/glass-weather.webp" alt="" loading="lazy" decoding="async">
          <img src="/fizzbox/screens/native-glass.webp" alt="" loading="lazy" decoding="async">
        </div>
      </div>`;
    }
    return `<div class="showcase-media" role="img" aria-label="${alt}">
      <div class="media-stack">
        <img class="media-primary" src="/fizzbox/screens/octopus-on-it.webp" alt="" loading="lazy" decoding="async">
        <img class="media-detail" src="/fizzbox/screens/octopus-happy.webp" alt="" loading="lazy" decoding="async">
      </div>
    </div>`;
  };

  const strip = SCREEN_ORDER.map(
    (key) => `<button class="screen-cell" type="button" data-action="stripScreen" data-value="${key}" aria-label="${esc(t.hero.controls.screenNames[key])}">
      <span class="screen-thumb">${stripThumb(key)}</span>
      <span class="screen-caption">${esc(t.hero.controls.screenNames[key])}</span>
    </button>`
  ).join("");

  return `<section class="section container" id="views">
    <h2 class="two-tone-h2"><span class="ink-strong">${esc(t.showcase.lead)}</span> <span class="ink-faint">${esc(t.showcase.rest)}</span></h2>
    <div class="showcase-grid" role="group" aria-label="${esc(t.showcase.hint)}">
      ${t.showcase.tiles
        .map(
          (tile, index) => `<article class="showcase-col">
            ${tileMedia(tile.id, index)}
            <p class="tile-copy"><strong class="ink-strong">${esc(tile.lead)}</strong> <span class="ink-muted">${esc(tile.rest)}</span></p>
          </article>`
        )
        .join("")}
    </div>
    <div class="screen-strip" role="group" aria-label="${esc(t.nav.views)}">${strip}</div>
  </section>`;
}

function renderMirror(t) {
  const m = t.mirror;
  return `<section class="section container companion-section" id="mirror">
    <div class="companion-head">
      <div>
        <p class="companion-kicker">${esc(m.kicker)}</p>
        <h2 class="two-tone-h2"><span class="ink-strong">${esc(m.lead)}</span> <span class="ink-faint">${esc(m.rest)}</span></h2>
      </div>
      <p class="companion-note">${esc(m.note)}</p>
    </div>
    <div class="companion-stage" role="group" aria-label="${esc(m.stageAlt)}">
      <div class="mirror-pane">
        <div class="mirror-mac">${cubeMarkup("mirror")}</div>
        <span class="pane-label">${esc(m.macLabel)}</span>
      </div>
      <div class="mirror-pane">
        <div class="mirror-phone-wrap">
          <div class="phone">
            <span class="phone-island" aria-hidden="true"></span>
            <div class="phone-screen">
              <div class="phone-status">
                <img src="/fizzbox/app-icon.webp" alt="" width="13" height="13">
                <span>FizzBox</span>
                <time data-clock-mini>--:--</time>
              </div>
              <div class="phone-view" data-screen-host data-uid="phone">${screenMarkup(t, "phone")}</div>
              <div class="phone-meta">
                <span class="mirror-pill"><i></i>${esc(m.liveBadge)}</span>
                <span class="mirror-pill">${esc(m.wakeLockLabel)}</span>
              </div>
              <div class="phone-pair">
                <span class="phone-pair-label">${esc(m.pairingLabel)}</span>
                <span class="phone-pair-code">482 910</span>
              </div>
            </div>
          </div>
        </div>
        <span class="pane-label">${esc(m.phoneLabel)}</span>
      </div>
    </div>
  </section>`;
}

function renderFeatures(t) {
  return `<section class="section container" id="features">
    <h2 class="two-tone-h2"><span class="ink-strong">${esc(t.grid.lead)}</span> <span class="ink-faint">${esc(t.grid.rest)}</span></h2>
    <div class="bento-features">
      ${t.grid.items
        .map(
          (item) => `<div class="feature-cell">
            <div class="feature-icon-row" aria-hidden="true">${icon(item.icon, 18, "feature-icon")}</div>
            <p class="feature-copy"><strong class="bento-lead">${esc(item.lead)}</strong> <span class="bento-rest">${esc(item.rest)}</span></p>
          </div>`
        )
        .join("")}
    </div>
  </section>`;
}

function renderInteractions(t) {
  const x = t.interactions;
  return `<section class="section container" id="interactions">
    <div class="interactions-layout">
      <div class="shortcut-block">
        <ul class="badge-row">${x.badges.map((badge) => `<li class="badge">${esc(badge)}</li>`).join("")}</ul>
        <h2 class="two-tone-h3"><span class="ink-strong">${esc(x.lead)}</span> <span class="ink-faint">${esc(x.rest)}</span></h2>
        <p class="boundary-caption">${esc(x.boundary)}</p>
      </div>
      <div class="interaction-strip">
        <figure class="interaction-shot"><img src="/fizzbox/screens/hover-dock.webp" alt="" loading="lazy" decoding="async"></figure>
        <figure class="interaction-shot"><img src="/fizzbox/screens/native-glass.webp" alt="" loading="lazy" decoding="async"></figure>
      </div>
    </div>
  </section>`;
}

function renderFaq(t) {
  return `<section class="section container faq-section" id="faq">
    <div class="faq-column">
      <h2 class="faq-heading">${esc(t.faq.title)}</h2>
      <p class="faq-subheading">${esc(t.faq.subtitle)}</p>
      <div class="faq-list">
        ${t.faq.items
          .map((item, index) => {
            const open = state.faqOpen === index;
            return `<div class="faq-item" data-open="${open}">
              <button class="faq-trigger" type="button" data-action="faq" data-index="${index}" aria-expanded="${open}" aria-controls="faq-panel-${index}">
                <span class="faq-plus" aria-hidden="true"><span class="icon-plus">${icon("plus", 16)}</span><span class="icon-x">${icon("x", 16)}</span></span>
                <span class="faq-question">${esc(item.q)}</span>
              </button>
              <div class="faq-answer-wrap" id="faq-panel-${index}" role="region" aria-hidden="${!open}">
                <div class="faq-answer-inner">
                  <div class="faq-answer"><strong>${esc(item.aLead)}</strong> <span>${esc(item.aRest)}</span></div>
                </div>
              </div>
            </div>`;
          })
          .join("")}
      </div>
    </div>
  </section>`;
}

function renderFooter(t) {
  const external = (href) => /^https?:/.test(href);
  return `<footer class="site-footer container">
    <div class="footer-grid">
      <div class="footer-brand-col">
        <a class="brand-link" href="#top" aria-label="FizzBox"><img src="/fizzbox/wordmark.svg" alt="FizzBox" width="125" height="24" /></a>
        <p class="footer-made">${icon("apple", 12)}<span>${esc(t.footer.madeForMac)}</span></p>
        <p class="footer-copy">${esc(t.footer.copyright)}</p>
      </div>
      <div class="footer-links-col">
        <h3>${esc(t.footer.colProduct)}</h3>
        <ul>${t.footer.linksProduct.map((link) => `<li><a href="${esc(link.href)}">${esc(link.label)}</a></li>`).join("")}</ul>
      </div>
      <div class="footer-links-col">
        <h3>${esc(t.footer.colLinks)}</h3>
        <ul>${t.footer.linksExternal
          .map(
            (link) =>
              `<li><a href="${esc(link.href)}"${external(link.href) ? ' target="_blank" rel="noreferrer"' : ""}>${esc(link.label)}</a></li>`
          )
          .join("")}</ul>
      </div>
    </div>
  </footer>`;
}

function renderPage() {
  const t = COPY[state.lang];
  return `<div class="landing-page">
    <a class="skip-link" href="#main">${esc(t.nav.skip)}</a>
    ${renderNav(t)}
    <main id="main" tabindex="-1">
      ${renderHero(t)}
      ${renderViews(t)}
      ${renderMirror(t)}
      ${renderFeatures(t)}
      ${renderInteractions(t)}
      ${renderFaq(t)}
    </main>
    ${renderFooter(t)}
  </div>`;
}

function applyMeta(t) {
  document.documentElement.lang = state.lang === "en" ? "en" : "zh-CN";
  document.title = t.meta.title;
  const setContent = (selector, value) => {
    document.querySelectorAll(selector).forEach((node) => node.setAttribute("content", value));
  };
  setContent('meta[name="description"]', t.meta.description);
  setContent('meta[property="og:description"]', t.meta.description);
  setContent('meta[name="twitter:description"]', t.meta.description);
  setContent('meta[property="og:title"]', t.meta.title);
  setContent('meta[name="twitter:title"]', t.meta.title);
  setContent('meta[property="og:locale"]', state.lang === "en" ? "en_US" : "zh_CN");
}

function updateClocks() {
  const now = new Date();
  const hh = String(now.getHours()).padStart(2, "0");
  const mm = String(now.getMinutes()).padStart(2, "0");
  const ss = String(now.getSeconds()).padStart(2, "0");
  document.querySelectorAll("[data-clock-time]").forEach((node) => {
    node.textContent = `${hh}:${mm}:${ss}`;
  });
  document.querySelectorAll("[data-clock-mini]").forEach((node) => {
    node.textContent = `${hh}:${mm}`;
  });
  const dateLabel = new Intl.DateTimeFormat(state.lang === "en" ? "en-US" : "zh-CN", {
    month: "short",
    day: "numeric",
    weekday: "short",
  }).format(now);
  document.querySelectorAll("[data-clock-date]").forEach((node) => {
    node.textContent = dateLabel;
  });
}

function syncControls() {
  const t = COPY[state.lang];
  document.querySelectorAll("[data-cube]").forEach((cube) => {
    cube.dataset.skin = state.skin;
  });
  document.querySelectorAll("[data-screen-host]").forEach((host) => {
    host.innerHTML = screenMarkup(t, host.dataset.uid || "hero");
  });
  document.querySelectorAll('[data-action="skin"]').forEach((btn) => {
    btn.setAttribute("aria-pressed", String(btn.dataset.value === state.skin));
  });
  document.querySelectorAll('[data-action="status"]').forEach((btn) => {
    btn.setAttribute("aria-pressed", String(btn.dataset.value === state.status));
  });
  document.querySelectorAll('[data-action="screen"]').forEach((btn) => {
    btn.setAttribute("aria-pressed", String(btn.dataset.value === state.screen));
  });
  document.querySelectorAll('[data-action="mascot"]').forEach((btn) => {
    btn.setAttribute("aria-pressed", String(btn.dataset.value === state.mascot));
  });
  document.querySelectorAll('[data-action="toggleMascot"]').forEach((btn) => {
    btn.setAttribute("aria-pressed", String(state.mascot === "octopus"));
  });
  document.querySelectorAll("[data-menubar-label]").forEach((node) => {
    node.textContent = t.hero.controls.statuses[state.status];
  });
  document.querySelectorAll(".stage-menubar-status i").forEach((node) => {
    node.style.background = STATUS_ACCENT[state.status];
  });
  updateClocks();
}

function animateOctopus() {
  const variants = ["anim-bounce", "anim-nod", "anim-spin", "anim-blink"];
  state.pokeCount = (state.pokeCount + 1) % variants.length;
  const variant = variants[state.pokeCount];
  document.querySelectorAll(".octo").forEach((node) => {
    node.classList.remove("is-poking", ...variants);
    void node.getBoundingClientRect();
    node.classList.add("is-poking", variant);
    window.setTimeout(() => node.classList.remove("is-poking", ...variants), 980);
  });
}

function poke() {
  const switched = state.mascot !== "octopus" || state.screen !== "glanceCard";
  if (switched) {
    state.mascot = "octopus";
    state.screen = "glanceCard";
    syncControls();
  }
  animateOctopus();
}

function setStatus(value) {
  if (!STATUS_ORDER.includes(value)) return;
  state.status = value;
  if (state.screen !== "glanceCard") state.screen = "glanceCard";
  syncControls();
}

function stepStatus(delta) {
  const index = STATUS_ORDER.indexOf(state.status);
  setStatus(STATUS_ORDER[(index + delta + STATUS_ORDER.length) % STATUS_ORDER.length]);
}

function setScreen(value) {
  if (!SCREEN_ORDER.includes(value)) return;
  state.screen = value;
  syncControls();
}

function cycleScreen() {
  const index = SCREEN_ORDER.indexOf(state.screen);
  setScreen(SCREEN_ORDER[(index + 1) % SCREEN_ORDER.length]);
}

function scrollToPlayground() {
  const playground = document.getElementById("playground");
  if (!playground) return;
  playground.scrollIntoView({
    behavior: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth",
    block: "center",
  });
}

function focusApp() {
  const cube = document.querySelector(".cube-anchor .cube");
  scrollToPlayground();
  if (!cube) return;
  cube.classList.remove("is-focused");
  void cube.offsetWidth;
  cube.classList.add("is-focused");
  window.setTimeout(() => cube.classList.remove("is-focused"), 950);
}

function toggleLang() {
  state.lang = state.lang === "zh" ? "en" : "zh";
  try {
    window.localStorage.setItem(STORAGE_KEY, state.lang);
  } catch {
    /* storage may be unavailable */
  }
  try {
    const url = new URL(window.location.href);
    url.searchParams.set("lang", state.lang);
    window.history.replaceState(window.history.state, "", url);
  } catch {
    /* history may be unavailable */
  }
  render();
  const target = document.querySelector('.hero-links [data-action="lang"]');
  if (target) target.focus({ preventScroll: true });
}

function toggleFaq(button) {
  const index = Number(button.dataset.index);
  const open = state.faqOpen === index;
  state.faqOpen = open ? -1 : index;
  document.querySelectorAll(".faq-item").forEach((item, itemIndex) => {
    const isOpen = itemIndex === state.faqOpen;
    item.dataset.open = String(isOpen);
    const trigger = item.querySelector(".faq-trigger");
    const panel = item.querySelector(".faq-answer-wrap");
    if (trigger) trigger.setAttribute("aria-expanded", String(isOpen));
    if (panel) panel.setAttribute("aria-hidden", String(!isOpen));
  });
}

function onClick(event) {
  const target = event.target.closest("[data-action]");
  if (!target) return;
  const action = target.dataset.action;
  if (action === "lang") {
    toggleLang();
  } else if (action === "skin") {
    state.skin = target.dataset.value;
    syncControls();
  } else if (action === "status") {
    setStatus(target.dataset.value);
  } else if (action === "screen") {
    setScreen(target.dataset.value);
  } else if (action === "mascot") {
    state.mascot = target.dataset.value === "asterisk" ? "asterisk" : "octopus";
    if (state.screen !== "glanceCard") state.screen = "glanceCard";
    syncControls();
  } else if (action === "toggleMascot") {
    state.mascot = state.mascot === "asterisk" ? "octopus" : "asterisk";
    if (state.screen !== "glanceCard") state.screen = "glanceCard";
    syncControls();
  } else if (action === "poke") {
    poke();
  } else if (action === "cycleScreen") {
    cycleScreen();
  } else if (action === "prevStatus") {
    stepStatus(-1);
  } else if (action === "nextStatus") {
    stepStatus(1);
  } else if (action === "focusApp") {
    focusApp();
  } else if (action === "stripScreen") {
    setScreen(target.dataset.value);
    scrollToPlayground();
  } else if (action === "faq") {
    toggleFaq(target);
  }
}

function bindPupilTracking(canvas) {
  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)");
  let raf = 0;
  let nx = 0;
  let ny = 0;

  const paint = () => {
    raf = 0;
    canvas.querySelectorAll(".octo-pupil").forEach((pupil) => {
      pupil.style.transform = `translate(${(nx * 4).toFixed(2)}px, ${(ny * 3.4).toFixed(2)}px)`;
    });
  };

  canvas.addEventListener(
    "pointermove",
    (event) => {
      if (reduced.matches) return;
      const octopus = canvas.querySelector(".octo");
      if (!octopus) return;
      const rect = octopus.getBoundingClientRect();
      nx = Math.max(-1, Math.min(1, (event.clientX - (rect.left + rect.width / 2)) / (rect.width * 0.65)));
      ny = Math.max(-1, Math.min(1, (event.clientY - (rect.top + rect.height * 0.46)) / (rect.height * 0.65)));
      if (!raf) raf = window.requestAnimationFrame(paint);
    },
    { passive: true }
  );

  canvas.addEventListener(
    "pointerleave",
    () => {
      nx = 0;
      ny = 0;
      if (!raf) raf = window.requestAnimationFrame(paint);
    },
    { passive: true }
  );
}

let zoomCurrent = 1;
let zoomTarget = 1;
let zoomRaf = 0;
let reducedMotion = null;

function computeZoomTarget() {
  if (!reducedMotion || reducedMotion.matches) return 1;
  const mobile = window.innerWidth <= 640;
  const minScale = mobile ? 0.96 : 0.94;
  const distance = mobile ? 260 : 440;
  const progress = Math.max(0, Math.min(1, window.scrollY / distance));
  return minScale + (1 - minScale) * progress;
}

function applyZoom(scale) {
  const well = document.querySelector("[data-zoom]");
  if (!well) return;
  well.style.transform = scale >= 0.9995 ? "none" : `scale(${scale.toFixed(4)})`;
}

function tickZoom() {
  zoomRaf = 0;
  const diff = zoomTarget - zoomCurrent;
  if (Math.abs(diff) < 0.0004) {
    zoomCurrent = zoomTarget;
    applyZoom(zoomCurrent);
    return;
  }
  zoomCurrent += diff * 0.18;
  applyZoom(zoomCurrent);
  zoomRaf = window.requestAnimationFrame(tickZoom);
}

function syncZoom(immediate = false) {
  zoomTarget = computeZoomTarget();
  if (immediate) {
    if (zoomRaf) {
      window.cancelAnimationFrame(zoomRaf);
      zoomRaf = 0;
    }
    zoomCurrent = zoomTarget;
    applyZoom(zoomCurrent);
    return;
  }
  if (!zoomRaf) zoomRaf = window.requestAnimationFrame(tickZoom);
}

function syncNav() {
  const nav = document.querySelector("[data-nav]");
  if (!nav) return;
  nav.classList.toggle("is-visible", window.scrollY > 150);
}

function onScroll() {
  syncNav();
  syncZoom(false);
}

function render() {
  const root = document.getElementById("root");
  if (!root) return;
  const t = COPY[state.lang];
  applyMeta(t);
  root.innerHTML = renderPage();
  document.querySelectorAll("[data-canvas]").forEach(bindPupilTracking);
  syncNav();
  syncZoom(true);
  updateClocks();
}

function readStoredLang() {
  try {
    const stored = window.localStorage.getItem(STORAGE_KEY);
    return stored === "en" || stored === "zh" ? stored : null;
  } catch {
    return null;
  }
}

function init() {
  const param = new URLSearchParams(window.location.search).get("lang");
  state.lang = param === "en" || param === "zh" ? param : readStoredLang() || "zh";
  reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

  document.addEventListener("click", onClick);
  window.addEventListener("scroll", onScroll, { passive: true });
  window.addEventListener("resize", () => syncZoom(true), { passive: true });
  if (reducedMotion.addEventListener) {
    reducedMotion.addEventListener("change", () => syncZoom(true));
  }

  render();
  window.setInterval(updateClocks, 1000);
}

init();
