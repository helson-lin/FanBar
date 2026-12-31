<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banners/fanbar-readme-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/banners/fanbar-readme-banner-light.png">
  <img src="docs/banners/fanbar-readme-banner-light.png" alt="FanBar — free, open-source native macOS fan control" width="100%">
</picture>

# FanBar — Free, Open-Source Mac Fan Control

> A free, open-source Mac fan control app for the menu bar. Monitor temperatures and fan speeds, set a fixed RPM, or create temperature-based fan curves.

<p align="center">
  <a href="README.md"><strong>English</strong></a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.fr.md">Français</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  <a href="https://getfanbar.com/?utm_source=github&utm_medium=referral&utm_campaign=readme"><strong>getfanbar.com</strong></a> ·
  <a href="https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme">Is FanBar safe?</a> ·
  <a href="https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme">FanBar vs Macs Fan Control</a>
</p>

<p align="center">
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases/latest">
    <img src="https://img.shields.io/github/v/release/helson-lin/FanBar?color=brightgreen" alt="release">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/github/downloads/helson-lin/FanBar/total?color=blue" alt="downloads">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fdmg-downloads.json" alt="DMG downloads" title="Cumulative DMG downloads across all releases, including updates; refreshed daily.">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/stargazers">
    <img src="https://img.shields.io/github/stars/helson-lin/FanBar?color=yellow" alt="stars">
  </a><!--
  --><a href="#-apple-signing-certificate-fund">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fsigning-fund.json" alt="Apple signing fund" title="Apple Developer signing certificate ($99/year) renewal progress; synced from the badges branch.">
  </a>
</p>

<p align="center">
  <a href="#-video-demo">Video demo</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-highlights">Highlights</a> •
  <a href="#️-download">Download</a> •
  <a href="#-usage">Usage</a> •
  <a href="#️-build-and-run">Build</a> •
  <a href="#️-architecture">Architecture</a> •
  <a href="#-continuous-integration-and-releases">Releases</a> •
  <a href="#-report-an-issue">Issues</a> •
  <a href="#-apple-signing-certificate-fund">Support</a>
</p>

</div>

FanBar supports macOS 11 Big Sur and later on compatible Apple Silicon and Intel Macs that expose readable AppleSMC fan data. It keeps everyday use safe and quiet with macOS automatic management, while making manual control available only after the signed control service is approved.

## 🎬 Video demo

https://github.com/user-attachments/assets/53fa39f1-c930-4860-9f5a-2cc6f0530faf

11-second demo — real fan controls, preset switching, and temperature-based curve editing in the English interface. [Download the MP4](docs/videos/fanbar-demo-en.mp4?raw=true).

## FanBar at a glance

FanBar is a free, open-source native macOS menu-bar app for monitoring CPU/GPU/SSD/battery temperatures and fan RPM. It keeps normal cooling under macOS automatic management, then offers bounded manual control only after you explicitly approve the signed helper.

