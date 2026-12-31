import type { HighlightKey, ScreenshotKey } from "./links";
import { de } from "./locales/de";
import { fr } from "./locales/fr";
import { ja } from "./locales/ja";
import { ko } from "./locales/ko";
import { zhTw } from "./locales/zh-tw";

export type Locale = "en" | "zh" | "zh-tw" | "ja" | "ru" | "fr" | "ko" | "de";

export const locales: Locale[] = ["en", "zh", "zh-tw", "ja", "ru", "fr", "ko", "de"];
export const defaultLocale: Locale = "en";

/** Locales with the full page set (safety, comparison, compatibility, release notes). The others have the home page only. */
export type FullLocale = "en" | "zh";

/** Each language named in itself, for the language menu. */
export const languageNames: Record<Locale, string> = {
  en: "English",
  zh: "简体中文",
  "zh-tw": "繁體中文",
  ja: "日本語",
  ru: "Русский",
  fr: "Français",
  ko: "한국어",
  de: "Deutsch",
};

export interface Dictionary {
  meta: {
    title: string;
    description: string;
    ogDescription: string;
    keywords: string[];
  };
  nav: {
    highlights: string;
    screenshots: string;
    howItWorks: string;
    faq: string;
    compare: string;
    guide: string;
    releases: string;
    compatibility: string;
    safety: string;
    download: string;
    star: string;
  };
  a11y: {
    mainNav: string;
    footerNav: string;
    facts: string;
    featuredOnFazier: string;
    languageMenu: string;
    skipToContent: string;
    /** Labels for the hero scene's pause/play control (WCAG 2.2.2). */
    pauseAnimation: string;
    playAnimation: string;
    starOnGitHub: string;
  };
  hero: {
    badge: string;
    titleLead: string;
    titleHighlight: string;
    subtitle: string;
    primaryCta: string;
    secondaryCta: string;
    starCta: string;
  };
  stats: { value: string; label: string }[];
  testimonials: { heading: string; note: string };
  highlights: {
    heading: string;
    items: Record<HighlightKey, { title: string; description: string }>;
  };
  trust: {
    heading: string;
    body: string;
    points: string[];
    cta: string;
  };
  screenshots: {
    heading: string;
    items: Record<
      ScreenshotKey,
      { alt: string; title: string; description: string }
    >;
  };
  howItWorks: {
    heading: string;
    steps: { step: string; title: string; description: string }[];
    guideCta: string;
    homebrew: { heading: string; description: string; note: string };
  };
  faq: {
    heading: string;
    body: string;
    /** `link` is optional and rendered after the answer; it is not part of the FAQPage schema text. */
    items: { question: string; answer: string; link?: { href: string; label: string } }[];
  };
  finalCta: {
    heading: string;
    body: string;
    primaryCta: string;
    secondaryCta: string;
    caption: string;
    /** "Latest version" line under the download buttons; {version} and {date} are filled in. */
    latest: string;
    latestLink: string;
    starCta: string;
    /** Shown under the download buttons where third-party mirrors are common. */
    verify?: { heading: string; body: string; command: string; expected: string };
  };
  footer: {
    copyright: string;
    github: string;
    releases: string;
    contact: string;
    feedback: string;
    reportBug: string;
    donate: string;
    donateWhy: string;
  };
  promo: {
    eyebrow: string;
    name: string;
    tagline: string;
    cta: string;
    toastLead: string;
    toastBody: string;
    toastCta: string;
    dismiss: string;
  };
}

