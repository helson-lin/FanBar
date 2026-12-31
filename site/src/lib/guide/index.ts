import type { Locale } from "../i18n";
import { guidePath } from "../routes";
import { HTML_LANG, siteName, siteUrl } from "../seo";
import { de } from "./de";
import { en } from "./en";
import { fr } from "./fr";
import { ja } from "./ja";
import { ko } from "./ko";
import { ru } from "./ru";
import { guideVersion, sections, type Guide } from "./topics";
import { zh } from "./zh";
import { zhTw } from "./zh-tw";

export { guideVersion, sections, type Guide };

export const guides: Record<Locale, Guide> = {
  en,
  zh,
  "zh-tw": zhTw,
  ja,
  ru,
  fr,
  ko,
  de,
};

export interface GuidePageMeta {
  title: string;
  description: string;
  ogDescription: string;
  keywords: string[];
  breadcrumb: string;
  heading: string;
  versionNote: string;
  pathLabel: string;
  helpHeading: string;
  helpBody: string;
  reportLabel: string;
  emailLabel: string;
}

export const guideMeta: Record<Locale, GuidePageMeta> = {
  en: {
    title: "FanBar User Guide — Setup, Settings & Common Questions",
    description:
      "Step-by-step setup and troubleshooting guide for FanBar on macOS: launch at login, menu bar layout, cooling curves, auto-restore timers, alerts, CSV logs, and 0 RPM vs missing readings.",
    ogDescription:
      `Configure FanBar ${guideVersion} on macOS: launch at login, menu bar modules, presets, curves, auto-restore timers, alerts, CSV history, and troubleshooting.`,
    keywords: ["FanBar guide", "FanBar settings", "Mac fan control guide", "FanBar troubleshooting", "FanBar CSV log", "FanBar 0 RPM"],
    breadcrumb: "User Guide",
    heading: "FanBar user guide",
    versionNote: `Paths and labels verified against FanBar ${guideVersion}.`,
    pathLabel: "Path",
    helpHeading: "Still stuck?",
    helpBody: "Check your Mac’s compatibility details or send a diagnostic report with the target and measured speeds recorded separately.",
    reportLabel: "Open an issue",
    emailLabel: "Email feedback",
  },
  zh: {
    title: "FanBar 使用说明 — 常规配置与常见问题",
    description:
      "FanBar 常规配置与排查指南：登录启动、语言与温度单位、菜单栏与面板布局、控制服务授权、预设与曲线、自动恢复、高温提醒、CSV 记录及 0 RPM 区分。",
    ogDescription:
      `按 FanBar ${guideVersion} 实际设置路径整理的常见问题：从安装授权到曲线调速、自动恢复与读数排查。`,
    keywords: ["FanBar 使用说明", "FanBar 教程", "FanBar 设置", "Mac 风扇控制教程", "FanBar 常见问题", "FanBar 0 RPM"],
    breadcrumb: "使用说明",
    heading: "使用说明与常见配置",
    versionNote: `设置路径与界面文案核对自 FanBar ${guideVersion}。`,
    pathLabel: "设置路径",
    helpHeading: "仍未解决？",
    helpBody: "可先查看本机兼容性与安全说明，或反馈问题时分别附上目标转速、实际转速和当前系统版本。",
    reportLabel: "提交 Issue",
    emailLabel: "邮件反馈",
  },
  "zh-tw": {
    title: "FanBar 使用說明 — 常見設定與疑難排解",
    description:
      "FanBar 常見設定與疑難排解指南：登入啟動、語言與溫度單位、選單列與面板配置、控制服務授權、預設與曲線、自動恢復、高溫提醒、CSV 記錄及 0 RPM 差異。",
    ogDescription:
      `依據 FanBar ${guideVersion} 實際設定路徑整理的常見問題與操作步驟。`,
    keywords: ["FanBar 使用說明", "FanBar 設定", "Mac 風扇控制教學", "FanBar 疑難排解"],
    breadcrumb: "使用說明",
    heading: "使用說明與常見設定",
    versionNote: `設定路徑與介面文字核對自 FanBar ${guideVersion}。安全性與相容性頁面目前提供英文版。`,
    pathLabel: "設定路徑",
    helpHeading: "還是無法解決？",
    helpBody: "請先查看安全性與相容性說明（英文），回報問題時建議分別記下目標轉速與實際轉速。",
    reportLabel: "提交 Issue",
    emailLabel: "電子郵件回饋",
  },
  ja: {
    title: "FanBar ガイド — 基本設定とよくある質問",
    description:
      "FanBar の基本設定とトラブルシューティングガイド：ログイン起動、言語と温度単位、メニューバー配置、制御サービス承認、プリセットと曲線、自動復帰、高温通知、CSV 履歴、0 RPM の見方。",
    ogDescription:
      `FanBar ${guideVersion} の実際の設定パスに沿った操作ガイドとよくある質問。`,
    keywords: ["FanBar 使い方", "FanBar 設定", "Mac ファン制御 ガイド", "FanBar トラブルシューティング"],
    breadcrumb: "ガイド",
    heading: "使い方と基本設定ガイド",
    versionNote: `設定パスと表示名は FanBar ${guideVersion} に基づいています。安全性と互換性の詳細ページは英語です。`,
    pathLabel: "設定パス",
    helpHeading: "解決しない場合",
    helpBody: "安全性や互換性の詳細（英語）を確認のうえ、お問い合わせ時は目標回転数と実測回転数を分けて記載してください。",
    reportLabel: "Issue を開く",
    emailLabel: "メールで連絡",
  },
  ru: {
    title: "Руководство FanBar — настройка и частые вопросы",
    description:
      "Пошаговое руководство по FanBar для macOS: автозапуск, язык и единицы температуры, строка меню и панель, служба управления, пресеты и кривые, автовозврат, оповещения, CSV и 0 RPM.",
    ogDescription:
      `Ответы по настройке FanBar ${guideVersion} с точными путями в интерфейсе и советами по диагностике.`,
    keywords: ["FanBar руководство", "FanBar настройка", "управление вентиляторами Mac", "FanBar 0 RPM"],
    breadcrumb: "Руководство",
    heading: "Руководство по настройке FanBar",
    versionNote: `Пути и названия пунктов проверены по FanBar ${guideVersion}. Страницы безопасности и совместимости пока доступны на английском языке.`,
    pathLabel: "Путь",
    helpHeading: "Проблема не решилась?",
    helpBody: "Проверьте страницы безопасности и совместимости (на английском). При обращении укажите отдельно целевые и фактические обороты.",
    reportLabel: "Создать Issue",
    emailLabel: "Написать письмо",
  },
  fr: {
    title: "Guide FanBar — configuration et questions fréquentes",
    description:
      "Guide de configuration et de dépannage pour FanBar sur macOS : lancement à la connexion, langue et unités, barre des menus, service de contrôle, profils, courbes, alertes, historique CSV et 0 RPM.",
    ogDescription:
      `Les chemins de réglages vérifiés sur FanBar ${guideVersion} pour configurer et dépanner votre Mac sereinement.`,
    keywords: ["guide FanBar", "réglages FanBar", "contrôle ventilateur Mac", "dépannage FanBar"],
    breadcrumb: "Guide",
    heading: "Guide d’utilisation FanBar",
    versionNote: `Chemins et libellés vérifiés sur FanBar ${guideVersion}. Les pages Sécurité et Compatibilité sont actuellement en anglais.`,
    pathLabel: "Chemin",
    helpHeading: "Toujours bloqué ?",
    helpBody: "Consultez les pages Sécurité et Compatibilité (en anglais). Si vous nous contactez, notez séparément la vitesse cible et la vitesse mesurée.",
    reportLabel: "Ouvrir une issue",
    emailLabel: "Envoyer un e-mail",
  },
  de: {
    title: "FanBar-Handbuch – Einrichtung und häufige Fragen",
    description: "FanBar unter macOS einrichten: Menüleiste, Profile, Lüfterkurven, automatische Rückgabe, Temperaturwarnungen und CSV-Aufzeichnungen.",
    ogDescription: "Schritt für Schritt durch Einrichtung, Kühlprofile und Fehlerbehebung mit FanBar.",
    keywords: ["FanBar Handbuch", "FanBar Einstellungen", "Mac Lüftersteuerung", "FanBar Fehlerbehebung"],
    breadcrumb: "Handbuch",
    heading: "FanBar-Handbuch",
    versionNote: "Die deutschen Bezeichnungen beziehen sich auf FanBar 0.17.0.",
    pathLabel: "Einstellungspfad",
    helpHeading: "Noch Fragen?",
    helpBody: "Prüfen Sie die Angaben zur Kompatibilität Ihres Macs. Geben Sie bei Rückfragen die Ziel- und Ist-Drehzahl getrennt an.",
    reportLabel: "Problem auf GitHub melden",
    emailLabel: "Feedback per E-Mail",
  },
  ko: {
    title: "FanBar 사용 안내 — 기본 설정 및 자주 묻는 질문",
    description:
      "macOS용 FanBar 설정 및 문제 해결 안내: 로그인 시 실행, 언어와 온도 단위, 메뉴 막대와 패널, 제어 서비스 승인, 프리셋과 곡선, 자동 복귀, 고온 알림, CSV 기록, 0 RPM 구분.",
    ogDescription:
      `FanBar ${guideVersion}의 실제 설정 경로를 기준으로 정리한 기본 설정과 문제 해결 가이드입니다.`,
    keywords: ["FanBar 사용법", "FanBar 설정", "Mac 팬 제어 가이드", "FanBar 문제 해결"],
    breadcrumb: "사용 안내",
    heading: "사용 안내 및 기본 설정",
    versionNote: `설정 경로와 메뉴 이름은 FanBar ${guideVersion} 기준입니다. 안전성 및 호환성 상세 페이지는 영어로 제공됩니다.`,
    pathLabel: "설정 경로",
    helpHeading: "문제가 해결되지 않나요?",
    helpBody: "안전성 및 호환성 페이지(영어)를 먼저 확인하고, 문의할 때 목표 속도와 실제 속도를 따로 기록해 주세요.",
    reportLabel: "Issue 등록",
    emailLabel: "이메일 문의",
  },
};

