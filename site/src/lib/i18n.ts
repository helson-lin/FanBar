import type { HighlightKey, ScreenshotKey } from "./links";
import { fr } from "./locales/fr";
import { ja } from "./locales/ja";
import { zhTw } from "./locales/zh-tw";

export type Locale = "en" | "zh" | "zh-tw" | "ja" | "ru" | "fr";

export const locales: Locale[] = ["en", "zh", "zh-tw", "ja", "ru", "fr"];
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
    releases: string;
    compatibility: string;
    safety: string;
    download: string;
  };
  a11y: {
    mainNav: string;
    footerNav: string;
    facts: string;
    languageMenu: string;
  };
  hero: {
    badge: string;
    titleLead: string;
    titleHighlight: string;
    subtitle: string;
    primaryCta: string;
    secondaryCta: string;
    compatibilityCta: string;
  };
  stats: { value: string; label: string }[];
  highlights: {
    badge: string;
    heading: string;
    items: Record<HighlightKey, { title: string; description: string }>;
  };
  trust: {
    badge: string;
    heading: string;
    body: string;
    points: string[];
    cta: string;
  };
  screenshots: {
    badge: string;
    heading: string;
    items: Record<
      ScreenshotKey,
      { alt: string; title: string; description: string }
    >;
  };
  howItWorks: {
    badge: string;
    heading: string;
    steps: { step: string; title: string; description: string }[];
  };
  faq: {
    badge: string;
    heading: string;
    body: string;
    /** `link` is optional and rendered after the answer; it is not part of the FAQPage schema text. */
    items: { question: string; answer: string; link?: { href: string; label: string } }[];
  };
  finalCta: {
    badge: string;
    heading: string;
    body: string;
    primaryCta: string;
    secondaryCta: string;
    caption: string;
    /** "Latest version" line under the download buttons; {version} and {date} are filled in. */
    latest: string;
    latestLink: string;
    /** Shown under the download buttons where third-party mirrors are common. */
    verify?: { heading: string; body: string; command: string; expected: string };
  };
  footer: {
    copyright: string;
    github: string;
    releases: string;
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
    releases: "Release notes",
    compatibility: "Compatibility",
    safety: "Safety",
    download: "Download",
  },
  a11y: {
    mainNav: "Main navigation",
    footerNav: "Footer navigation",
    facts: "FanBar facts",
    languageMenu: "Language",
  },
  hero: {
    badge: "Free · Open source · Native macOS",
    titleLead: "Free, open-source",
    titleHighlight: "Mac fan control.",
    subtitle:
      "FanBar is a free, open-source Mac fan control app for the menu bar. Monitor temperatures and fan speeds, set a fixed RPM, or create temperature-based fan curves. It supports macOS 11 and later on compatible Apple Silicon and Intel Macs.",
    primaryCta: "Download for macOS",
    secondaryCta: "View on GitHub",
    compatibilityCta: "View compatibility evidence",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur and later" },
    { value: "6", label: "Cooling modes, Automatic to Extreme" },
    { value: "GPL-3.0", label: "Free and open source, no account or ads" },
    { value: "100%", label: "Of releases notarized by Apple" },
  ],
  highlights: {
    badge: "Highlights",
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
          "On macOS 14+, pin FanBar to the desktop for RPM, speed, and control mode.",
      },
      live: {
        title: "Live visualization",
        description:
          "Each fan leads with its RPM on a 0-to-max meter; the chart spans 10 minutes to an hour.",
      },
      resources: {
        title: "Load at a glance",
        description:
          "CPU, GPU, memory, and disk in one grid, colored by level with words, not just color.",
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
      log: {
        title: "CSV log",
        description:
          "Record temperatures, fan speeds, and control mode every 2–60 seconds to CSV files.",
      },
      safe: {
        title: "Safe by default",
        description:
          "Targets stay clamped to hardware range; failure restores automatic control.",
      },
      language: {
        title: "Six interface languages",
        description:
          "English, 简体中文, 繁體中文, 日本語, Русский, or Français — switch without a restart.",
      },
    },
  },
  trust: {
    badge: "Built for trust",
    heading: "Manual control only after you approve it.",
    body: "FanBar keeps everyday use safe and quiet under macOS's own automatic management. Manual fan control opens only after a signed, privileged helper is explicitly authorized — first-run guidance explains exactly why it's needed.",
    points: [
      "FanBar.app → privileged XPC → signed helper (root) → AppleSMC",
      "The helper only reads fans and sets a bounded target — never arbitrary SMC writes",
      "Presets can auto-restore Automatic after 15 min, 30 min, or an hour",
      "Every release ships notarized by Apple; the source, helper included, is public",
    ],
    cta: "Is FanBar safe? See exactly what the helper can do",
  },
  screenshots: {
    badge: "Interface",
    heading: "A calm, native interface — not a dashboard.",
    items: {
      popover: {
        alt: "FanBar menu-bar popover",
        title: "Menu-bar popover",
        description: "Each fan's live RPM, system load, temperatures, and mode switching.",
      },
      cooling: {
        alt: "FanBar cooling settings",
        title: "Cooling curves",
        description: "Each preset's temperature → RPM curve, yours to edit.",
      },
      menubar: {
        alt: "FanBar menu bar display settings",
        title: "Menu bar display",
        description:
          "Preview what the status item shows before you commit.",
      },
    },
  },
  howItWorks: {
    badge: "How it works",
    heading: "From install to manual control in three steps.",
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
    badge: "FAQ",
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
          "Yes — FanBar is free and open source under the GPL-3.0 license, with no account, subscription, or ads. Notarized builds are published on GitHub Releases, and the full source, privileged helper included, is public.",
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
        question: "Why is my MacBook fan so loud?",
        answer:
          "A loud fan means your Mac is moving heat, usually from an app or background task using a lot of CPU or GPU, a warm room, or blocked vents. Open Activity Monitor, sort by % CPU, and deal with whatever is at the top. A fan control app can smooth how the fans ramp up, but it can't make a busy chip produce less heat.",
        link: { href: "/blog/why-is-my-macbook-fan-so-loud", label: "Read the full troubleshooting guide" },
      },
      {
        question: "What happens if manual fan control fails or the app quits?",
        answer:
          "Targets are clamped to each fan's reported hardware range, and FanBar restores macOS automatic control when a preset expires, the app quits or loses its connection, or the control service fails. Manual settings never keep running silently in the background.",
      },
      {
        question: "Which languages does FanBar support?",
        answer:
          "English, Simplified Chinese, Traditional Chinese, Japanese, Russian, and French. Choose System or a specific language in Settings → General → Interface language, and the menu-bar popover, settings, onboarding, and status messages switch instantly without a restart.",
      },
    ],
  },
  finalCta: {
    badge: "Download",
    heading: "Give your fans a calmer job.",
    body: "Notarized builds for Apple Silicon, Intel, and Universal Macs. Free, open source, and honest about the trade-offs of manual control.",
    primaryCta: "Download the .dmg",
    secondaryCta: "View on GitHub",
    caption: "MACOS 11+ · APPLE SILICON & INTEL · DMG & HOMEBREW",
    latest: "Latest: FanBar {version}, released {date}",
    latestLink: "What's new",
  },
  footer: {
    copyright: "FanBar · GPL-3.0 License",
    github: "GitHub",
    releases: "Release notes",
  },
};