const en: Dictionary = {
  meta: {
    title: "FanBar — Free, Open-Source Mac Fan Control",
    description:
      "FanBar is a free, open-source Mac fan control app for the menu bar. Monitor temperatures and fan speeds, set a fixed RPM, or create temperature-based fan curves.",
    ogDescription:
      "Free, open-source Mac fan control from the menu bar, with live temperatures, fixed RPM, and editable temperature-based fan curves.",
    keywords: [
      "FanBar",
      "macOS fan control",
      "Mac fan speed app",
      "menu bar temperature monitor",
      "AppleSMC fan control",
      "open source macOS utility",
      "Mac cooling software",
      "FanBar Mac mini M6 support",
      "Mac mini M6 fan control",
      "Mac mini M6 temperature monitor",
      "FanBar macOS 27 support",
      "macOS 27 fan speed control",
      "macOS 27 menu bar temperature monitor",
    ],
  },
  nav: {
    highlights: "Highlights",
    screenshots: "Screenshots",
    howItWorks: "How it works",
    faq: "FAQ",
    compare: "Compare",
    guide: "Guide",
    releases: "Release notes",
    compatibility: "Compatibility",
    safety: "Safety",
    download: "Download",
    star: "Star",
  },
  a11y: {
    mainNav: "Main navigation",
    footerNav: "Footer navigation",
    facts: "FanBar facts",
    featuredOnFazier: "Featured on Fazier",
    languageMenu: "Language",
    skipToContent: "Skip to content",
    pauseAnimation: "Pause animation",
    playAnimation: "Play animation",
    starOnGitHub: "Star FanBar on GitHub",
  },
  hero: {
    badge: "Free / Open source / Native macOS",
    titleLead: "See the heat.",
    titleHighlight: "Steer the fans.",
    subtitle:
      "FanBar is a free, open-source Mac fan control app for the menu bar. Monitor temperatures and fan speeds, set a fixed RPM, or create temperature-based fan curves. It supports macOS 11 and later on compatible Apple Silicon and Intel Macs.",
    primaryCta: "Download for macOS",
    secondaryCta: "View on GitHub",
    starCta: "Star FanBar on GitHub",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur and later" },
    { value: "6", label: "Cooling modes, Automatic to Extreme" },
    { value: "GPL-3.0", label: "Free and open source, no account or ads" },
    { value: "100%", label: "Of releases notarized by Apple" },
  ],
  testimonials: {
    heading: "What Mac users say.",
    note: "Verbatim quotes from GitHub, Reddit, Bilibili, and email.",
  },
  highlights: {
    heading:
      "Everything you need to understand and tame your Mac's fans.",
    items: {
      status: {
        title: "At-a-glance status",
        description:
          "Show the menu-bar icon, CPU temperature, average fan RPM, or both — side by side or stacked.",
      },
      icons: {
        title: "Six menu-bar icons",
        description:
          "Pick from six icons that spin with the fans and coast to a stop when they halt.",
      },
      widget: {
        title: "Desktop widget",
        description:
          "On macOS 14+, see fan RPM, CPU temperature, and control mode on your desktop. macOS schedules refreshes.",
      },
      live: {
        title: "Live visualization",
        description:
          "Each fan shows its RPM and speed band on a 0-to-max meter, with a rolling ten-minute temperature chart.",
      },
      resources: {
        title: "Load at a glance",
        description:
          "CPU, GPU, memory, and disk in one grid, with levels shown by color and words. Disk status uses free space.",
      },
      modes: {
        title: "Multiple cooling modes",
        description:
          "Automatic, a fixed target RPM, or a Silent, Balanced, Performance, or Extreme preset.",
      },
      curves: {
        title: "Smart temperature curves",
        description:
          "Each preset has its own editable curve, mapping temperature to fan output.",
      },
      source: {
        title: "Selectable temperature source",
        description:
          "Drive the curve from CPU, GPU, or SSD; unavailable sensors fall back safely.",
      },
      alerts: {
        title: "High-temperature alerts",
        description:
          "Opt-in alerts at a threshold you set (60–105°C) with a sound you choose; one tap to maximum cooling.",
      },
      automation: {
        title: "Command line & Raycast",
        description:
          "Switch presets, hold a fixed RPM, or read status from Terminal and scripts with the fanbar CLI, or from Raycast. Install it in Settings.",
      },
      log: {
        title: "CSV log",
        description:
          "Record temperatures, fan speeds, and control mode every 2–60 seconds to CSV files.",
      },
      safe: {
        title: "Safe by default",
        description:
          "Targets stay within hardware limits; FanBar attempts to restore Automatic on quit, disconnect, or service failure.",
      },
      language: {
        title: "Eight interface languages",
        description:
          "English, 简体中文, 繁體中文, 日本語, Русский, Français, 한국어, or Deutsch — switch without a restart.",
      },
    },
  },
  trust: {
    heading: "Manual control only after you approve it.",
    body: "FanBar keeps everyday use safe and quiet under macOS's own automatic management. Manual fan control opens only after a signed, privileged helper is explicitly authorized — first-run guidance explains exactly why it's needed.",
    points: [
      "Read temperatures and fan speeds without enabling manual fan control",
      "The helper only reads fans and sets a bounded target — never arbitrary SMC writes",
      "Presets can auto-restore Automatic after 15 min, 30 min, or an hour",
      "Every release ships notarized by Apple; the source, helper included, is public",
    ],
    cta: "Is FanBar safe? See exactly what the helper can do",
  },
  screenshots: {
    heading: "A calm, native interface — not a dashboard.",
    items: {
      popover: {
        alt: "FanBar English dual-fan menu-bar popover",
        title: "Menu-bar popover",
        description: "See each fan’s RPM and speed range side by side, CPU/GPU temperatures, and system load. SSD and battery temperatures appear when available.",
      },
      cooling: {
        alt: "FanBar cooling settings",
        title: "Cooling curves",
        description: "Edit separate temperature → RPM curves for Silent, Balanced, Performance, and Extreme, using CPU, GPU, or SSD temperature.",
      },
      menubar: {
        alt: "FanBar menu bar display settings",
        title: "Menu bar display",
        description:
          "Choose from six icons and preview CPU temperature, average fan RPM, or both, side by side or stacked.",
      },
    },
  },
  howItWorks: {
    heading: "From install to manual control in three steps.",
    guideCta: "Read the configuration guide",
    homebrew: {
      heading: "Prefer Homebrew?",
      description: "Add the official tap to install the signed, notarized universal app for Apple Silicon and Intel.",
      note: "Already installed the DMG? Quit FanBar and move the existing /Applications/FanBar.app to the Trash before installing with Homebrew.",
    },
    steps: [
      {
        step: "01",
        title: "Launch & read",
        description:
          "Open FanBar and see current temperature and fan speed right in the menu bar.",
      },
      {
        step: "02",
        title: "Approve once",
        description:
          "The first time you switch modes, approve the one-time macOS permission. Temperatures and fan speeds work without it.",
      },
      {
        step: "03",
        title: "Choose a preset",
        description:
          "Pick a preset or fixed RPM — or return to Automatic any time.",
      },
    ],
  },
  faq: {
    heading: "Answers, in plain language.",
    body: "Platform support, permissions, licensing, and what manual fan control actually does — short answers, no marketing.",
    items: [
      {
        question: "What is FanBar?",
        answer:
          "FanBar is a free, open-source macOS menu-bar app that shows live CPU, GPU, SSD, and battery temperatures and lets you set fan speed manually. It runs on macOS 11 Big Sur and later, on Apple Silicon and Intel Macs that expose fan data through AppleSMC. Everyday cooling stays under macOS's automatic control; manual modes are optional and reversible.",
      },
      {
        question: "Is FanBar free, and do I need an account?",
        answer:
          "FanBar is free and open source under GPL-3.0, with no account, subscription, or ads. Notarized builds are on GitHub Releases, and the source includes the helper. The FanBar name and icon are excluded from the license.",
      },
      {
        question: "Which Macs and macOS versions are supported?",
        answer:
          "macOS 11 Big Sur or later, on Apple Silicon and Intel Macs that expose readable AppleSMC fan data. The desktop widget requires macOS 14 or later. The control service registers through SMAppService on macOS 13 and later, and through launchd on macOS 11–12.",
      },
      {
        question: "Does FanBar need root access or install a privileged helper?",
        answer:
          "Only for manual fan control, and only after you approve it. FanBar.app talks to a signed FanBarHelper over privileged XPC: the helper runs as root but exposes no arbitrary SMC writes — it reads fan state, sets a bounded target, and restores automatic control. If you never enable fan control, the helper stays idle.",
      },
      {
        question: "Which temperatures and fan speeds can FanBar read?",
        answer:
          "CPU and GPU temperature on every supported Mac, plus SSD and battery temperatures where those sensors exist. It reads each fan's current RPM and hardware minimum and maximum, and the menu bar can show the icon, CPU temperature, average RPM, or a combination. Optional notifications fire when CPU or GPU reaches a threshold you set between 60°C and 105°C, 90°C by default.",
      },
      {
        question: "What cooling modes does FanBar offer?",
        answer:
          "Six: Automatic (macOS control), a fixed target RPM, and the Silent, Balanced, Performance, and Extreme preset curves. Each preset has its own editable temperature-to-RPM curve and can be pinned to the menu-bar panel; presets can auto-restore Automatic after 15 minutes, 30 minutes, or one hour.",
      },
      {
        question: "Can I control FanBar from Terminal, scripts, or Raycast?",
        answer:
          "Yes. FanBar 0.7.0 and later include the fanbar command-line tool: fanbar status, fanbar preset set performance, fanbar mode fixed 3000, and fanbar mode auto, with --json output and --hold to keep a mode until you change it. Install it from Settings → General → Command Line & Automation, which can also set up Raycast Script Commands for switching presets and seeing temperatures. Commands go through the FanBar app, and switching modes needs the approved control service.",
      },
      {
        question: "Why is my MacBook fan so loud?",
        answer:
          "A loud fan means your Mac is moving heat, usually from an app or background task using a lot of CPU or GPU, a warm room, or blocked vents. Open Activity Monitor, sort by % CPU, and deal with whatever is at the top. A fan control app can smooth how the fans ramp up, but it can't make a busy chip produce less heat.",
        link: { href: "/blog/why-is-my-macbook-fan-so-loud", label: "Read the full troubleshooting guide" },
      },
      {
        question: "What happens if manual fan control fails or the app quits?",
        answer:
          "Targets stay within each fan's reported hardware range. FanBar attempts to restore macOS automatic control when a preset expires, the app quits or loses its connection, or the control service fails.",
      },
      {
        question: "Which languages does FanBar support?",
        answer:
          "English, Simplified Chinese, Traditional Chinese, Japanese, Russian, French, Korean, and German. Choose System or a specific language in Settings → General → Interface language, and the menu-bar popover, settings, onboarding, and status messages switch instantly without a restart.",
      },
    ],
  },
  finalCta: {
    heading: "Give your fans a calmer job.",
    body: "Notarized builds for Apple Silicon, Intel, and Universal Macs. Free, open source, and honest about the trade-offs of manual control.",
    primaryCta: "Download the .dmg",
    secondaryCta: "View on GitHub",
    caption: "MACOS 11+ / APPLE SILICON & INTEL / DMG & HOMEBREW",
    latest: "Latest: FanBar {version}, released {date}",
    latestLink: "What's new",
    starCta: "If FanBar helps, star it on GitHub",
  },
  footer: {
    copyright: "FanBar / GPL-3.0 License",
    github: "GitHub",
    releases: "Release notes",
    contact: "Contact",
    feedback: "Questions, feedback, or a problem with FanBar? We'd love to hear from you.",
    reportBug: "Report a bug",
    donate: "Support FanBar",
    donateWhy: "Help keep FanBar signed and updated",
  },
  promo: {
    eyebrow: "Also by JarinHe",
    name: "Framecho",
    tagline: "Native Mac screen recorder, screenshot tool, and video editor — watermark-free core.",
    cta: "Visit Framecho",
    toastLead: "FanBar is downloading.",
    toastBody: "Also by the same maker: Framecho — native Mac screen recording & screenshots.",
    toastCta: "Explore Framecho",
    dismiss: "Dismiss",
  },
};

