import type { Locale } from "./i18n";

export interface Testimonial {
  id: string;
  quote: string;
  lang: "en" | "zh-Hans";
  author: string;
  source: string;
  date: string;
  href?: string;
}

interface RawTestimonial {
  id: string;
  quote: string;
  lang: "en" | "zh-Hans";
  author: string | Record<Locale, string>;
  source: string | Record<Locale, string>;
  date: string;
  href?: string;
}

const rawTestimonials: RawTestimonial[] = [
  {
    id: "chris",
    quote: "THE ultimate Mac fan control app",
    lang: "en",
    author: "Chris",
    source: {
      en: "Feedback email",
      zh: "反馈邮件",
      "zh-tw": "回饋郵件",
      ja: "メールフィードバック",
      ru: "Письмо с отзывом",
      fr: "E-mail de retour",
      ko: "이메일 피드백",
      de: "Feedback per E-Mail",
    },
    date: "2026-12-14",
  },
  {
    id: "darthgigi",
    quote: "I'm switching from Macs Fan Control to FanBar",
    lang: "en",
    author: "DarthGigi",
    source: "GitHub #240",
    date: "2026-12-19",
    href: "https://github.com/helson-lin/FanBar/issues/240",
  },
  {
    id: "nintendoreporters",
    quote: "May be the best fan app I have seen",
    lang: "en",
    author: "NintendoReporters",
    source: "Reddit r/MacOS",
    date: "2026-11-14",
  },
  {
    id: "derpyjoystick",
    quote:
      "Thank you again for the amazing app and rolling in my past suggestions to keep making it better!",
    lang: "en",
    author: "derpyjoystick",
    source: "GitHub #194",
    date: "2026-11-24",
    href: "https://github.com/helson-lin/FanBar/issues/194",
  },
  {
    id: "aeromac",
    quote: "the widest compatibility of the newer apps",
    lang: "en",
    author: "AeroMac",
    source: {
      en: "10-app comparison",
      zh: "10 款风扇应用横评",
      "zh-tw": "10 款風扇應用評比",
      ja: "10 アプリ比較",
      ru: "Сравнение 10 приложений",
      fr: "Comparatif de 10 apps",
      ko: "앱 10종 비교",
      de: "Vergleich von 10 Apps",
    },
    date: "2026-12-17",
    href: "https://aeromac.app/compare/mac-fan-control-apps-compared",
  },
  {
    id: "digitalefx",
    quote: "Thank you for FanBar!",
    lang: "en",
    author: "Digital-EFX",
    source: "GitHub #201",
    date: "2026-12-01",
    href: "https://github.com/helson-lin/FanBar/issues/201",
  },
  {
    id: "bilibili",
    quote: "论界面功能和美观程度算是目前最好的一个",
    lang: "zh-Hans",
    author: {
      en: "Bilibili user",
      zh: "B 站用户",
      "zh-tw": "Bilibili 用戶",
      ja: "Bilibili ユーザー",
      ru: "Пользователь Bilibili",
      fr: "Utilisateur Bilibili",
      ko: "Bilibili 사용자",
      de: "Bilibili-Nutzer",
    },
    source: {
      en: "Bilibili comment",
      zh: "B 站视频评论",
      "zh-tw": "Bilibili 影片留言",
      ja: "Bilibili コメント",
      ru: "Комментарий Bilibili",
      fr: "Commentaire Bilibili",
      ko: "Bilibili 댓글",
      de: "Bilibili-Kommentar",
    },
    date: "2026-10-07",
  },
  {
    id: "userNote",
    quote: "谢谢你，FanBar 很好用",
    lang: "zh-Hans",
    author: {
      en: "Mac user",
      zh: "用户留言",
      "zh-tw": "用戶留言",
      ja: "Mac ユーザー",
      ru: "Пользователь Mac",
      fr: "Utilisateur Mac",
      ko: "Mac 사용자",
      de: "Mac-Nutzer",
    },
    source: {
      en: "User feedback",
      zh: "社区反馈",
      "zh-tw": "社群回饋",
      ja: "ユーザーフィードバック",
      ru: "Отзыв пользователя",
      fr: "Retour utilisateur",
      ko: "사용자 의견",
      de: "Nutzerfeedback",
    },
    date: "2026-11-07",
  },
  {
    id: "bundleNote",
    quote: "吊打市面上一些收费工具",
    lang: "zh-Hans",
    author: {
      en: "Mac user",
      zh: "用户留言",
      "zh-tw": "用戶留言",
      ja: "Mac ユーザー",
      ru: "Пользователь Mac",
      fr: "Utilisateur Mac",
      ko: "Mac 사용자",
      de: "Mac-Nutzer",
    },
    source: {
      en: "On FanBar + Framecho",
      zh: "评 FanBar + Framecho",
      "zh-tw": "評 FanBar + Framecho",
      ja: "FanBar + Framecho について",
      ru: "О FanBar + Framecho",
      fr: "À propos de FanBar + Framecho",
      ko: "FanBar와 Framecho 사용 후기",
      de: "Über FanBar und Framecho",
    },
    date: "2026-11-07",
  },
];

const zhOrder = [
  "bilibili",
  "chris",
  "bundleNote",
  "darthgigi",
  "userNote",
  "nintendoreporters",
  "derpyjoystick",
  "aeromac",
  "digitalefx",
];

const defaultOrder = [
  "chris",
  "darthgigi",
  "nintendoreporters",
  "derpyjoystick",
  "aeromac",
  "bilibili",
  "digitalefx",
  "userNote",
  "bundleNote",
];

const byId = new Map(rawTestimonials.map((item) => [item.id, item]));

export function getTestimonials(locale: Locale): Testimonial[] {
  const order = locale === "zh" || locale === "zh-tw" ? zhOrder : defaultOrder;
  return order.flatMap((id) => {
    const item = byId.get(id);
    if (!item) return [];
    return [
      {
        id: item.id,
        quote: item.quote,
        lang: item.lang,
        author: typeof item.author === "string" ? item.author : item.author[locale],
        source: typeof item.source === "string" ? item.source : item.source[locale],
        date: item.date,
        ...(item.href ? { href: item.href } : {}),
      },
    ];
  });
}