export function guideUrl(locale: Locale): string {
  return `${siteUrl}${guidePath(locale)}`;
}

export function guideMarkdownUrl(locale: Locale): string {
  return `${siteUrl}${guidePath(locale)}.md`;
}

export function guideAlternates() {
  const entries = (Object.keys(guides) as Locale[]).map((locale) => ({
    lang: HTML_LANG[locale],
    href: guideUrl(locale),
  }));
  return [...entries, { lang: "x-default", href: guideUrl("en") }];
}

export function guideMarkdown(locale: Locale): string {
  const guide = guides[locale];
  const meta = guideMeta[locale];
  const lines: string[] = [
    `# ${meta.heading}`,
    "",
    `> ${guide.intro}`,
    "",
    meta.versionNote,
  ];
  for (const section of sections) {
    lines.push("", `## ${guide.headings[section.id]}`);
    for (const topic of section.topics) {
      const [question, path, answer] = guide.answers[topic];
      lines.push("", `### ${question}`, "", `**${meta.pathLabel}:** ${path}`, "", answer);
    }
  }
  return `${lines.join("\n")}\n`;
}

export function guideStructuredData(locale: Locale) {
  const guide = guides[locale];
  const meta = guideMeta[locale];
  const url = guideUrl(locale);
  const home = locale === "en" ? siteUrl : `${siteUrl}/${locale}`;
  const mainEntity = sections.flatMap((section) =>
    section.topics.map((topic) => {
      const [question, path, answer] = guide.answers[topic];
      return {
        "@type": "Question",
        name: question,
        acceptedAnswer: {
          "@type": "Answer",
          text: `${meta.pathLabel}: ${path}. ${answer}`,
        },
      };
    }),
  );

  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "@id": `${url}#webpage`,
        url,
        name: meta.title,
        description: meta.description,
        inLanguage: HTML_LANG[locale],
        isPartOf: { "@id": `${siteUrl}/#website` },
        about: { "@id": `${siteUrl}/#app` },
      },
      {
        "@type": "BreadcrumbList",
        itemListElement: [
          { "@type": "ListItem", position: 1, name: siteName, item: home },
          { "@type": "ListItem", position: 2, name: meta.breadcrumb, item: url },
        ],
      },
      {
        "@type": "FAQPage",
        "@id": `${url}#faq`,
        inLanguage: HTML_LANG[locale],
        isPartOf: { "@id": `${url}#webpage` },
        mainEntity,
      },
    ],
  };
}