const zh: Dictionary = {
  meta: {
    title: "FanBar — 免费开源的 Mac 风扇控制",
    description:
      "FanBar 在菜单栏实时读取 CPU、GPU、SSD 和电池温度，只有在 macOS 的自动曲线不够用时，才需要你手动介入风扇控制。",
    ogDescription: "原生 macOS 菜单栏工具：查看温度，并在需要时管理风扇散热。",
    keywords: [
      "FanBar",
      "Mac 风扇控制",
      "Mac 温度监控",
      "菜单栏温度工具",
      "AppleSMC",
      "macOS 散热",
      "开源 Mac 软件",
      "FanBar Mac mini M6 支持",
      "Mac mini M6 风扇控制",
      "Mac mini M6 温度监控",
      "FanBar macOS 27 支持",
      "macOS 27 风扇转速控制",
      "macOS 27 菜单栏温度监控",
    ],
  },
  nav: {
    highlights: "亮点",
    screenshots: "截图",
    howItWorks: "使用方式",
    faq: "常见问题",
    compare: "产品对比",
    guide: "使用说明",
    releases: "更新日志",
    compatibility: "兼容性",
    safety: "安全性",
    download: "下载",
    star: "星标",
  },
  a11y: {
    mainNav: "主导航",
    footerNav: "页脚导航",
    facts: "FanBar 数据",
    featuredOnFazier: "入选 Fazier 推荐",
    languageMenu: "语言",
    skipToContent: "跳到正文",
    pauseAnimation: "暂停动画",
    playAnimation: "播放动画",
    starOnGitHub: "在 GitHub 为 FanBar 标星",
  },
  hero: {
    badge: "原生 macOS 菜单栏",
    titleLead: "温度看得见，",
    titleHighlight: "风扇听你的。",
    subtitle:
      "FanBar 是免费开源的原生 macOS 菜单栏应用，可查看温度与风扇转速，支持 macOS 11 及以上的兼容 Apple Silicon 与 Intel Mac。日常由 macOS 自动管理散热；批准签名控制服务后，可设置目标转速或编辑温控曲线。",
    primaryCta: "下载 macOS 版",
    secondaryCta: "查看 GitHub 源码",
    starCta: "在 GitHub 为 FanBar 标星",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur 及以上版本" },
    { value: "6", label: "散热模式，从自动到极速" },
    { value: "GPL-3.0", label: "免费开源，无需账号，没有广告" },
    { value: "100%", label: "版本均经 Apple 公证" },
  ],
  testimonials: {
    heading: "来自 Mac 用户的原话。",
    note: "均出自 GitHub、Reddit、B 站与邮件反馈。",
  },
  highlights: {
    heading: "理解并驾驭 Mac 风扇，所需的一切都在这里。",
    items: {
      status: {
        title: "一眼掌握状态",
        description: "菜单栏可显示图标、CPU 温度、平均风扇 RPM，或并排、上下叠放两者。",
      },
      icons: {
        title: "六款菜单栏图标",
        description: "六种图标可选，随风扇转动，风扇停转时缓缓静止。",
      },
      widget: {
        title: "桌面组件",
        description:
          "macOS 14 及以上，可在桌面查看风扇转速、CPU 温度和控制模式；刷新由系统调度。",
      },
      live: {
        title: "实时可视化",
        description: "每个风扇显示转速和转速区间，转速条从 0 到最大值；温度图展示近十分钟趋势。",
      },
      resources: {
        title: "负载一目了然",
        description: "CPU、GPU、内存与磁盘集中显示，以颜色和文字说明程度；磁盘状态按剩余空间判断。",
      },
      modes: {
        title: "多种散热模式",
        description: "自动、固定目标转速，或静音、均衡、性能、极速预设。",
      },
      curves: {
        title: "智能温控曲线",
        description: "每个预设都有独立可编辑曲线，将温度映射为转速。",
      },
      source: {
        title: "温度来源可选",
        description:
          "可选择 CPU、GPU 或 SSD 驱动曲线；传感器不可用时安全回退。",
      },
      alerts: {
        title: "高温通知",
        description:
          "可自定阈值（60–105°C）和提示音；过热时一键切换到最大散热。",
      },
      automation: {
        title: "命令行与 Raycast",
        description:
          "用 fanbar 命令行在终端或脚本里切换预设、固定转速、查看状态，也能在 Raycast 中操作。在设置中一键安装。",
      },
      log: {
        title: "CSV 日志",
        description: "每 2–60 秒把温度、风扇转速和控制模式记录到 CSV 文件。",
      },
      safe: {
        title: "默认安全",
        description: "转速限制在硬件报告范围内；退出、断连或服务异常时，尽力恢复系统自动控制。",
      },
      language: {
        title: "八种界面语言",
        description: "English、简体中文、繁體中文、日本語、Русский、Français、한국어 与 Deutsch——无需重启即可切换。",
      },
    },
  },
  trust: {
    heading: "只有你批准后，才会开放手动控制。",
    body: "FanBar 日常保持在 macOS 自身的自动管理之下，安全又安静。只有在你明确授权签名的特权服务后，才会开放手动风扇控制——首次使用时会说明原因。",
    points: [
      "无需启用手动控制，即可查看温度与风扇转速",
      "Helper 只能读取风扇数据、设置有限范围内的目标值——从不提供任意 SMC 写入",
      "预设可在 15 分钟、30 分钟或 1 小时后自动恢复「自动」模式",
      "每个版本都经过 Apple 公证；完整源码（含 Helper）公开在 GitHub",
    ],
    cta: "FanBar 安全吗？看看 Helper 到底能做什么",
  },
  screenshots: {
    heading: "克制、原生的界面——不是仪表盘。",
    items: {
      popover: {
        alt: "FanBar 简体中文双风扇菜单栏面板",
        title: "菜单栏面板",
        description: "并排查看每个风扇的实时转速与转速区间，以及 CPU/GPU 温度和系统负载。设备支持时，还会显示 SSD 与电池温度。",
      },
      cooling: {
        alt: "FanBar 散热设置",
        title: "温控曲线",
        description: "静音、均衡、性能、极速各有独立的温度 → 转速曲线，可直接编辑，并选择 CPU、GPU 或 SSD 作为温度来源。",
      },
      menubar: {
        alt: "FanBar 菜单栏显示设置",
        title: "菜单栏显示",
        description: "从六款图标中选择，预览 CPU 温度、平均风扇 RPM 或组合信息；支持并排与上下排列。",
      },
    },
  },
  howItWorks: {
    heading: "从安装到手动控制，只需三步。",
    guideCta: "查看使用说明与常见配置",
    homebrew: {
      heading: "习惯用 Homebrew？",
      description: "添加官方 tap，即可安装适用于 Apple Silicon 与 Intel 的签名、公证通用版。",
      note: "已通过 DMG 安装？请先退出 FanBar，并将现有的 /Applications/FanBar.app 移到废纸篓，再通过 Homebrew 安装。",
    },
    steps: [
      {
        step: "01",
        title: "启动并查看",
        description: "打开 FanBar，菜单栏即可看到当前温度与转速。",
      },
      {
        step: "02",
        title: "授权一次",
        description: "第一次切换模式时，完成一次 macOS 授权；不授权也能查看温度和转速。",
      },
      {
        step: "03",
        title: "选择预设",
        description: "选一个预设或固定转速——随时可切回「自动」。",
      },
    ],
  },
  faq: {
    heading: "用直白的话回答常见问题。",
    body: "支持范围、权限、许可，以及手动风扇控制到底做了什么——简短、具体，不绕弯子。",
    items: [
      {
        question: "FanBar 是什么？",
        answer:
          "FanBar 是一款免费开源的 macOS 菜单栏应用，可实时显示 CPU、GPU、SSD 与电池温度，并在需要时手动设置风扇转速。它支持 macOS 11 Big Sur 及以上、能通过 AppleSMC 读取风扇数据的 Apple Silicon 与 Intel Mac。日常散热仍由 macOS 自动管理，手动模式随时可以退回。",
      },
      {
        question: "FanBar 免费吗？需要注册账号吗？",
        answer:
          "免费且开源，源码采用 GPL-3.0 许可，无需账号、订阅，也没有广告。已公证的安装包发布在 GitHub Releases，包含 Helper 在内的源码公开可查。FanBar 名称与图标不在该许可范围内。",
      },
      {
        question: "支持哪些 Mac 和 macOS 版本？",
        answer:
          "macOS 11 Big Sur 及以上，Apple Silicon 与 Intel Mac 均可，前提是硬件能通过 AppleSMC 提供可读的风扇数据。桌面组件需要 macOS 14 及以上；控制服务在 macOS 13 及以上通过 SMAppService 注册，macOS 11–12 则使用 launchd。",
      },
      {
        question: "FanBar 需要 root 权限或安装特权服务吗？",
        answer:
          "只有在手动控制风扇时才需要，而且必须由你授权。FanBar.app 通过特权 XPC 与签名过的 FanBarHelper 通信：Helper 以 root 运行，但不提供任意 SMC 写入——只能读取风扇状态、设置有限范围内的目标值，以及恢复自动控制。如果你不启用风扇控制，Helper 始终处于闲置状态。",
      },
      {
        question: "FanBar 能读取哪些温度和转速？",
        answer:
          "所有受支持的 Mac 都能读取 CPU 与 GPU 温度；当硬件提供对应传感器时，还会读取 SSD 与电池温度。它会读取每个风扇的当前转速以及硬件上下限，菜单栏可显示图标、CPU 温度、平均转速或它们的组合。CPU 或 GPU 达到你设定的阈值（60–105°C，默认 90°C）时可选发送通知。",
      },
      {
        question: "FanBar 提供哪些散热模式？",
        answer:
          "共六种：自动（交还 macOS 控制）、固定目标转速，以及静音、均衡、性能、极速四个预设曲线。每个预设都有独立可编辑的温度 → 转速曲线，并可固定到菜单栏面板；预设可在 15 分钟、30 分钟或 1 小时后自动恢复「自动」。",
      },
      {
        question: "可以在终端、脚本或 Raycast 里控制 FanBar 吗？",
        answer:
          "可以。FanBar 0.7.0 起自带 fanbar 命令行工具：fanbar status、fanbar preset set performance、fanbar mode fixed 3000、fanbar mode auto，支持 --json 输出，加 --hold 可让模式保持到你手动更改。在 设置 → 通用 → 命令行与自动化 中安装，同一处还能设置 Raycast 脚本命令，用来切换预设和查看温度。命令通过 FanBar 执行，切换模式需要已批准风扇控制服务。",
      },
      {
        question: "手动控制失效或应用退出时会怎样？",
        answer:
          "目标转速限制在每个风扇报告的硬件范围内；当预设到期、应用退出、连接中断或控制服务失败时，FanBar 会尽力恢复 macOS 自动控制。",
      },
      {
        question: "FanBar 支持哪些语言？",
        answer:
          "英文、简体中文、繁体中文、日文、俄文、法文、韩文与德文。在「设置 → 通用 → 界面语言」中选择跟随系统或指定语言，菜单栏面板、设置窗口、引导流程与状态提示都会即时切换，无需重启。",
      },
    ],
  },
  finalCta: {
    heading: "让风扇的工作，从容一点。",
    body: "已公证的 Apple Silicon、Intel 与通用版安装包。免费开源，也坦诚说明手动控制的取舍。",
    primaryCta: "下载 .dmg",
    secondaryCta: "查看 GitHub",
    caption: "免费开源 / MACOS 11 及以上 / APPLE SILICON 与 INTEL",
    latest: "最新版本：FanBar {version}，发布于 {date}",
    latestLink: "查看更新内容",
    starCta: "如果觉得有用，欢迎在 GitHub 标星",
  },
  footer: {
    copyright: "FanBar / GPL-3.0 许可",
    github: "GitHub",
    releases: "更新日志",
    contact: "联系我们",
    feedback: "欢迎反馈产品问题、使用体验或改进建议。",
    reportBug: "报告问题",
    donate: "支持 FanBar",
    donateWhy: "支持公证签名和持续更新",
  },
  promo: {
    eyebrow: "作者的另一款 Mac 应用",
    name: "Framecho",
    tagline: "原生 macOS 录屏、截图与视频剪辑工具，核心功能永久免费无水印。",
    cta: "访问 Framecho",
    toastLead: "FanBar 已开始下载",
    toastBody: "顺便看看作者的另一款原生 Mac 工具：Framecho 录屏与截图。",
    toastCta: "了解 Framecho",
    dismiss: "关闭提示",
  },
};