- **Supported Macs:** macOS 11 Big Sur or later on Apple Silicon and Intel Macs that expose readable AppleSMC fan data.
- **Cooling modes:** Automatic, fixed target RPM, Silent, Balanced, Performance, and Extreme; each preset has an editable temperature-to-RPM curve.
- **Safety boundary:** targets stay within each fan's reported hardware range, and FanBar attempts to restore Automatic when a preset expires, the app quits, the connection is lost, or the helper fails. See [exactly what the root helper can and cannot do](https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Compared with Macs Fan Control:** read the [source-backed comparison](https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Download:** use the [latest notarized GitHub Release](https://github.com/helson-lin/FanBar/releases/latest); no account, subscription, or advertising is required.
- **Compatibility evidence:** check the [source-linked device matrix](https://getfanbar.com/compatibility?utm_source=github&utm_medium=referral&utm_campaign=readme) for what has actually been observed on specific Macs.

The official site publishes a concise [llms.txt](https://getfanbar.com/llms.txt?utm_source=github&utm_medium=referral&utm_campaign=readme) for answer engines and agents that need authoritative product facts.


## 📸 Screenshots

English interface in light and dark appearance. Switch to Simplified Chinese, Traditional Chinese, Japanese, Russian, French, Korean, or German from **Settings → General → Interface language** without restarting.

<table>
  <tr>
    <th>Light</th>
    <th>Dark</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-light-en.png" alt="FanBar English menu-bar popover (Light)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dark-en.png" alt="FanBar English menu-bar popover (Dark)" width="100%"></td>
  </tr>
</table>

On a Mac with two fans, each fan gets its own speed, status and range side by side. This capture is from a MacBook Pro (M2 Max) running Balanced.

<table>
  <tr>
    <th>Light</th>
    <th>Dark</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-light-en.png" alt="FanBar English menu-bar popover on a two-fan MacBook Pro (Light)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-dark-en.png" alt="FanBar English menu-bar popover on a two-fan MacBook Pro (Dark)" width="100%"></td>
  </tr>
</table>

Cooling gives each panel preset its own editable temperature→RPM curve.

<table>
  <tr>
    <th>Light</th>
    <th>Dark</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-cooling-light-en.png" alt="FanBar English cooling settings (Light)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-cooling-dark-en.png" alt="FanBar English cooling settings (Dark)" width="100%"></td>
  </tr>
</table>

Appearance chooses the menu bar icon and what the status item shows, previewed live in a simulated menu bar.

<table>
  <tr>
    <th>Light</th>
    <th>Dark</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-appearance-light-en.png" alt="FanBar English appearance settings (Light)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-appearance-dark-en.png" alt="FanBar English appearance settings (Dark)" width="100%"></td>
  </tr>
</table>

General includes local device compatibility checks, control-service status, automatic restore, notifications, language, login, updates, and command-line and Raycast setup. Log records temperatures and fan speeds to CSV. Longer settings panes scroll.

<table>
  <tr>
    <th>Light</th>
    <th>Dark</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-general-light-en.png" alt="FanBar English general settings (Light)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-general-dark-en.png" alt="FanBar English general settings (Dark)" width="100%"></td>
  </tr>
</table>

## ✨ Highlights

- **At-a-glance status** — Show the menu-bar icon, CPU temperature, average fan RPM, or both — side by side or stacked to save menu bar width.
- **Menu bar icons** — Choose Swirl, Ringed, Bold, Propeller, Fan, Guard, Outline, or None to hide the glyph and show only the reading. The drawn icons are optically matched to system icons, and the hub turns solid while FanBar controls the fans. A drawn icon spins with the fans and coasts to a stop when they halt; turn this off in **Settings → Appearance** to keep it still and save a little CPU.
- **Desktop widget** — On macOS 14 or later, add FanBar to the desktop to see average RPM, per-fan speeds, CPU temperature, and control mode. WidgetKit refreshes are system-scheduled and are not second-by-second.
- **Live visualization** — Each fan leads with its RPM and speed band on a 0-to-max meter. A compact grid shows CPU, GPU, memory, and disk load, colored green, orange, or red by level, with disk judged by free space. Monitor CPU/GPU temperatures plus SSD and battery temperatures when the Mac exposes them, with a rolling ten-minute chart.
- **Multiple cooling modes** — Restore macOS automatic control, set a target RPM, or choose the Silent, Balanced, Performance, or Extreme panel preset.
- **Smart temperature curves** — Each panel preset has its own editable curve that smoothly adjusts fan output from chip temperature.
- **Selectable temperature source** — Use CPU, GPU, or SSD temperature for curve control; unavailable sensors trigger the existing safe fallback.
- **High-temperature notifications** — Opt in to macOS notifications when CPU or GPU reaches a threshold you set (60–105°C / 140–221°F, 90°C / 194°F by default); each sustained high-temperature episode alerts once and re-arms after cooling down. Pick an alert sound that plays even when notification sounds are off or a Focus is on. While hot, the panel offers a one-click switch to maximum cooling.
- **Command line and Raycast** — The `fanbar` command-line tool reads status and temperatures, switches presets, sets a fixed RPM, or hands the fans back to macOS from Terminal or scripts, with `--json` output for automation. Install it from **Settings → General → Command Line & Automation**, where you can also set up Raycast Script Commands.
- **CSV log** — Record CPU, GPU, SSD, and battery temperatures, fan speeds, and the control mode every 2–60 seconds to CSV files in `~/Library/Application Support/FanBar/Logs`, starting a new file on launch, at midnight, or never.
- **Safe fallback** — Targets are clamped to each fan's reported hardware range. On quit, disconnect, or service failure, FanBar attempts to restore macOS automatic control.
- **Native authorization flow** — First-run guidance explains why the control service is needed and opens the correct macOS settings page.
- **Eight languages** — English, 简体中文, 繁體中文 (generic or Taiwan), 日本語, Русский, Français, 한국어, and Deutsch, or follow the system language.
- **Temperature unit (°C / °F)** — Follow macOS System Settings automatically or choose Celsius or Fahrenheit in **Settings → General**, applied live across the menu bar, panel, charts, curve editor, alerts, widget, and CLI.

## ⬇️ Download

The latest notarized build is on the [GitHub Releases](https://github.com/helson-lin/FanBar/releases/latest) page:

| Chip | File |
|:--|:--|
| Apple Silicon | `FanBar-<version>-arm64.dmg` |
| Intel | `FanBar-<version>-x86_64.dmg` |
| Universal (Sparkle updates on Intel use this) | `FanBar-<version>.dmg` |

### Install with Homebrew

With [Homebrew](https://brew.sh) installed, run:

```sh
brew install --cask fanbar
```

The cask installs the signed, notarized universal app for Apple Silicon and Intel
into `/Applications`. Launch FanBar and approve its control service to enable fan
control. If you already installed FanBar manually, quit it and move the existing
`/Applications/FanBar.app` to the Trash before installing through Homebrew.

FanBar can update itself through Sparkle. To upgrade explicitly with Homebrew:

```sh
brew update
brew upgrade --cask fanbar
```

To uninstall, quit FanBar first, then run:

```sh
brew uninstall --cask fanbar
```

Add `--zap` to also remove saved preferences and caches. Homebrew may request an
administrator password to unload the fan-control service.

### Requirements

- macOS 11 Big Sur or later
- A Mac that exposes fan data through AppleSMC
- Xcode 26 and Swift 6 for local builds

> [!WARNING]
> AppleSMC is an undocumented hardware interface. Lowering fan speed can increase temperature; sustained high speed can increase noise, power use, and mechanical wear. Use manual control only when you understand the trade-offs, and prefer Automatic or Smart cooling for normal use.

## 🚀 Usage

1. Launch FanBar and read the current temperature and fan speeds from the menu bar.
2. To control fans, choose **Enable fan control** and follow the macOS authorization prompt.
3. Choose a panel preset or fixed RPM from the popover. Use **Automatic** at any time to return control to macOS.

Fixed RPM and panel presets can restore macOS control after 15 minutes, 30 minutes, or one hour.

On macOS 14 or later, open the Notification Center widget editor and add **FanBar**. The widget displays the latest snapshot published by the main app; WidgetKit controls refresh timing, so use the menu-bar popover when you need second-level telemetry.

### Command line and Raycast

Install `fanbar` from **Settings → General → Command Line & Automation → Command-line tool → Install…**. It links `/usr/local/bin/fanbar` to the tool inside the app, so it updates with FanBar.

```sh
fanbar status                  # mode, preset, fans, temperatures
fanbar preset set performance
fanbar mode fixed 3000 --hold  # keep it until you change it
fanbar mode auto               # hand the fans back to macOS
```

If FanBar cannot confirm who controls the fans, `status` and `temps` exit with code 1. Check the panel or retry with `fanbar mode auto`.

Without `--hold`, macOS control comes back after the restore timer set in Settings. Add `--json` for machine-readable output. If FanBar isn't running, the command opens it in the background; switching modes needs the approved control service.

For Raycast, install the [FanBar extension](https://www.raycast.com/JarinHe/fanbar) from the Raycast Store. It switches presets (custom ones included), sets a fixed RPM, returns to Automatic, shows fan status, and can keep the CPU temperature in the menu bar. It needs the `fanbar` tool above.

To use Script Commands instead (no extension), click **Set Up in Raycast…** in the same section, then add the script folder once in Raycast (Settings → Extensions → **+** → Add Script Directory). You get commands to switch presets, set a fixed RPM, return to Automatic, and see CPU, GPU, and SSD temperatures in root search.

Full reference: [docs/cli.md](docs/cli.md).

### Change the interface language

Open **Settings → General → Interface language** and choose:

- **System** — follow the Mac's current language (Simplified or Traditional Chinese, Japanese, Russian, French, Korean, German, otherwise English)
- **English**
- **简体中文**
- **繁體中文** — generic Traditional Chinese (character forms only)
- **繁體中文（台灣）** — Traditional Chinese with Taiwan terms; the system option picks it for zh-Hant unless the region is Hong Kong or Macau
- **日本語**
- **Русский**
- **Français**
- **한국어**
- **Deutsch**

The setting is shared by the menu-bar popover, settings window, onboarding flow, status messages, helper errors, and the desktop widget.

## 📊 Usage statistics

FanBar checks for updates through `update.getfanbar.com`, which forwards to the GitHub appcast and counts update checks anonymously. By default it only counts checks per day by app version. If you opt in (off by default, asked once), FanBar also sends once a week your install week, Mac model, macOS major version, chip architecture, and the country Cloudflare infers from the request. It never stores your IP address, a device ID, a serial number, or the names of your apps, and groups smaller than 5 are never published; the aggregate numbers are shown at [getfanbar.com/stats](https://getfanbar.com/stats). You can switch this off in Settings, under automatic updates, and turning off automatic update checks stops the automatic counting. Details: [PRIVACY.md](services/update/PRIVACY.md).

## 🤝 Community

[Contributing](CONTRIBUTING.md) · [Code of Conduct](CODE_OF_CONDUCT.md) · [Support](SUPPORT.md) · [Security policy](SECURITY.md)

Please report suspected vulnerabilities through the private channel in the security policy. Bug reports, feature requests, and usage questions use the public issue forms below.

## 🐛 Report an issue

Before submitting, search [existing issues](https://github.com/helson-lin/FanBar/issues). Then [choose an issue form](https://github.com/helson-lin/FanBar/issues/new/choose) for a bug, feature request, or usage question. Bug reports should include the FanBar version, macOS version, Mac model, and steps to reproduce. Please remove personal information from screenshots and logs.

## 🛠️ Build and run

Clone the repository, then build a local app bundle:

```sh
zsh scripts/generate-icons.sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
open dist/FanBar.app
```

`FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=-` creates a verification-only ad-hoc package. Its privileged helper cannot authenticate, so use a real signing identity for fan-control testing or distribution. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup and validation.

### Create a local DMG

```sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/build-dmg.sh
```

The default output is `dist/FanBar-<version>.dmg`. To build a specific architecture:

```sh
FANBAR_ARCHS=arm64 FANBAR_APP_OUTPUT=dist/FanBar-arm64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-arm64.dmg zsh scripts/build-dmg.sh dist/FanBar-arm64.app

FANBAR_ARCHS=x86_64 FANBAR_APP_OUTPUT=dist/FanBar-x86_64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-x86_64.dmg zsh scripts/build-dmg.sh dist/FanBar-x86_64.app
```

Verify a DMG's signature, architecture, and installation structure with:

```sh
zsh scripts/test-dmg.sh dist/FanBar-0.6.3.dmg
```

## 🏗️ Architecture

FanBar separates the UI from privileged writes:

```text
FanBar.app → privileged XPC → FanBarHelper (root) → AppleSMC
```

The helper does not expose arbitrary SMC writes. It only supports reading fans, setting a bounded target/preset/fraction, and restoring automatic control. macOS 13 and later use `SMAppService`; macOS 11–12 use a compatible launchd registration path.

## 📦 Continuous integration and releases

Pull requests must pass lint, format, zero-warning build, tests and diff
coverage; see [docs/code-quality.md](docs/code-quality.md).

FanBar uses Sparkle 2 for online updates. The stable feed is the `appcast.xml`
asset in the latest GitHub Release. Every update must pass Developer ID,
notarization, and FanBar's independent EdDSA signature verification.

Store Apple notarization credentials once on the release Mac:

```sh
xcrun notarytool store-credentials FanBar-notary \
  --apple-id "your Apple ID" \
  --team-id "64S5F787T9"
```

After committing an updated `CFBundleShortVersionString` and increasing
`CFBundleVersion` on `main`, publish locally with:

```sh
gh auth login -h github.com
FANBAR_NOTARY_PROFILE=FanBar-notary zsh scripts/release-local.sh
```

The local release command requires a clean `main` checkout and performs the
universal2 build plus separate `arm64` and `x86_64` DMGs, signing,
notarization, DMG verification, checksums, signed appcast, Git tag, and
GitHub Release upload. Existing releases are preserved by default; use
`--replace-assets` only for an intentional retry.

The Sparkle private key is stored in the login Keychain under the `FanBar`
account. Do not regenerate it after the first release because installed clients
must keep trusting the same public key. CI releases also require the exported
private key in the `SPARKLE_PRIVATE_KEY` GitHub Actions secret.

GitHub Actions validates universal2 builds on pushes and pull requests. Local
publishing is the default. To opt into tag-triggered CI publishing, set the
repository variable `FANBAR_PUBLISH_FROM_CI=true` and configure
`SPARKLE_PRIVATE_KEY` plus the other release secrets. Do not enable CI publishing
while using the local release command.

When CI publishing is enabled, push a tag matching the app version:

```sh
git tag -a v0.6.3 -m "FanBar 0.6.3"
git push origin v0.6.3
```

### Update the Homebrew cask

When CI publishes a release, the `homebrew` job in `macos-release.yml` pins the
cask to it and opens a `chore/homebrew-cask-<version>` PR; merge it once the
checks pass. After a local release, or to pin another tag, run the script and
submit the cask change in a PR yourself:

```sh
python3 scripts/update-homebrew-cask.py          # Latest stable release
# Or: python3 scripts/update-homebrew-cask.py v0.6.3
```

The script requires Python 3 and an authenticated `gh` CLI. It rejects drafts,
prereleases, and releases missing the universal DMG. Merge `Casks/fanbar.rb` into
`main` to make the new version available through `brew update`. The Homebrew CI
workflow checks cask style, the download checksum, installation, and removal.

## ⭐ Star History

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=helson-lin/FanBar&type=Date)](https://star-history.com/#helson-lin/FanBar&Date)

</div>

## 💛 Apple signing certificate fund

FanBar is free and open source, with no accounts, subscriptions, or ads. Official signed and notarized releases—along with privileged helper authentication for fan control—require an Apple Developer Program membership ($99/year).

<div align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-light.svg">
      <img src="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-light.svg" alt="Apple Developer signing certificate donation progress" width="680">
    </picture>
  </a>
</div>

<p align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1"><strong>Chip in for the Apple signing certificate →</strong></a>
</p>

<sub>Voluntary support only—FanBar stays free and open source either way. Progress counts net received amounts (after payment processing fees) strictly toward the $99/year Apple Developer certificate; any surplus rolls over to subsequent renewal years. Data and cards sync from the <a href="https://github.com/helson-lin/FanBar/tree/badges"><code>badges</code></a> branch.</sub>

**Thanks to our supporters:** Aiden Wong, Jeffrey Schumann, zhengyafan

## 🧩 More from the developer

- **[Framecho](https://getframecho.com/?utm_source=github&utm_medium=referral&utm_campaign=fanbar_readme)** — Native macOS screenshots, screen recording, and video editing. Local-first, with free core features.

## 🙏 Acknowledgements and license

Copyright © 2024–2026 Jarin He. FanBar's source code is licensed under the [GNU General Public License v3.0](LICENSE).

You may use, modify, and redistribute FanBar—including commercially—as long as you comply with the GPL-3.0: keep the copyright and license notices, and release the source of any distributed modified version under the same license.

**Name and icon are excluded.** The "FanBar" name and the FanBar icon/logo are not covered by the GPL-3.0 license. If you distribute a modified version, you must rename it and replace the icon so it cannot be confused with the official FanBar.

**Not affiliated with "FanBar Pro".** Someone has recently published a product called "FanBar Pro". It has nothing to do with this project or its author (Jarin He), and I have not endorsed, authorized or reviewed it. The only official source is this repository and its [Releases](https://github.com/helson-lin/FanBar/releases). Any other download is at your own risk.

The Apple Silicon control sequence references the MIT-licensed [`agoodkind/macos-smc-fan`](https://github.com/agoodkind/macos-smc-fan). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for complete third-party attribution.

Thanks to these people for reporting bugs and helping make FanBar better:

<table>
  <tr>
    <td align="center">
      <img src="docs/contributors/qingcang.png" width="64" height="64" alt="倾藏's avatar"><br>
      <sub><b>倾藏</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/yisasayisa.png" width="64" height="64" alt="一撒撒一撒's avatar"><br>
      <sub><b>一撒撒一撒</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/taolela.png" width="64" height="64" alt="Taolela's avatar"><br>
      <sub><b>Taolela</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/estelle00.png" width="64" height="64" alt="Estelle00's avatar"><br>
      <sub><b>Estelle00</b></sub>
    </td>
  </tr>
</table>

### Local compatibility checks

Open **Settings → General → Device Compatibility** to check individual temperature sensors, fan readings, and control-service/request states. Onboarding and cooling attention states lead to the same view.

Checks stay on this Mac: they do not contact a server, install the service, or change fan speeds. Missing readings and failed attempts do not establish incompatibility. Service readiness and accepted requests do not verify physical RPM; request evidence is session-only.

The bundled catalog matches model and OS/app/helper versions locally. It currently contains no formally verified records and says so explicitly. Reports can be previewed and saved as JSON offline. Optional reporting to https://report.getfanbar.com requires explicit consent; raw reports are private unless the user chooses publication after review. Independent withdrawal credentials are saved in this Mac’s Keychain before sending. The closed report schema excludes serials, unique device identifiers, users, paths, processes, and temperature history.

The open-source Workers + D1 service, public matrix, review interface, upload schema and processing rules live in [services/compatibility](services/compatibility/README.md) and [contracts](contracts).

## 👥 Contributors

Thanks to everyone who has contributed code, fixes, and translations to FanBar:

<!-- CONTRIBUTORS:START -->
<table>
  <tr>
    <td align="center">
      <a href="https://github.com/helson-lin">
        <img src="https://avatars.githubusercontent.com/u/84565447?v=4&amp;s=128" width="64" height="64" alt="helson-lin"><br>
        <sub><b>helson-lin</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/pincetgore">
        <img src="https://avatars.githubusercontent.com/u/24554759?v=4&amp;s=128" width="64" height="64" alt="pincetgore"><br>
        <sub><b>pincetgore</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/anaveto">
        <img src="https://avatars.githubusercontent.com/u/30415728?v=4&amp;s=128" width="64" height="64" alt="anaveto"><br>
        <sub><b>anaveto</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mixsad">
        <img src="https://avatars.githubusercontent.com/u/41942771?v=4&amp;s=128" width="64" height="64" alt="mixsad"><br>
        <sub><b>mixsad</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/DingWeizhe">
        <img src="https://avatars.githubusercontent.com/u/6461899?v=4&amp;s=128" width="64" height="64" alt="DingWeizhe"><br>
        <sub><b>DingWeizhe</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/duc-mt">
        <img src="https://avatars.githubusercontent.com/u/88569156?v=4&amp;s=128" width="64" height="64" alt="duc-mt"><br>
        <sub><b>duc-mt</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/Hisn00w">
        <img src="https://avatars.githubusercontent.com/u/212549348?v=4&amp;s=128" width="64" height="64" alt="Hisn00w"><br>
        <sub><b>Hisn00w</b></sub>
      </a>
    </td>
  </tr>
  <tr>
    <td align="center">
      <a href="https://github.com/ivLis-Studio">
        <img src="https://avatars.githubusercontent.com/u/25863234?v=4&amp;s=128" width="64" height="64" alt="ivLis-Studio"><br>
        <sub><b>ivLis-Studio</b></sub>
      </a>
    </td>
    <td align="center">
      <a href="https://github.com/mliemm">
        <img src="https://avatars.githubusercontent.com/u/57231635?v=4&amp;s=128" width="64" height="64" alt="mliemm"><br>
        <sub><b>mliemm</b></sub>
      </a>
    </td>
  </tr>
</table>
<!-- CONTRIBUTORS:END -->
