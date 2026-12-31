import type { Dictionary } from "../i18n";

// Japanese: home page only. Mode and menu names match the app's Japanese
// interface; pages that exist only in English say so.
export const ja: Dictionary = {
  meta: {
    title: "FanBar — 無料・オープンソースの Mac ファン制御",
    description:
      "FanBar は無料・オープンソースの Mac 用メニューバーアプリです。CPU、GPU、SSD、バッテリーの温度とファン回転数を確認し、回転数の固定や温度に応じたファンカーブを設定できます。",
    ogDescription:
      "メニューバーから使える無料・オープンソースの Mac ファン制御。リアルタイムの温度、回転数の固定、編集できる温度カーブ。",
    keywords: [
      "FanBar",
      "Mac ファン制御",
      "Mac ファン 回転数",
      "Mac 温度 確認",
      "メニューバー 温度",
      "MacBook ファン うるさい",
      "AppleSMC",
      "Macs Fan Control 代替",
    ],
  },
  nav: {
    highlights: "主な機能",
    screenshots: "スクリーンショット",
    howItWorks: "使い方",
    faq: "よくある質問",
    compare: "比較",
    guide: "ガイド",
    releases: "リリースノート",
    compatibility: "互換性",
    safety: "安全性",
    download: "ダウンロード",
    star: "Star",
  },
  a11y: {
    mainNav: "メインナビゲーション",
    footerNav: "フッターナビゲーション",
    facts: "FanBar の概要",
    featuredOnFazier: "Fazier で紹介されました",
    languageMenu: "言語",
    skipToContent: "本文へスキップ",
    pauseAnimation: "アニメーションを一時停止",
    playAnimation: "アニメーションを再生",
    starOnGitHub: "GitHub で FanBar に Star する",
  },
  hero: {
    badge: "無料 / オープンソース / ネイティブ macOS",
    titleLead: "温度は見える。",
    titleHighlight: "ファンは自在に。",
    subtitle:
      "FanBar は無料・オープンソースの Mac 用メニューバーアプリです。温度とファン回転数をリアルタイムで確認し、回転数を固定したり、温度に応じたファンカーブを作成したりできます。macOS 11 以降の対応する Apple シリコン搭載 Mac と Intel Mac で動作します。",
    primaryCta: "macOS 版をダウンロード",
    secondaryCta: "GitHub で見る",
    starCta: "GitHub で Star する",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur 以降" },
    { value: "6", label: "種類の冷却モード（自動〜最大）" },
    { value: "GPL-3.0", label: "無料・オープンソース、アカウントも広告もなし" },
    { value: "100%", label: "全リリースが Apple の公証済み" },
  ],
  testimonials: {
    heading: "Mac ユーザーの声。",
    note: "GitHub、Reddit、Bilibili、メールからの原文引用。",
  },
  highlights: {
    heading: "Mac のファンを理解し、思いどおりに整えるために。",
    items: {
      status: {
        title: "状態をひと目で確認",
        description: "メニューバーにアイコン、CPU 温度、平均回転数、またはその組み合わせを横並びや 2 段で表示。",
      },
      icons: {
        title: "6 種類のメニューバーアイコン",
        description: "ファンの回転に合わせてアイコンが回り、ファンが止まるとゆっくり停止します。",
      },
      widget: {
        title: "デスクトップウィジェット",
        description: "macOS 14 以降で、回転数、CPU 温度、制御モードをデスクトップに表示。更新はシステムが管理します。",
      },
      live: {
        title: "リアルタイムの可視化",
        description: "ファンごとの回転数と速度帯を 0 から最大値までのメーターで表示。温度グラフは直近 10 分間です。",
      },
      resources: {
        title: "負荷をひと目で",
        description: "CPU、GPU、メモリ、ディスクの状態を色と言葉で表示。ディスクは空き容量に基づいて判定します。",
      },
      modes: {
        title: "複数の冷却モード",
        description: "自動、目標回転数の固定、または静音・バランス・高性能・最大のプリセット。",
      },
      curves: {
        title: "スマートな温度カーブ",
        description: "プリセットごとに編集できるカーブで、温度をファンの出力に対応させます。",
      },
      source: {
        title: "温度ソースを選択",
        description: "カーブを CPU、GPU、SSD のいずれかで制御。センサーがない場合は安全に切り替わります。",
      },
      alerts: {
        title: "高温通知",
        description: "しきい値（60〜105°C）と通知音を選べます。高温時はワンクリックで最大冷却へ。",
      },
      automation: {
        title: "コマンドラインと Raycast",
        description:
          "fanbar CLI で、ターミナルやスクリプト、Raycast からプリセット切り替え・固定回転数・状態確認ができます。設定から導入できます。",
      },
      log: {
        title: "CSV ログ",
        description: "温度、ファン回転数、制御モードを 2〜60 秒ごとに CSV ファイルへ記録します。",
      },
      safe: {
        title: "安全が標準",
        description: "回転数をハードウェアの範囲内に制限。終了、切断、サービス障害時には自動制御への復帰を試みます。",
      },
      language: {
        title: "8 つの表示言語",
        description: "English、简体中文、繁體中文、日本語、Русский、Français、한국어、Deutsch を再起動なしで切り替えられます。",
      },
    },
  },
  trust: {
    heading: "手動制御は、あなたが許可したときだけ。",
    body: "ふだんは macOS 自身の自動制御のまま、安全で静かに使えます。手動のファン制御は、署名済みの特権ヘルパーをあなたが明示的に許可したあとにだけ有効になります。初回起動時に、なぜ必要なのかを説明します。",
    points: [
      "手動制御を有効にしなくても温度とファン回転数を確認できます",
      "ヘルパーはファンの読み取りと範囲内の目標値の設定だけを行い、任意の SMC 書き込みはしません",
      "プリセットは 15 分、30 分、1 時間後に自動で「自動」に戻せます",
      "すべてのリリースは Apple の公証済み。ヘルパーを含むソースコードはすべて公開されています",
    ],
    cta: "FanBar は安全？ヘルパーにできることを確認する（英語）",
  },
  screenshots: {
    heading: "落ち着いたネイティブのインターフェイス。ダッシュボードではありません。",
    items: {
      popover: {
        alt: "FanBar のメニューバーパネル",
        title: "メニューバーパネル",
        description: "ファンごとの回転数、システム負荷、温度、モード切り替え。",
      },
      cooling: {
        alt: "FanBar の冷却設定",
        title: "温度カーブ",
        description: "プリセットごとの温度 → 回転数カーブを自由に編集できます。",
      },
      menubar: {
        alt: "FanBar のメニューバー表示設定",
        title: "メニューバーの表示",
        description: "メニューバーに何を表示するか、適用前にプレビューできます。",
      },
    },
  },
  howItWorks: {
    heading: "インストールから手動制御まで、3 ステップ。",
    guideCta: "基本設定と使い方ガイドを見る",
    homebrew: {
      heading: "Homebrew を使う場合",
      description: "公式 tap を追加すると、Apple シリコンと Intel に対応する署名・公証済みのユニバーサル版をインストールできます。",
      note: "DMG 版をインストール済みの場合は、FanBar を終了し、既存の /Applications/FanBar.app をゴミ箱に移してから Homebrew でインストールしてください。",
    },
    steps: [
      {
        step: "01",
        title: "起動して確認",
        description: "FanBar を開くと、現在の温度とファン回転数がメニューバーに表示されます。",
      },
      {
        step: "02",
        title: "一度だけ許可",
        description: "初めてモードを切り替えるときに、macOS の許可を一度だけ行います。温度と回転数は許可なしでも見られます。",
      },
      {
        step: "03",
        title: "プリセットを選ぶ",
        description: "プリセットか固定回転数を選びます。いつでも「自動」に戻せます。",
      },
    ],
  },
  faq: {
    heading: "わかりやすい言葉でお答えします。",
    body: "対応環境、権限、ライセンス、そして手動のファン制御が実際に何をするのか。短く、宣伝抜きで。",
    items: [
      {
        question: "FanBar とは？",
        answer:
          "FanBar は無料・オープンソースの macOS 用メニューバーアプリです。CPU、GPU、SSD、バッテリーの温度をリアルタイムで表示し、必要なときにファン回転数を手動で設定できます。macOS 11 Big Sur 以降で、AppleSMC からファンのデータを読み取れる Apple シリコン搭載 Mac と Intel Mac に対応しています。ふだんの冷却は macOS の自動制御のままで、手動モードは任意でいつでも元に戻せます。",
      },
      {
        question: "無料ですか？アカウントは必要ですか？",
        answer:
          "無料で、ソースコードは GPL-3.0 ライセンスのオープンソースです。アカウント、サブスクリプション、広告はありません。公証済みビルドは GitHub Releases にあり、ヘルパーのソースも公開されています。FanBar の名称とアイコンはこのライセンスに含まれません。",
      },
      {
        question: "対応している Mac と macOS は？",
        answer:
          "macOS 11 Big Sur 以降で、AppleSMC からファンのデータを読み取れる Apple シリコン搭載 Mac と Intel Mac です。デスクトップウィジェットには macOS 14 以降が必要です。制御サービスは macOS 13 以降では SMAppService、macOS 11〜12 では launchd で登録されます。",
      },
      {
        question: "root 権限や特権ヘルパーのインストールは必要ですか？",
        answer:
          "手動でファンを制御する場合にだけ、あなたの許可のもとで必要になります。FanBar.app は特権 XPC を通じて署名済みの FanBarHelper とやり取りします。ヘルパーは root で動作しますが、任意の SMC 書き込みはできず、ファンの状態の読み取り、範囲内の目標値の設定、自動制御への復帰だけを行います。ファン制御を有効にしなければ、ヘルパーは使われません。",
      },
      {
        question: "どの温度と回転数を読み取れますか？",
        answer:
          "対応するすべての Mac で CPU と GPU の温度を、センサーがあれば SSD とバッテリーの温度も読み取ります。各ファンの現在の回転数とハードウェア上の最小・最大値も取得し、メニューバーにはアイコン、CPU 温度、平均回転数、またはその組み合わせを表示できます。CPU または GPU が設定した温度（60〜105°C、初期値 90°C）に達したときの通知も選べます。",
      },
      {
        question: "どんな冷却モードがありますか？",
        answer:
          "6 種類です。自動（macOS による制御）、目標回転数の固定、そして静音・バランス・高性能・最大の 4 つのプリセットカーブ。各プリセットには編集できる温度 → 回転数カーブがあり、メニューバーのパネルに表示できます。プリセットは 15 分、30 分、1 時間後に自動で「自動」に戻すこともできます。",
      },
      {
        question: "ターミナルやスクリプト、Raycast から操作できますか？",
        answer:
          "はい。FanBar 0.7.0 以降には fanbar コマンドラインツールが含まれています：fanbar status、fanbar preset set performance、fanbar mode fixed 3000、fanbar mode auto。--json で機械可読な出力、--hold で変更するまでモードを維持できます。設定 → 一般 → コマンドラインと自動化 からインストールでき、同じ場所でプリセット切り替えや温度表示ができる Raycast のスクリプトコマンドも設定できます。コマンドは FanBar アプリを通じて実行され、モードの切り替えには承認済みのファン制御サービスが必要です。",
      },
      {
        question: "手動制御に失敗したり、アプリが終了したりしたら？",
        answer:
          "目標回転数は各ファンが報告する範囲内に制限されます。プリセットの期限切れ、アプリの終了、接続の切断、サービス障害時には、FanBar は macOS の自動制御への復帰を試みます。",
      },
      {
        question: "どの言語に対応していますか？",
        answer:
          "英語、簡体字中国語、繁体字中国語、日本語、ロシア語、フランス語、韓国語、ドイツ語です。「設定 → 一般 → 表示言語」でシステムに合わせるか言語を指定でき、メニューバーパネル、設定、初回ガイド、状態メッセージが再起動なしですぐに切り替わります。",
      },
    ],
  },
  finalCta: {
    heading: "ファンを、もっと穏やかに。",
    body: "Apple シリコン、Intel、ユニバーサル向けの公証済みビルド。無料・オープンソースで、手動制御のトレードオフも隠しません。",
    primaryCta: ".dmg をダウンロード",
    secondaryCta: "GitHub で見る",
    caption: "MACOS 11 以降 / APPLE シリコンと INTEL / DMG と HOMEBREW",
    latest: "最新版：FanBar {version}（{date} 公開）",
    latestLink: "新機能（英語）",
    starCta: "役に立ったら、GitHub で Star してください",
  },
  footer: {
    copyright: "FanBar / GPL-3.0 ライセンス",
    github: "GitHub",
    releases: "リリースノート（英語）",
    contact: "お問い合わせ",
    feedback: "FanBar の不具合、ご感想、改善のご提案をお寄せください。",
    reportBug: "不具合を報告",
    donate: "FanBar を支援",
    donateWhy: "署名と更新を支える",
  },
  promo: {
    eyebrow: "同じ作者のもうひとつの Mac アプリ",
    name: "Framecho",
    tagline: "ネイティブ macOS 画面収録・スクリーンショット・動画編集アプリ。基本機能は透かしなしで無料。",
    cta: "Framecho を見る",
    toastLead: "FanBar をダウンロードしています",
    toastBody: "同じ作者のネイティブ Mac 画面収録・スクリーンショットアプリ「Framecho」もどうぞ。",
    toastCta: "Framecho を見る",
    dismiss: "閉じる",
  },
};