// Russian: home page only. Mode and menu names match the app's Russian interface.
const ru: Dictionary = {
  meta: {
    title: "FanBar — бесплатное управление вентиляторами Mac с открытым кодом",
    description:
      "FanBar — бесплатная программа с открытым исходным кодом для строки меню Mac: температура CPU, GPU, SSD и аккумулятора, скорость вентиляторов, фиксированные обороты и кривые по температуре.",
    ogDescription:
      "Бесплатное управление вентиляторами Mac из строки меню: температуры в реальном времени, фиксированные обороты и настраиваемые кривые.",
    keywords: [
      "FanBar",
      "управление вентиляторами Mac",
      "скорость вентилятора Mac",
      "температура Mac",
      "температура процессора Mac",
      "программа для вентилятора MacBook",
      "альтернатива Macs Fan Control",
      "Apple Silicon вентилятор",
    ],
  },
  nav: {
    highlights: "Возможности",
    screenshots: "Скриншоты",
    howItWorks: "Как это работает",
    faq: "Вопросы",
    compare: "Сравнение",
    guide: "Руководство",
    releases: "Обновления",
    compatibility: "Совместимость",
    safety: "Безопасность",
    download: "Скачать",
    star: "Star",
  },
  a11y: {
    mainNav: "Основная навигация",
    footerNav: "Навигация в подвале",
    facts: "Факты о FanBar",
    featuredOnFazier: "FanBar на Fazier",
    languageMenu: "Язык",
    skipToContent: "Перейти к содержанию",
    pauseAnimation: "Остановить анимацию",
    playAnimation: "Запустить анимацию",
    starOnGitHub: "Поставить звезду FanBar на GitHub",
  },
  hero: {
    badge: "Бесплатно / Открытый код / Нативно для macOS",
    titleLead: "Следите за нагревом.",
    titleHighlight: "Управляйте вентиляторами.",
    subtitle:
      "FanBar живёт в строке меню: показывает температуру и скорость вентиляторов, позволяет задать фиксированные обороты или кривую по температуре. Работает на macOS 11 и новее, на совместимых Mac с Apple Silicon и Intel.",
    primaryCta: "Скачать для macOS",
    secondaryCta: "Исходный код на GitHub",
    starCta: "Поставить звезду на GitHub",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur и новее" },
    { value: "6", label: "Режимов охлаждения, от «Авто» до «Максимум»" },
    { value: "GPL-3.0", label: "Бесплатно и открыто, без учётной записи и рекламы" },
    { value: "100%", label: "Версий с нотаризацией Apple" },
  ],
  testimonials: {
    heading: "Что говорят пользователи Mac.",
    note: "Дословные отзывы с GitHub, Reddit, Bilibili и из писем.",
  },
  highlights: {
    heading: "Всё, чтобы понять вентиляторы своего Mac и управлять ими.",
    items: {
      status: {
        title: "Всё видно сразу",
        description: "В строке меню — значок, температура CPU, средние обороты вентиляторов или всё вместе.",
      },
      icons: {
        title: "Шесть значков",
        description: "Значок в строке меню вращается вместе с вентиляторами и плавно останавливается с ними.",
      },
      widget: {
        title: "Виджет на рабочий стол",
        description: "В macOS 14 и новее: обороты, температура CPU и режим на рабочем столе. Частоту обновления определяет система.",
      },
      live: {
        title: "Живой график",
        description: "Обороты и диапазон скорости каждого вентилятора на шкале от 0 до максимума; график температур за последние 10 минут.",
      },
      resources: {
        title: "Нагрузка одним взглядом",
        description: "CPU, GPU, память и диск в одной сетке, с цветами и подписями. Состояние диска зависит от свободного места.",
      },
      modes: {
        title: "Несколько режимов",
        description: "«Авто», фиксированные обороты или пресеты «Тихий», «Баланс», «Мощный» и «Максимум».",
      },
      curves: {
        title: "Кривые по температуре",
        description: "У каждого пресета своя редактируемая кривая «температура → обороты».",
      },
      source: {
        title: "Выбор датчика",
        description: "Кривая может следовать за CPU, GPU или SSD; при недоступном датчике — безопасный запасной вариант.",
      },
      alerts: {
        title: "Предупреждения о перегреве",
        description: "Порог от 60 до 105 °C и звук на выбор; при перегреве — максимальное охлаждение в один клик.",
      },
      automation: {
        title: "Командная строка и Raycast",
        description:
          "CLI fanbar переключает пресеты, задаёт обороты и показывает состояние из Терминала, скриптов и Raycast. Устанавливается в настройках.",
      },
      log: {
        title: "Журнал CSV",
        description: "Температуры, обороты и режим каждые 2–60 секунд в файлы CSV.",
      },
      safe: {
        title: "Безопасно по умолчанию",
        description: "Обороты ограничены аппаратным диапазоном; при выходе, разрыве связи или сбое FanBar пытается вернуть режим «Авто».",
      },
      language: {
        title: "Восемь языков интерфейса",
        description: "English, 简体中文, 繁體中文, 日本語, Русский, Français, 한국어 и Deutsch — переключение без перезапуска.",
      },
    },
  },
  trust: {
    heading: "Ручное управление — только после вашего разрешения.",
    body: "В обычной работе вентиляторами управляет сама macOS. Ручное управление включается только после того, как вы явно разрешите подписанный вспомогательный компонент (helper) — при первом запуске FanBar объясняет, зачем он нужен.",
    points: [
      "Температуры и обороты доступны без включения ручного управления",
      "Helper только читает данные вентиляторов и задаёт обороты в допустимых пределах — никаких произвольных записей в SMC",
      "Пресеты могут сами вернуть режим «Авто» через 15 минут, 30 минут или час",
      "Каждая версия проходит нотаризацию Apple; исходный код, включая helper, открыт",
    ],
    cta: "Безопасен ли FanBar? Что именно может helper (англ.)",
  },
  screenshots: {
    heading: "Спокойный нативный интерфейс, а не приборная панель.",
    items: {
      popover: {
        alt: "Окно FanBar в строке меню",
        title: "Окно в строке меню",
        description: "Обороты каждого вентилятора, нагрузка, температуры и переключение режимов.",
      },
      cooling: {
        alt: "Настройки охлаждения FanBar",
        title: "Кривые охлаждения",
        description: "Кривая «температура → обороты» для каждого пресета.",
      },
      menubar: {
        alt: "Настройки отображения FanBar в строке меню",
        title: "Отображение в строке меню",
        description: "Предпросмотр того, что будет показано в строке меню.",
      },
    },
  },
  howItWorks: {
    heading: "От установки до ручного управления — три шага.",
    guideCta: "Открыть руководство по настройке",
    homebrew: {
      heading: "Предпочитаете Homebrew?",
      description: "Добавьте официальный tap для установки подписанной универсальной сборки с нотаризацией для Apple Silicon и Intel.",
      note: "Уже установили через DMG? Закройте FanBar и переместите существующий /Applications/FanBar.app в Корзину перед установкой через Homebrew.",
    },
    steps: [
      {
        step: "01",
        title: "Запустите и смотрите",
        description: "Откройте FanBar — температура и скорость вентиляторов появятся в строке меню.",
      },
      {
        step: "02",
        title: "Разрешите один раз",
        description: "При первом переключении режима подтвердите разовый запрос macOS. Температуры и обороты видны и без него.",
      },
      {
        step: "03",
        title: "Выберите режим",
        description: "Пресет или фиксированные обороты — а вернуться в «Авто» можно в любой момент.",
      },
    ],
  },
  faq: {
    heading: "Ответы простым языком.",
    body: "Поддержка, разрешения, лицензия и что на самом деле делает ручное управление — коротко и без рекламы.",
    items: [
      {
        question: "Что такое FanBar?",
        answer:
          "Бесплатная программа с открытым кодом для строки меню macOS. Показывает температуру CPU, GPU, SSD и аккумулятора и позволяет вручную задавать скорость вентиляторов. Работает на macOS 11 Big Sur и новее, на Mac с Apple Silicon и Intel, которые отдают данные вентиляторов через AppleSMC. В обычной работе охлаждением управляет macOS; ручные режимы необязательны и обратимы.",
      },
      {
        question: "Где скачать оригинальную версию?",
        answer:
          "Только на GitHub Releases (github.com/helson-lin/FanBar/releases) или через Homebrew. FanBar бесплатен, поэтому «взломанные» версии не нужны, а копии со сторонних сайтов могут быть изменены — это особенно важно для программы с компонентом, работающим от root. Проверить подлинность можно командой в Терминале — см. блок «Проверьте, что у вас оригинал» ниже.",
      },
      {
        question: "FanBar бесплатен? Нужна ли учётная запись?",
        answer:
          "Да. FanBar бесплатен, исходный код открыт по GPL-3.0, без аккаунта, подписки и рекламы. Сборки с нотаризацией опубликованы в GitHub Releases, исходный код helper тоже открыт. Название FanBar и значок не входят в эту лицензию.",
      },
      {
        question: "Какие Mac и версии macOS поддерживаются?",
        answer:
          "macOS 11 Big Sur и новее на Mac с Apple Silicon и Intel, у которых данные вентиляторов доступны через AppleSMC. Виджету нужна macOS 14 или новее. Служба управления регистрируется через SMAppService на macOS 13+ и через launchd на macOS 11–12.",
      },
      {
        question: "Нужны ли права root? Устанавливается ли helper?",
        answer:
          "Только для ручного управления вентиляторами и только после вашего разрешения. FanBar.app общается с подписанным FanBarHelper через защищённый XPC: helper работает от root, но не позволяет произвольно писать в SMC — он читает состояние вентиляторов, задаёт обороты в допустимых пределах и возвращает автоматическое управление. Если не включать управление, helper не используется.",
      },
      {
        question: "Можно ли управлять FanBar из Терминала, скриптов или Raycast?",
        answer:
          "Да. Начиная с 0.7.0 в FanBar есть инструмент командной строки fanbar: fanbar status, fanbar preset set performance, fanbar mode fixed 3000 и fanbar mode auto, с выводом --json и флагом --hold, чтобы режим держался, пока вы его не измените. Установите его в Настройки → Основные → Командная строка и автоматизация; там же настраиваются Script Commands для Raycast — переключение пресетов и температуры. Команды выполняются через приложение FanBar, а для смены режима нужна одобренная служба управления.",
      },
      {
        question: "Что будет, если ручное управление даст сбой или приложение закроется?",
        answer:
          "Обороты ограничены диапазоном каждого вентилятора. FanBar пытается вернуть автоматическое управление macOS при завершении пресета, выходе из приложения, потере связи или сбое службы.",
      },
      {
        question: "Есть ли русский интерфейс?",
        answer:
          "Да. FanBar доступен на русском, английском, упрощённом и традиционном китайском, японском, французском, корейском и немецком. Язык выбирается в «Настройки → Основные → Язык интерфейса» и меняется без перезапуска.",
      },
    ],
  },
  finalCta: {
    heading: "Пусть вентиляторы работают спокойнее.",
    body: "Сборки с нотаризацией Apple для Apple Silicon, Intel и универсальные. Бесплатно, с открытым кодом и честно о компромиссах ручного управления.",
    primaryCta: "Скачать .dmg",
    secondaryCta: "Открыть GitHub",
    caption: "MACOS 11+ / APPLE SILICON И INTEL / DMG И HOMEBREW",
    latest: "Последняя версия: FanBar {version}, {date}",
    latestLink: "Что нового (англ.)",
    starCta: "Если FanBar полезен, поставьте звезду на GitHub",
    verify: {
      heading: "Проверьте, что у вас оригинал",
      body: "Скачивайте FanBar только с GitHub или через Homebrew. После установки выполните в Терминале:",
      command: "spctl -a -vv /Applications/FanBar.app",
      expected: "Оригинал покажет «Notarized Developer ID» и команду разработчика 64S5F787T9.",
    },
  },
  footer: {
    copyright: "FanBar / Лицензия GPL-3.0",
    github: "GitHub",
    releases: "История версий (англ.)",
    contact: "Связаться с нами",
    feedback: "Есть вопрос, отзыв или проблема с FanBar? Напишите нам.",
    reportBug: "Сообщить об ошибке",
    donate: "Поддержать FanBar",
    donateWhy: "Поддержать подпись и обновления",
  },
  promo: {
    eyebrow: "Другое приложение автора для Mac",
    name: "Framecho",
    tagline: "Нативное приложение для записи экрана, скриншотов и монтажа на macOS — база бесплатно и без водяных знаков.",
    cta: "Открыть Framecho",
    toastLead: "Загрузка FanBar началась",
    toastBody: "Посмотрите также Framecho — нативное приложение автора для записи экрана и скриншотов.",
    toastCta: "Перейти на Framecho",
    dismiss: "Закрыть",
  },
};

// Traditional Chinese, Japanese, French, Korean, and German live in ./locales.
export const dictionaries: Record<Locale, Dictionary> = { en, zh, "zh-tw": zhTw, ja, ru, fr, ko, de };

export function getDictionary(locale: Locale): Dictionary {
  return dictionaries[locale] ?? dictionaries[defaultLocale];
}