const zh: Dictionary = {
  meta: {
    title: "FanBar — 让 Mac 保持凉爽，噪音却降到最低",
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
    releases: "更新日志",
    compatibility: "兼容性",
    safety: "安全性",
    download: "下载",
  },
  a11y: {
    mainNav: "主导航",
    footerNav: "页脚导航",
    facts: "FanBar 数据",
    languageMenu: "语言",
  },
  hero: {
    badge: "原生 macOS 菜单栏",
    titleLead: "让 Mac 保持凉爽，",
    titleHighlight: "噪音却降到最低。",
    subtitle:
      "FanBar 在菜单栏实时读取 CPU、GPU、SSD 和电池温度——只有当 macOS 的自动曲线不够用时，才需要你手动介入风扇控制。",
    primaryCta: "下载 macOS 版",
    secondaryCta: "查看 GitHub 源码",
    compatibilityCta: "查看兼容性证据",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur 及以上版本" },
    { value: "6", label: "散热模式，从自动到极速" },
    { value: "GPL-3.0", label: "免费开源，无需账号，没有广告" },
    { value: "100%", label: "版本均经 Apple 公证" },
  ],
  highlights: {
    badge: "亮点",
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
          "macOS 14 及以上，可将 FanBar 添加到桌面，查看 RPM、转速与控制模式。",
      },
      live: {
        title: "实时可视化",
        description: "每个风扇先显示转速，转速条从 0 到最大值；温度曲线可看 10 分钟到 1 小时。",
      },
      resources: {
        title: "负载一目了然",
        description: "CPU、GPU、内存与磁盘集中在一个网格里，按程度着色并配文字说明。",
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
      log: {
        title: "CSV 日志",
        description: "每 2–60 秒把温度、风扇转速和控制模式记录到 CSV 文件。",
      },
      safe: {
        title: "默认安全",
        description: "转速始终限制在硬件范围内；发生异常时自动恢复系统控制。",
      },
      language: {
        title: "六种界面语言",
        description: "English、简体中文、繁體中文、日本語、Русский 与 Français——无需重启即可切换。",
      },
    },
  },
  trust: {
    badge: "值得信赖",
    heading: "只有你批准后，才会开放手动控制。",
    body: "FanBar 日常保持在 macOS 自身的自动管理之下，安全又安静。只有在你明确授权签名的特权服务后，才会开放手动风扇控制——首次使用时会说明原因。",
    points: [
      "FanBar.app → 特权 XPC → 签名 Helper（root）→ AppleSMC",
      "Helper 只能读取风扇数据、设置有限范围内的目标值——从不提供任意 SMC 写入",
      "预设可在 15 分钟、30 分钟或 1 小时后自动恢复「自动」模式",
      "每个版本都经过 Apple 公证；完整源码（含 Helper）公开在 GitHub",
    ],
    cta: "FanBar 安全吗？看看 Helper 到底能做什么",
  },
  screenshots: {
    badge: "界面",
    heading: "克制、原生的界面——不是仪表盘。",
    items: {
      popover: {
        alt: "FanBar 菜单栏面板",
        title: "菜单栏面板",
        description: "每个风扇的实时转速、系统负载、温度与模式切换。",
      },
      cooling: {
        alt: "FanBar 散热设置",
        title: "温控曲线",
        description: "每个预设的温度 → 转速曲线，可自由编辑。",
      },
      menubar: {
        alt: "FanBar 菜单栏显示设置",
        title: "菜单栏显示",
        description: "提交前预览状态栏的显示效果。",
      },
    },
  },
  howItWorks: {
    badge: "使用方式",
    heading: "从安装到手动控制，只需三步。",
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
    badge: "常见问题",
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
          "免费且开源，采用 GPL-3.0 许可，无需账号、订阅，也没有广告。已公证的安装包发布在 GitHub Releases，完整源码（包含特权 Helper）公开可查。",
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
        question: "手动控制失效或应用退出时会怎样？",
        answer:
          "目标转速始终被限制在每个风扇的硬件范围内；当预设到期、应用退出或连接中断、控制服务失败时，FanBar 会恢复 macOS 自动控制——手动设置不会在后台悄悄持续生效。",
      },
      {
        question: "FanBar 支持哪些语言？",
        answer:
          "英文、简体中文、繁体中文、日文、俄文与法文。在「设置 → 通用 → 界面语言」中选择跟随系统或指定语言，菜单栏面板、设置窗口、引导流程与状态提示都会即时切换，无需重启。",
      },
    ],
  },
  finalCta: {
    badge: "下载",
    heading: "让风扇的工作，从容一点。",
    body: "已公证的 Apple Silicon、Intel 与通用版安装包。免费开源，也坦诚说明手动控制的取舍。",
    primaryCta: "下载 .dmg",
    secondaryCta: "查看 GitHub",
    caption: "免费开源 · MACOS 11 及以上 · APPLE SILICON 与 INTEL",
    latest: "最新版本：FanBar {version}，发布于 {date}",
    latestLink: "查看更新内容",
  },
  footer: {
    copyright: "FanBar · GPL-3.0 许可",
    github: "GitHub",
    releases: "更新日志",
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
    releases: "Обновления",
    compatibility: "Совместимость",
    safety: "Безопасность",
    download: "Скачать",
  },
  a11y: {
    mainNav: "Основная навигация",
    footerNav: "Навигация в подвале",
    facts: "Факты о FanBar",
    languageMenu: "Язык",
  },
  hero: {
    badge: "Бесплатно · Открытый код · Нативно для macOS",
    titleLead: "Управление вентиляторами Mac —",
    titleHighlight: "бесплатно и открыто.",
    subtitle:
      "FanBar живёт в строке меню: показывает температуру и скорость вентиляторов, позволяет задать фиксированные обороты или кривую по температуре. Работает на macOS 11 и новее, на совместимых Mac с Apple Silicon и Intel.",
    primaryCta: "Скачать для macOS",
    secondaryCta: "Исходный код на GitHub",
    compatibilityCta: "Данные о совместимости (англ.)",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur и новее" },
    { value: "6", label: "Режимов охлаждения, от «Авто» до «Максимум»" },
    { value: "GPL-3.0", label: "Бесплатно и открыто, без учётной записи и рекламы" },
    { value: "100%", label: "Версий с нотаризацией Apple" },
  ],
  highlights: {
    badge: "Возможности",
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
        description: "В macOS 14 и новее: обороты, скорость и режим прямо на рабочем столе.",
      },
      live: {
        title: "Живой график",
        description: "Обороты каждого вентилятора на шкале от 0 до максимума; график температур — от 10 минут до часа.",
      },
      resources: {
        title: "Нагрузка одним взглядом",
        description: "CPU, GPU, память и диск в одной сетке; уровень показан цветом и словами.",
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
      log: {
        title: "Журнал CSV",
        description: "Температуры, обороты и режим каждые 2–60 секунд в файлы CSV.",
      },
      safe: {
        title: "Безопасно по умолчанию",
        description: "Обороты не выходят за пределы оборудования; при сбое управление возвращается macOS.",
      },
      language: {
        title: "Шесть языков интерфейса",
        description: "English, 简体中文, 繁體中文, 日本語, Русский и Français — переключение без перезапуска.",
      },
    },
  },
  trust: {
    badge: "Доверие",
    heading: "Ручное управление — только после вашего разрешения.",
    body: "В обычной работе вентиляторами управляет сама macOS. Ручное управление включается только после того, как вы явно разрешите подписанный вспомогательный компонент (helper) — при первом запуске FanBar объясняет, зачем он нужен.",
    points: [
      "FanBar.app → защищённый XPC → подписанный helper (root) → AppleSMC",
      "Helper только читает данные вентиляторов и задаёт обороты в допустимых пределах — никаких произвольных записей в SMC",
      "Пресеты могут сами вернуть режим «Авто» через 15 минут, 30 минут или час",
      "Каждая версия проходит нотаризацию Apple; исходный код, включая helper, открыт",
    ],
    cta: "Безопасен ли FanBar? Что именно может helper (англ.)",
  },
  screenshots: {
    badge: "Интерфейс",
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
    badge: "Как это работает",
    heading: "От установки до ручного управления — три шага.",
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
    badge: "Вопросы",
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
          "Да, FanBar бесплатен и распространяется под лицензией GPL-3.0 — без учётной записи, подписки и рекламы. Сборки с нотаризацией Apple публикуются на GitHub Releases, полный исходный код, включая helper, открыт.",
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
        question: "Что будет, если ручное управление даст сбой или приложение закроется?",
        answer:
          "Обороты всегда ограничены диапазоном, который сообщает каждый вентилятор, а FanBar возвращает автоматическое управление macOS, когда истекает пресет, приложение закрывается или теряет связь, либо служба управления даёт сбой. Ручные настройки не остаются работать незаметно в фоне.",
      },
      {
        question: "Есть ли русский интерфейс?",
        answer:
          "Да. FanBar доступен на русском, английском, упрощённом и традиционном китайском, японском и французском. Язык выбирается в «Настройки → Основные → Язык интерфейса» и меняется без перезапуска.",
      },
    ],
  },
  finalCta: {
    badge: "Скачать",
    heading: "Пусть вентиляторы работают спокойнее.",
    body: "Сборки с нотаризацией Apple для Apple Silicon, Intel и универсальные. Бесплатно, с открытым кодом и честно о компромиссах ручного управления.",
    primaryCta: "Скачать .dmg",
    secondaryCta: "Открыть GitHub",
    caption: "MACOS 11+ · APPLE SILICON И INTEL · DMG И HOMEBREW",
    latest: "Последняя версия: FanBar {version}, {date}",
    latestLink: "Что нового (англ.)",
    verify: {
      heading: "Проверьте, что у вас оригинал",
      body: "Скачивайте FanBar только с GitHub или через Homebrew. После установки выполните в Терминале:",
      command: "spctl -a -vv /Applications/FanBar.app",
      expected: "Оригинал покажет «Notarized Developer ID» и команду разработчика 64S5F787T9.",
    },
  },
  footer: {
    copyright: "FanBar · Лицензия GPL-3.0",
    github: "GitHub",
    releases: "История версий (англ.)",
  },
};

// Traditional Chinese, Japanese, and French live in ./locales.
export const dictionaries: Record<Locale, Dictionary> = { en, zh, "zh-tw": zhTw, ja, ru, fr };

export function getDictionary(locale: Locale): Dictionary {
  return dictionaries[locale] ?? dictionaries[defaultLocale];
}
