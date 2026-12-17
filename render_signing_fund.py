#!/usr/bin/env python3
"""Render the Apple Developer signing certificate donation JSON and localized SVGs."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import datetime
import html
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

LANGUAGES = ("en", "zh-CN", "zh-TW", "ja", "ko", "fr", "ru")
THEMES = ("light", "dark")

FONT_STACK = (
    "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', "
    "'PingFang SC', 'PingFang TC', 'Hiragino Sans', 'Apple SD Gothic Neo', "
    "Helvetica, Arial, sans-serif"
)
MONO_FONT_STACK = (
    "ui-monospace, 'SFMono-Regular', Menlo, Monaco, Consolas, monospace"
)

LOCALE_STRINGS = {
    "en": {
        "title": "Apple Developer Signing Certificate",
        "annual": "$99 / yr",
        "renewal": "Next renewal ({start}\u2013{end})",
        "col1": "Certificate valid until",
        "col2": "Covered by donations",
        "col3": "Updated",
    },
    "zh-CN": {
        "title": "Apple Developer 签名证书",
        "annual": "$99 / 年",
        "renewal": "下一年度续费进度（{start}\u2013{end}）",
        "col1": "当前证书有效至",
        "col2": "捐赠覆盖时长",
        "col3": "更新日期",
    },
    "zh-TW": {
        "title": "Apple Developer 簽署憑證",
        "annual": "$99 / 年",
        "renewal": "下一年度續費進度（{start}\u2013{end}）",
        "col1": "目前憑證有效至",
        "col2": "捐款涵蓋時長",
        "col3": "更新日期",
    },
    "ja": {
        "title": "Apple Developer 署名証明書",
        "annual": "$99 / 年",
        "renewal": "次回更新の進捗（{start}\u2013{end}）",
        "col1": "現在の証明書の有効期限",
        "col2": "寄付によるカバー期間",
        "col3": "更新日",
    },
    "ko": {
        "title": "Apple Developer 서명 인증서",
        "annual": "$99 / 년",
        "renewal": "다음 갱신 진행률 ({start}\u2013{end})",
        "col1": "현재 인증서 만료일",
        "col2": "후원으로 충당된 기간",
        "col3": "업데이트",
    },
    "fr": {
        "title": "Certificat de signature Apple Developer",
        "annual": "99 $ / an",
        "renewal": "Prochain renouvellement ({start}\u2013{end})",
        "col1": "Certificat valide jusqu’au",
        "col2": "Couvert par les dons",
        "col3": "Mis à jour",
    },
    "ru": {
        "title": "Сертификат подписи Apple Developer",
        "annual": "$99 / год",
        "renewal": "Продление на {start}\u2013{end}",
        "col1": "Сертификат действует до",
        "col2": "Покрыто пожертвованиями",
        "col3": "Обновлено",
    },
}

THEMES_PALETTE = {
    "light": {
        "card_fill": "#ffffff",
        "border": "#d0d7de",
        "title": "#1f2328",
        "secondary": "#59636e",
        "muted": "#656d76",
        "pill_bg": "#f6f8fa",
        "pill_border": "#d8dee4",
        "track_bg": "#eaeef2",
        "divider": "#e5e8ec",
        "accent_blue": "#007AFF",
        "accent_green": "#28CD41",
    },
    "dark": {
        "card_fill": "#161b22",
        "border": "#30363d",
        "title": "#e6edf3",
        "secondary": "#8b949e",
        "muted": "#7d8590",
        "pill_bg": "#21262d",
        "pill_border": "#30363d",
        "track_bg": "#262c36",
        "divider": "#2a313c",
        "accent_blue": "#0A84FF",
        "accent_green": "#30D158",
    },
}


@dataclass(frozen=True)
class FundMetrics:
    annual_cost_usd: float
    received_usd: float
    expires_on: str
    updated_on: str
    full_years: int
    cycle_usd: float
    cycle_ratio: float
    cycle_pct: int
    start_year: int
    end_year: int
    funded_through: str


def add_years_iso(iso_date: str, years: int) -> str:
    parsed = datetime.date.fromisoformat(iso_date)
    target_year = parsed.year + years
    try:
        shifted = parsed.replace(year=target_year)
    except ValueError:
        # Clamp Feb 29 to Feb 28 on non-leap target years.
        shifted = datetime.date(target_year, 2, 28)
    return shifted.isoformat()


def compute_metrics(data: dict) -> FundMetrics:
    annual_cost = float(data["annualCostUsd"])
    received = float(data["receivedUsd"])
    if annual_cost <= 0:
        raise ValueError("annualCostUsd must be positive")
    if received < 0:
        raise ValueError("receivedUsd must be non-negative")

    expires_on = datetime.date.fromisoformat(data["certificateExpiresOn"]).isoformat()
    updated_on = datetime.date.fromisoformat(data["updatedOn"]).isoformat()

    # Quantize to cents to avoid binary float artifacts around exact multiples.
    received_cents = round(received * 100)
    annual_cents = round(annual_cost * 100)
    full_years = int(received_cents // annual_cents)
    cycle_usd = round((received_cents - full_years * annual_cents) / 100.0, 2)
    cycle_ratio = min(max(cycle_usd / annual_cost, 0.0), 1.0)
    cycle_pct = round(cycle_ratio * 100)

    exp_year = int(expires_on[:4])
    start_year = exp_year + full_years
    end_year = start_year + 1
    funded_through = add_years_iso(expires_on, full_years)

    return FundMetrics(
        annual_cost_usd=annual_cost,
        received_usd=received,
        expires_on=expires_on,
        updated_on=updated_on,
        full_years=full_years,
        cycle_usd=cycle_usd,
        cycle_ratio=cycle_ratio,
        cycle_pct=cycle_pct,
        start_year=start_year,
        end_year=end_year,
        funded_through=funded_through,
    )


def format_usd(value: float, lang: str = "en") -> str:
    if abs(value - round(value)) < 1e-9:
        num = f"{int(round(value))}"
    else:
        num = f"{value:.2f}"
    if lang == "fr":
        return f"{num} $"
    return f"${num}"


def _ru_year_word(years: int) -> str:
    mod100 = years % 100
    mod10 = years % 10
    if 11 <= mod100 <= 14:
        return "лет"
    if mod10 == 1:
        return "год"
    if 2 <= mod10 <= 4:
        return "года"
    return "лет"


def format_duration(metrics: FundMetrics, lang: str) -> str:
    received = metrics.received_usd
    annual = metrics.annual_cost_usd
    total_days = round((received / annual) * 365)

    if received <= 0:
        return {
            "en": "0 days",
            "zh-CN": "0 天",
            "zh-TW": "0 天",
            "ja": "0 日",
            "ko": "0일",
            "fr": "0 jour",
            "ru": "0 дн.",
        }[lang]

    if total_days < 30:
        return {
            "en": "~1 day" if total_days == 1 else f"~{total_days} days",
            "zh-CN": f"约 {total_days} 天",
            "zh-TW": f"約 {total_days} 天",
            "ja": f"約 {total_days} 日",
            "ko": f"약 {total_days}일",
            "fr": "~1 jour" if total_days == 1 else f"~{total_days} jours",
            "ru": f"~{total_days} дн.",
        }[lang]

    if metrics.full_years == 0:
        months = round((received / annual) * 12, 1)
        m_str = f"{months:.1f}".rstrip("0").rstrip(".")
        return {
            "en": "~1 month" if m_str == "1" else f"~{m_str} months",
            "zh-CN": f"约 {m_str} 个月",
            "zh-TW": f"約 {m_str} 個月",
            "ja": f"約 {m_str} か月",
            "ko": f"약 {m_str}개월",
            "fr": f"~{m_str} mois",
            "ru": f"~{m_str} мес.",
        }[lang]

    dur_years = metrics.full_years
    rem_months = round((metrics.cycle_usd / annual) * 12)
    if rem_months == 12:
        dur_years += 1
        rem_months = 0
    funded_through = add_years_iso(metrics.expires_on, dur_years)

    if lang == "en":
        y_str = "1 yr" if dur_years == 1 else f"{dur_years} yrs"
        if rem_months > 0:
            return f"{y_str} {rem_months} mo (to {funded_through})"
        return f"{y_str} (to {funded_through})"
    if lang == "zh-CN":
        if rem_months > 0:
            return f"{dur_years} 年 {rem_months} 个月（至 {funded_through}）"
        return f"{dur_years} 年（至 {funded_through}）"
    if lang == "zh-TW":
        if rem_months > 0:
            return f"{dur_years} 年 {rem_months} 個月（至 {funded_through}）"
        return f"{dur_years} 年（至 {funded_through}）"
    if lang == "ja":
        if rem_months > 0:
            return f"{dur_years} 年 {rem_months} か月（{funded_through} まで）"
        return f"{dur_years} 年（{funded_through} まで）"
    if lang == "ko":
        if rem_months > 0:
            return f"{dur_years}년 {rem_months}개월 ({funded_through}까지)"
        return f"{dur_years}년 ({funded_through}까지)"
    if lang == "fr":
        y_str = "1 an" if dur_years == 1 else f"{dur_years} ans"
        if rem_months > 0:
            return f"{y_str} {rem_months} mois (jusqu’au {funded_through})"
        return f"{y_str} (jusqu’au {funded_through})"
    if lang == "ru":
        if rem_months > 0:
            return f"{dur_years} г. {rem_months} мес. (до {funded_through})"
        return f"{dur_years} {_ru_year_word(dur_years)} (до {funded_through})"
    raise ValueError(f"Unsupported language: {lang}")


def build_endpoint_badge(metrics: FundMetrics) -> dict:
    if metrics.full_years == 0:
        cycle_s = format_usd(metrics.cycle_usd, "en")
        annual_s = format_usd(metrics.annual_cost_usd, "en")
        message = f"{cycle_s}/{annual_s} · valid to {metrics.expires_on}"
        color = "0A84FF"
    else:
        if abs(metrics.cycle_usd) < 1e-9:
            message = f"+{metrics.full_years}y · funded to {metrics.funded_through}"
        else:
            cycle_s = format_usd(metrics.cycle_usd, "en")
            annual_s = format_usd(metrics.annual_cost_usd, "en")
            message = (
                f"+{metrics.full_years}y + {cycle_s}/{annual_s} · "
                f"to {metrics.funded_through}"
            )
        color = "34C759"
    return {
        "schemaVersion": 1,
        "label": "Apple signing",
        "message": message,
        "color": color,
    }


def render_svg(metrics: FundMetrics, lang: str, theme: str) -> str:
    strings = LOCALE_STRINGS[lang]
    palette = THEMES_PALETTE[theme]
    accent = palette["accent_green"] if metrics.full_years >= 1 else palette["accent_blue"]

    title_text = strings["title"]
    annual_text = strings["annual"]
    renewal_text = strings["renewal"].format(
        start=metrics.start_year,
        end=metrics.end_year,
    )
    cycle_s = format_usd(metrics.cycle_usd, lang)
    annual_s = format_usd(metrics.annual_cost_usd, lang)
    if metrics.full_years >= 1:
        headline_text = f"+{metrics.full_years}y · {cycle_s} / {annual_s} ({metrics.cycle_pct}%)"
    else:
        headline_text = f"{cycle_s} / {annual_s} ({metrics.cycle_pct}%)"

    col1_label = strings["col1"]
    col1_value = metrics.expires_on
    col2_label = strings["col2"]
    col2_value = format_duration(metrics, lang)
    col3_label = strings["col3"]
    col3_value = metrics.updated_on

    track_width = 632
    fill_width = 0
    if metrics.cycle_usd > 0:
        fill_width = max(8, round(track_width * metrics.cycle_ratio))

    fill_rect = ""
    if fill_width > 0:
        fill_rect = (
            f'  <rect x="24" y="75" width="{fill_width}" height="10" rx="5" '
            f'fill="{accent}"/>\n'
        )

    accessible_title = (
        f"{title_text}: {headline_text}, {col1_label} {col1_value}, "
        f"{col2_label} {col2_value}"
    )

    e = html.escape
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="680" height="152" '
        'viewBox="0 0 680 152" role="img" '
        f'aria-label="{e(accessible_title, quote=True)}">\n'
        f"  <title>{e(accessible_title)}</title>\n"
        '  <rect x="0.5" y="0.5" width="679" height="151" rx="12" '
        f'fill="{palette["card_fill"]}" stroke="{palette["border"]}"/>\n'
        '  <g transform="translate(24, 21)">\n'
        '    <path d="M9 1.2L2.4 3.9V8.5C2.4 12.6 5.2 16.3 9 17.3C12.8 16.3 '
        '15.6 12.6 15.6 8.5V3.9L9 1.2Z" '
        f'fill="{accent}" fill-opacity="0.14" stroke="{accent}" '
        'stroke-width="1.4" stroke-linejoin="round"/>\n'
        '    <path d="M6.3 9.2L8.1 11L11.9 7.1" fill="none" '
        f'stroke="{accent}" stroke-width="1.6" stroke-linecap="round" '
        'stroke-linejoin="round"/>\n'
        "  </g>\n"
        f'  <text x="50" y="35" fill="{palette["title"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="15" '
        f'font-weight="600">{e(title_text)}</text>\n'
        '  <rect x="570" y="18" width="86" height="24" rx="12" '
        f'fill="{palette["pill_bg"]}" stroke="{palette["pill_border"]}"/>\n'
        f'  <text x="613" y="34" text-anchor="middle" fill="{palette["secondary"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="12" '
        f'font-weight="500">{e(annual_text)}</text>\n'
        f'  <text x="24" y="64" fill="{palette["secondary"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="12" '
        f'font-weight="500">{e(renewal_text)}</text>\n'
        f'  <text x="656" y="64" text-anchor="end" fill="{palette["title"]}" '
        f'font-family="{e(MONO_FONT_STACK, quote=True)}" font-size="13" '
        f'font-weight="600">{e(headline_text)}</text>\n'
        f'  <rect x="24" y="75" width="{track_width}" height="10" rx="5" '
        f'fill="{palette["track_bg"]}"/>\n'
        f"{fill_rect}"
        f'  <line x1="24" y1="100" x2="656" y2="100" stroke="{palette["divider"]}" '
        'stroke-width="1"/>\n'
        f'  <text x="24" y="117" fill="{palette["muted"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="11" '
        f'font-weight="500">{e(col1_label)}</text>\n'
        f'  <text x="24" y="136" fill="{palette["title"]}" '
        f'font-family="{e(MONO_FONT_STACK, quote=True)}" font-size="14" '
        f'font-weight="600">{e(col1_value)}</text>\n'
        f'  <text x="276" y="117" fill="{palette["muted"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="11" '
        f'font-weight="500">{e(col2_label)}</text>\n'
        f'  <text x="276" y="136" fill="{palette["title"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="14" '
        f'font-weight="600">{e(col2_value)}</text>\n'
        f'  <text x="656" y="117" text-anchor="end" fill="{palette["muted"]}" '
        f'font-family="{e(FONT_STACK, quote=True)}" font-size="11" '
        f'font-weight="500">{e(col3_label)}</text>\n'
        f'  <text x="656" y="136" text-anchor="end" fill="{palette["title"]}" '
        f'font-family="{e(MONO_FONT_STACK, quote=True)}" font-size="14" '
        f'font-weight="600">{e(col3_value)}</text>\n'
        "</svg>\n"
    )


def write_outputs(data: dict, out_dir: Path) -> list[Path]:
    metrics = compute_metrics(data)
    out_dir.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []

    badge_path = out_dir / "signing-fund.json"
    badge_path.write_text(
        json.dumps(build_endpoint_badge(metrics), indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    written.append(badge_path)

    for lang in LANGUAGES:
        for theme in THEMES:
            svg_path = out_dir / f"signing-fund-{lang}-{theme}.svg"
            svg_path.write_text(render_svg(metrics, lang, theme), encoding="utf-8")
            written.append(svg_path)
    return written


class SigningFundSelfTest(unittest.TestCase):
    def _sample(self, received: float, expires: str = "2027-06-28") -> dict:
        return {
            "currency": "USD",
            "annualCostUsd": 99,
            "receivedUsd": received,
            "certificateExpiresOn": expires,
            "updatedOn": "2026-12-17",
            "donationUrl": "https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1",
        }

    def test_zero_dollars(self) -> None:
        m = compute_metrics(self._sample(0))
        self.assertEqual(m.full_years, 0)
        self.assertEqual(m.cycle_usd, 0)
        self.assertEqual(m.cycle_pct, 0)
        self.assertEqual(format_duration(m, "en"), "0 days")
        self.assertEqual(format_duration(m, "zh-CN"), "0 天")
        badge = build_endpoint_badge(m)
        self.assertEqual(badge["message"], "$0/$99 · valid to 2027-06-28")
        self.assertEqual(badge["color"], "0A84FF")
        svg = render_svg(m, "en", "light")
        ET.fromstring(svg)
        self.assertNotIn('width="8" height="10"', svg)

    def test_three_dollars(self) -> None:
        m = compute_metrics(self._sample(3))
        self.assertEqual(m.full_years, 0)
        self.assertEqual(m.cycle_usd, 3)
        self.assertEqual(m.cycle_pct, 3)
        self.assertEqual((m.start_year, m.end_year), (2027, 2028))
        self.assertEqual(format_duration(m, "en"), "~11 days")
        self.assertEqual(format_duration(m, "zh-CN"), "约 11 天")
        self.assertEqual(format_duration(m, "zh-TW"), "約 11 天")
        self.assertEqual(format_duration(m, "ja"), "約 11 日")
        self.assertEqual(format_duration(m, "ko"), "약 11일")
        self.assertEqual(format_duration(m, "fr"), "~11 jours")
        self.assertEqual(format_duration(m, "ru"), "~11 дн.")
        badge = build_endpoint_badge(m)
        self.assertEqual(
            badge,
            {
                "schemaVersion": 1,
                "label": "Apple signing",
                "message": "$3/$99 · valid to 2027-06-28",
                "color": "0A84FF",
            },
        )

    def test_thirty_three_dollars(self) -> None:
        m = compute_metrics(self._sample(33))
        self.assertEqual(m.full_years, 0)
        self.assertEqual(m.cycle_pct, 33)
        self.assertEqual(format_duration(m, "en"), "~4 months")
        self.assertEqual(format_duration(m, "zh-CN"), "约 4 个月")
        self.assertEqual(format_duration(m, "ja"), "約 4 か月")

    def test_ninety_nine_dollars_rollover(self) -> None:
        m = compute_metrics(self._sample(99))
        self.assertEqual(m.full_years, 1)
        self.assertEqual(m.cycle_usd, 0)
        self.assertEqual((m.start_year, m.end_year), (2028, 2029))
        self.assertEqual(m.funded_through, "2028-06-28")
        self.assertEqual(format_duration(m, "en"), "1 yr (to 2028-06-28)")
        self.assertEqual(format_duration(m, "zh-CN"), "1 年（至 2028-06-28）")
        badge = build_endpoint_badge(m)
        self.assertEqual(badge["message"], "+1y · funded to 2028-06-28")
        self.assertEqual(badge["color"], "34C759")

    def test_one_and_half_years(self) -> None:
        m = compute_metrics(self._sample(148.50))
        self.assertEqual(m.full_years, 1)
        self.assertEqual(m.cycle_usd, 49.5)
        self.assertEqual(m.cycle_pct, 50)
        self.assertEqual(format_duration(m, "en"), "1 yr 6 mo (to 2028-06-28)")
        self.assertEqual(format_duration(m, "fr"), "1 an 6 mois (jusqu’au 2028-06-28)")
        badge = build_endpoint_badge(m)
        self.assertEqual(badge["message"], "+1y + $49.50/$99 · to 2028-06-28")
        self.assertEqual(badge["color"], "34C759")

    def test_two_hundred_fifty_dollars_and_leap_date(self) -> None:
        m = compute_metrics(self._sample(250, expires="2028-02-29"))
        self.assertEqual(m.full_years, 2)
        self.assertEqual(m.cycle_usd, 52)
        self.assertEqual(m.funded_through, "2030-02-28")
        self.assertEqual(format_duration(m, "en"), "2 yrs 6 mo (to 2030-02-28)")
        self.assertEqual(format_duration(m, "ru"), "2 г. 6 мес. (до 2030-02-28)")

    def test_all_svgs_and_json_render_valid_in_tempdir(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            written = write_outputs(self._sample(3), Path(tmp))
            self.assertEqual(len(written), 1 + len(LANGUAGES) * len(THEMES))
            badge = json.loads((Path(tmp) / "signing-fund.json").read_text(encoding="utf-8"))
            self.assertEqual(badge["schemaVersion"], 1)
            for lang in LANGUAGES:
                for theme in THEMES:
                    svg_text = (
                        Path(tmp) / f"signing-fund-{lang}-{theme}.svg"
                    ).read_text(encoding="utf-8")
                    root = ET.fromstring(svg_text)
                    self.assertTrue(root.tag.endswith("svg"))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=Path("signing-fund-data.json"))
    parser.add_argument("--received", type=float, default=None)
    parser.add_argument("--expires", type=str, default=None)
    parser.add_argument("--updated", type=str, default=None)
    parser.add_argument("--out-dir", type=Path, default=Path("."))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(SigningFundSelfTest)
        result = unittest.TextTestRunner(verbosity=2).run(suite)
        raise SystemExit(0 if result.wasSuccessful() else 1)

    data = json.loads(args.data.read_text(encoding="utf-8"))
    modified = False
    if args.received is not None:
        if args.received < 0:
            raise SystemExit("--received must be non-negative")
        data["receivedUsd"] = (
            int(round(args.received))
            if abs(args.received - round(args.received)) < 1e-9
            else round(args.received, 2)
        )
        if args.updated is None:
            data["updatedOn"] = datetime.date.today().isoformat()
        modified = True
    if args.expires is not None:
        data["certificateExpiresOn"] = datetime.date.fromisoformat(args.expires).isoformat()
        modified = True
    if args.updated is not None:
        data["updatedOn"] = datetime.date.fromisoformat(args.updated).isoformat()
        modified = True

    if modified:
        args.data.write_text(
            json.dumps(data, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
        )

    written = write_outputs(data, args.out_dir)
    print(f"Generated {len(written)} artifacts in {args.out_dir}")


if __name__ == "__main__":
    main()
