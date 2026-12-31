import type { Dictionary } from "../i18n";

export const ko: Dictionary = {
  meta: {
    title: "FanBar — 무료 오픈 소스 Mac 팬 제어 앱",
    description:
      "Mac 메뉴 막대에서 CPU, GPU, SSD, 배터리 온도와 팬 속도를 확인하세요. FanBar는 RPM을 고정하거나 온도에 따라 팬 속도를 조절할 수 있는 무료 오픈 소스 앱입니다.",
    ogDescription:
      "Mac 메뉴 막대에서 온도와 팬 속도를 실시간으로 확인하고, RPM을 고정하거나 나만의 팬 곡선을 만들어 보세요.",
    keywords: ["FanBar", "Mac 팬 제어", "맥북 팬 속도 조절", "맥북 발열", "Mac 온도 확인", "메뉴 막대 온도", "AppleSMC", "Macs Fan Control 대안"],
  },
  nav: {
    highlights: "주요 기능",
    screenshots: "스크린샷",
    howItWorks: "사용법",
    faq: "자주 묻는 질문",
    compare: "비교(영어)",
    guide: "사용 안내",
    releases: "릴리스 노트(영어)",
    compatibility: "호환성(영어)",
    safety: "안전성(영어)",
    download: "다운로드",
    star: "별표",
  },
  a11y: {
    mainNav: "주요 메뉴",
    footerNav: "하단 메뉴",
    facts: "FanBar 한눈에 보기",
    featuredOnFazier: "Fazier 추천 앱",
    languageMenu: "언어",
    skipToContent: "본문으로 건너뛰기",
    pauseAnimation: "애니메이션 일시 정지",
    playAnimation: "애니메이션 재생",
    starOnGitHub: "GitHub에서 FanBar에 별표 추가",
  },
  hero: {
    badge: "무료 / 오픈 소스 / macOS 네이티브",
    titleLead: "온도는 한눈에.",
    titleHighlight: "팬 속도는 내 손에.",
    subtitle:
      "FanBar는 Mac 메뉴 막대에서 온도와 팬 속도를 실시간으로 보여 주는 무료 오픈 소스 앱입니다. RPM을 고정하거나 온도에 따라 팬 속도가 바뀌도록 곡선을 설정하세요. macOS 11 이상을 실행하는 호환 Apple Silicon 및 Intel Mac에서 사용할 수 있습니다.",
    primaryCta: "macOS용 다운로드",
    secondaryCta: "GitHub에서 보기",
    starCta: "GitHub에서 FanBar에 별표 추가",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur 이상" },
    { value: "6", label: "자동부터 최대 냉각까지 6가지 모드" },
    { value: "GPL-3.0", label: "계정과 광고가 없는 무료 오픈 소스" },
    { value: "100%", label: "전체 릴리스 Apple 공증 완료" },
  ],
  testimonials: {
    heading: "Mac 사용자들의 이야기",
    note: "GitHub, Reddit, Bilibili와 이메일로 받은 후기를 원문 그대로 소개합니다.",
  },
  highlights: {
    heading: "Mac의 온도를 확인하고 팬 속도를 조절하세요.",
    items: {
      status: {
        title: "메뉴 막대에서 바로 확인",
        description: "아이콘, CPU 온도, 평균 팬 속도 중 원하는 항목을 골라 한 줄이나 두 줄로 표시하세요.",
      },
      icons: {
        title: "여섯 가지 메뉴 막대 아이콘",
        description: "팬 속도에 맞춰 아이콘이 회전하고, 팬이 멈추면 아이콘도 서서히 멈춥니다.",
      },
      widget: {
        title: "데스크탑 위젯",
        description: "macOS 14 이상에서는 팬 속도, CPU 온도, 제어 모드를 데스크탑에서 확인할 수 있습니다. 업데이트 주기는 macOS가 관리합니다.",
      },
      live: {
        title: "실시간 온도와 팬 속도",
        description: "팬마다 현재 RPM과 속도 구간을 0부터 최대 속도까지 눈금으로 표시합니다. 그래프에서 최근 10분간의 온도 변화도 확인하세요.",
      },
      resources: {
        title: "시스템 부하 한눈에 보기",
        description: "CPU, GPU, 메모리, 디스크 상태를 색상과 텍스트로 표시합니다. 디스크 상태는 남은 공간을 기준으로 판단합니다.",
      },
      modes: {
        title: "상황에 맞는 냉각 모드",
        description: "macOS에 맡기거나 RPM을 고정하세요. 저소음, 균형, 성능, 최대 냉각 중에서 프리셋을 선택할 수도 있습니다.",
      },
      curves: {
        title: "나만의 팬 곡선",
        description: "온도에 따라 팬이 얼마나 빠르게 돌지 프리셋별로 곡선을 편집해 설정하세요.",
      },
      source: {
        title: "기준 온도 선택",
        description: "CPU, GPU 또는 SSD 온도를 기준으로 팬을 제어하세요. 선택한 센서를 읽을 수 없을 때는 다른 온도 소스로 전환합니다.",
      },
      alerts: {
        title: "고온 알림",
        description: "알림을 받을 온도(60~105°C)와 알림음을 선택하세요. 과열 시 클릭 한 번으로 최대 냉각으로 전환할 수 있습니다.",
      },
      automation: {
        title: "명령줄 및 Raycast",
        description: "설정에서 fanbar 명령줄 도구를 설치하세요. 터미널, 스크립트, Raycast에서 프리셋을 바꾸고 RPM을 고정하거나 상태를 확인할 수 있습니다.",
      },
      log: {
        title: "CSV 기록",
        description: "온도, 팬 속도, 제어 모드를 2~60초 간격으로 CSV 파일에 저장합니다.",
      },
      safe: {
        title: "하드웨어 범위 내에서 제어",
        description: "팬마다 허용된 속도 범위를 지킵니다. 앱 종료, 연결 끊김, 제어 서비스 오류 시 macOS 자동 제어로 복귀를 시도합니다.",
      },
      language: {
        title: "8개 언어 지원",
        description: "한국어, 영어, 중국어 간체와 번체, 일본어, 러시아어, 프랑스어, 독일어로 앱을 재시작하지 않고 전환할 수 있습니다.",
      },
    },
  },
  trust: {
    heading: "직접 승인해야만 팬을 수동으로 제어할 수 있습니다.",
    body: "기본적으로 macOS가 냉각을 관리합니다. 수동 제어는 서명된 보조 프로그램을 사용자가 승인한 뒤에만 활성화됩니다. 처음 실행할 때 이 권한이 필요한 이유를 안내합니다.",
    points: [
      "수동 제어를 켜지 않아도 온도와 팬 속도를 확인할 수 있습니다.",
      "보조 프로그램은 팬 상태를 읽고 허용 범위 내에서 목표 속도를 설정합니다. 임의의 SMC 값은 쓸 수 없습니다.",
      "프리셋 사용 후 15분, 30분 또는 1시간 뒤에 자동 모드로 돌아가도록 설정할 수 있습니다.",
      "모든 릴리스는 Apple 공증을 받았으며 보조 프로그램을 포함한 전체 소스 코드가 공개되어 있습니다.",
    ],
    cta: "보조 프로그램의 권한과 제한 사항 보기(영어)",
  },
  screenshots: {
    heading: "Mac에 익숙한 인터페이스",
    items: {
      popover: {
        alt: "팬 속도와 시스템 사용량을 보여 주는 FanBar 메뉴 막대 패널",
        title: "메뉴 막대 패널",
        description: "팬별 RPM, 시스템 부하, 온도를 확인하고 냉각 모드를 바꿀 수 있습니다.",
      },
      cooling: {
        alt: "냉각 프리셋과 온도별 팬 곡선을 편집하는 FanBar 설정",
        title: "온도별 팬 곡선",
        description: "각 프리셋에서 온도에 따른 팬 속도를 직접 설정하세요.",
      },
      menubar: {
        alt: "아이콘과 표시 항목을 미리 볼 수 있는 FanBar 메뉴 막대 설정",
        title: "메뉴 막대 설정",
        description: "메뉴 막대에 표시할 항목을 선택하고 적용 전에 미리 확인하세요.",
      },
    },
  },
  howItWorks: {
    heading: "세 단계로 시작하는 팬 제어",
    guideCta: "설정 및 사용 안내 보기",
    homebrew: {
      heading: "Homebrew로 설치하기",
      description: "공식 탭을 추가하면 Apple Silicon과 Intel Mac에서 모두 작동하는 서명 및 공증된 유니버설 버전을 설치할 수 있습니다.",
      note: "이미 DMG로 설치했다면 FanBar를 종료하고 /Applications/FanBar.app을 휴지통으로 옮긴 뒤 Homebrew로 설치하세요.",
    },
    steps: [
      { step: "01", title: "앱 실행하기", description: "FanBar를 열면 메뉴 막대에서 현재 온도와 팬 속도를 확인할 수 있습니다." },
      { step: "02", title: "제어 서비스 승인하기", description: "처음 냉각 모드를 바꿀 때 macOS에서 한 번만 승인하세요. 온도와 팬 속도만 확인한다면 승인이 필요 없습니다." },
      { step: "03", title: "프리셋 선택하기", description: "프리셋을 선택하거나 RPM을 고정하세요. 언제든지 자동 모드로 돌아갈 수 있습니다." },
    ],
  },
  faq: {
    heading: "자주 묻는 질문",
    body: "지원 기기, 권한, 라이선스와 수동 팬 제어에 관해 알아보세요.",
    items: [
      {
        question: "FanBar는 어떤 앱인가요?",
        answer: "FanBar는 macOS 메뉴 막대에서 CPU, GPU, SSD, 배터리 온도와 팬 속도를 확인할 수 있는 무료 오픈 소스 앱입니다. 기본적으로 macOS가 냉각을 관리합니다. 필요할 때 팬 속도를 직접 설정하고 언제든 자동 모드로 돌아갈 수 있습니다.",
      },
      {
        question: "무료인가요? 계정이 필요한가요?",
        answer: "무료이며 계정, 구독, 광고가 없습니다. Apple 공증을 받은 앱은 GitHub Releases에서 받을 수 있습니다. 보조 프로그램을 포함한 소스 코드는 GPL-3.0으로 공개되어 있습니다. FanBar 이름과 아이콘에는 이 라이선스가 적용되지 않습니다.",
      },
      {
        question: "어떤 Mac과 macOS 버전을 지원하나요?",
        answer: "macOS 11 Big Sur 이상을 실행하고 AppleSMC를 통해 팬 데이터를 읽을 수 있는 Apple Silicon 및 Intel Mac을 지원합니다. 데스크탑 위젯에는 macOS 14 이상이 필요합니다. 제어 서비스는 macOS 13 이상에서는 SMAppService로, macOS 11과 12에서는 launchd로 등록합니다.",
      },
      {
        question: "루트 권한이나 보조 프로그램이 필요한가요?",
        answer: "팬을 수동으로 제어할 때만 필요합니다. 사용자가 승인하면 FanBar.app이 권한이 필요한 XPC 연결을 통해 서명된 FanBarHelper와 통신합니다. 보조 프로그램은 루트 권한으로 실행되지만 팬 상태 읽기, 허용 범위 내 목표 속도 설정, 자동 제어 복원만 수행합니다. 임의의 SMC 값은 쓸 수 없습니다.",
      },
      {
        question: "어떤 온도와 팬 속도를 확인할 수 있나요?",
        answer: "CPU와 GPU 온도를 표시하고, 센서가 있으면 SSD와 배터리 온도도 표시합니다. 팬마다 현재 RPM과 하드웨어의 최소·최대 속도를 확인할 수 있습니다. CPU나 GPU가 설정한 온도에 도달하면 알림을 받을 수도 있습니다. 기본값은 90°C이며 60~105°C 사이에서 조정할 수 있습니다.",
      },
      {
        question: "어떤 냉각 모드가 있나요?",
        answer: "macOS에 제어를 맡기는 자동 모드, 목표 RPM을 유지하는 고정 모드, 저소음·균형·성능·최대 냉각 프리셋까지 총 6가지입니다. 프리셋마다 팬 곡선을 편집하고 메뉴 막대 패널에 고정할 수 있습니다. 15분, 30분 또는 1시간 뒤에 자동 모드로 복귀하도록 설정할 수도 있습니다.",
      },
      {
        question: "터미널이나 스크립트, Raycast에서도 제어할 수 있나요?",
        answer: "네. FanBar 0.7.0부터 fanbar 명령줄 도구가 포함됩니다. 설정 → 일반 → 명령줄 및 자동화에서 도구와 Raycast 스크립트 명령을 설정하세요. fanbar status로 상태를 확인하고, fanbar preset set performance로 성능 모드를 선택하거나 fanbar mode fixed 3000으로 속도를 고정할 수 있습니다. fanbar mode auto는 자동 제어로 돌아갑니다. --json은 JSON으로 결과를 출력하며 --hold는 직접 변경할 때까지 모드를 유지합니다. 명령은 FanBar 앱을 통해 실행되며 모드를 바꾸려면 제어 서비스 승인이 필요합니다.",
      },
      {
        question: "수동 제어에 실패하거나 앱이 종료되면 어떻게 되나요?",
        answer: "목표 RPM은 각 팬이 보고한 하드웨어 범위로 제한됩니다. 프리셋 사용 시간이 끝나거나 앱이 종료되거나 연결이 끊기거나 보조 프로그램에 오류가 발생하면 FanBar는 macOS 자동 제어로 복귀를 시도합니다.",
      },
      {
        question: "어떤 언어를 지원하나요?",
        answer: "한국어, 영어, 중국어 간체와 번체, 일본어, 러시아어, 프랑스어, 독일어를 지원합니다. 설정 → 일반 → 인터페이스 언어에서 시스템 언어를 따르거나 원하는 언어를 선택하세요. 앱을 재시작하지 않아도 메뉴 막대 패널, 설정, 시작 안내와 상태 메시지에 바로 적용됩니다.",
      },
    ],
  },
  finalCta: {
    heading: "내 Mac에 맞는 팬 속도를 찾아보세요.",
    body: "Apple Silicon용, Intel용 또는 유니버설 버전을 선택하세요. 모두 무료이며 Apple 공증을 받았습니다.",
    primaryCta: ".dmg 다운로드",
    secondaryCta: "GitHub에서 보기",
    caption: "macOS 11 이상 / Apple Silicon 및 Intel / DMG 및 Homebrew",
    latest: "최신 버전 FanBar {version} · {date} 출시",
    latestLink: "새로운 기능(영어)",
    starCta: "FanBar가 유용하다면 GitHub에서 별표를 눌러 주세요",
  },
  footer: {
    copyright: "FanBar / GPL-3.0 라이선스",
    github: "GitHub",
    releases: "릴리스 노트(영어)",
    contact: "문의하기",
    feedback: "FanBar에 대한 질문이나 제안, 사용 중 겪은 문제를 알려 주세요.",
    reportBug: "버그 신고",
    donate: "FanBar 후원하기",
    donateWhy: "앱 서명과 업데이트 비용 지원",
  },
  promo: {
    eyebrow: "같은 개발자가 만든 또 다른 Mac 앱",
    name: "Framecho",
    tagline: "macOS용 화면 녹화, 스크린샷 및 동영상 편집 앱입니다. 기본 기능은 워터마크 없이 무료로 사용할 수 있습니다.",
    cta: "Framecho 살펴보기",
    toastLead: "FanBar 다운로드가 시작되었습니다",
    toastBody: "같은 개발자가 만든 Mac용 화면 녹화 및 스크린샷 앱 Framecho도 살펴보세요.",
    toastCta: "Framecho 보기",
    dismiss: "닫기",
  },
};
