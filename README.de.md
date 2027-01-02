<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banners/fanbar-readme-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/banners/fanbar-readme-banner-light.png">
  <img src="docs/banners/fanbar-readme-banner-light.png" alt="FanBar — kostenlose, quelloffene native macOS-Lüftersteuerung" width="100%">
</picture>

# FanBar — Kostenlose, quelloffene Mac-Lüftersteuerung

> Eine kostenlose, quelloffene App zur Lüftersteuerung für den Mac in der Menüleiste. Überwachen Sie Temperaturen und Lüfterdrehzahlen, legen Sie eine feste Drehzahl fest oder erstellen Sie temperaturabhängige Lüfterkurven.

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.fr.md">Français</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md"><strong>Deutsch</strong></a>
</p>

<p align="center">
  <a href="https://getfanbar.com/de?utm_source=github&utm_medium=referral&utm_campaign=readme"><strong>getfanbar.com</strong></a> ·
  <a href="https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme">Ist FanBar sicher?</a> ·
  <a href="https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme">FanBar vs. Macs Fan Control</a>
</p>

<p align="center">
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="Lizenz: GPL-3.0">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases/latest">
    <img src="https://img.shields.io/github/v/release/helson-lin/FanBar?color=brightgreen" alt="Version">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/github/downloads/helson-lin/FanBar/total?color=blue" alt="Downloads">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/releases">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fdmg-downloads.json" alt="DMG-Downloads" title="Kumulierte DMG-Downloads über alle Versionen einschließlich Updates; täglich aktualisiert.">
  </a><!--
  --><a href="https://github.com/helson-lin/FanBar/stargazers">
    <img src="https://img.shields.io/github/stars/helson-lin/FanBar?color=yellow" alt="Stars">
  </a><!--
  --><a href="#-apple-signaturzertifikat-fonds">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fhelson-lin%2FFanBar%2Fbadges%2Fsigning-fund.json" alt="Apple-Signaturfonds" title="Fortschritt für die jährliche Verlängerung des Apple-Developer-Signaturzertifikats (99 $/Jahr); synchronisiert vom Branch badges.">
  </a>
</p>

<p align="center">
  <a href="#-videodemo">Videodemo</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-funktionen">Funktionen</a> •
  <a href="#️-download">Download</a> •
  <a href="#-verwendung">Verwendung</a> •
  <a href="#️-kompilieren-und-ausführen">Build</a> •
  <a href="#️-architektur">Architektur</a> •
  <a href="#-ci-und-releases">Releases</a> •
  <a href="#-fehler-melden">Probleme</a> •
  <a href="#-apple-signaturzertifikat-fonds">Unterstützen</a>
</p>

</div>

FanBar unterstützt macOS 11 Big Sur und neuer auf kompatiblen Macs mit Apple Silicon und Intel, die lesbare AppleSMC-Lüfterdaten bereitstellen. Im Alltag bleibt die Kühlung sicher und leise unter der automatischen Verwaltung von macOS; die manuelle Steuerung ist erst verfügbar, nachdem der signierte Steuerdienst freigegeben wurde.

## 🎬 Videodemo

https://github.com/user-attachments/assets/53fa39f1-c930-4860-9f5a-2cc6f0530faf

11-sekündige Demo — echte Lüftersteuerung, Profilwechsel und temperaturabhängige Kurvenbearbeitung in der englischen Oberfläche. [MP4 herunterladen](docs/videos/fanbar-demo-en.mp4?raw=true).

## FanBar auf einen Blick

FanBar ist eine kostenlose, quelloffene native Menüleisten-App für macOS zur Überwachung von CPU-/GPU-/SSD-/Batterietemperaturen und Lüfterdrehzahlen. Im Normalbetrieb übernimmt macOS automatisch die Kühlung; eine begrenzte manuelle Steuerung wird erst angeboten, nachdem Sie den signierten Helper ausdrücklich freigegeben haben.

- **Unterstützte Macs:** macOS 11 Big Sur oder neuer auf Macs mit Apple Silicon und Intel, die lesbare AppleSMC-Lüfterdaten bereitstellen.
- **Kühlmodi:** Automatisch, feste Zieldrehzahl, Leise, Ausgewogen, Leistung und Extrem; jedes Profil hat eine eigene bearbeitbare Temperatur-Drehzahl-Kurve.
- **Sicherheitsgrenzen:** Zielwerte bleiben innerhalb des vom jeweiligen Lüfter gemeldeten Hardwarebereichs, und FanBar versucht, den Automatikmodus wiederherzustellen, wenn ein Profil abläuft, die App beendet wird, die Verbindung verloren geht oder der Helper fehlschlägt. Siehe [was der Root-Helper darf und was nicht](https://getfanbar.com/is-fanbar-safe?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Vergleich mit Macs Fan Control:** Lesen Sie den [quellcodebasierten Vergleich](https://getfanbar.com/compare/macs-fan-control?utm_source=github&utm_medium=referral&utm_campaign=readme).
- **Download:** Nutzen Sie das [aktuelle notarisierte GitHub Release](https://github.com/helson-lin/FanBar/releases/latest) — ohne Konto, Abo oder Werbung.
- **Kompatibilitätsnachweise:** In der [quellengestützten Gerätematrix](https://getfanbar.com/compatibility?utm_source=github&utm_medium=referral&utm_campaign=readme) sehen Sie, was auf konkreten Macs tatsächlich beobachtet wurde.

Die offizielle Website veröffentlicht eine kompakte [llms.txt](https://getfanbar.com/llms.txt?utm_source=github&utm_medium=referral&utm_campaign=readme) für Antwort-Engines und Agenten, die verlässliche Produktinformationen benötigen.


## 📸 Screenshots

Die folgenden Screenshots zeigen die englische Oberfläche im hellen und dunklen Erscheinungsbild. Unter **Einstellungen → Allgemein → Sprache** können Sie ohne Neustart zwischen Deutsch, Englisch, vereinfachtem und traditionellem Chinesisch, Japanisch, Russisch, Französisch und Koreanisch wechseln.

<table>
  <tr>
    <th>Hell</th>
    <th>Dunkel</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-light-en.png" alt="FanBar-Menüleisten-Panel (Hell, englische Oberfläche)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dark-en.png" alt="FanBar-Menüleisten-Panel (Dunkel, englische Oberfläche)" width="100%"></td>
  </tr>
</table>

Auf einem Mac mit zwei Lüftern werden Drehzahl, Zustand und Bereich jedes Lüfters nebeneinander angezeigt. Diese Aufnahme stammt von einem MacBook Pro (M2 Max) im Profil „Ausgewogen“.

<table>
  <tr>
    <th>Hell</th>
    <th>Dunkel</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-light-en.png" alt="FanBar-Menüleisten-Panel auf einem MacBook Pro mit zwei Lüftern (Hell, englische Oberfläche)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-menu-dual-fan-dark-en.png" alt="FanBar-Menüleisten-Panel auf einem MacBook Pro mit zwei Lüftern (Dunkel, englische Oberfläche)" width="100%"></td>
  </tr>
</table>

Unter „Kühlung“ erhält jedes Panel-Profil eine eigene bearbeitbare Temperatur→U/min-Kurve.

<table>
  <tr>
    <th>Hell</th>
    <th>Dunkel</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-cooling-light-en.png" alt="FanBar-Kühleinstellungen (Hell, englische Oberfläche)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-cooling-dark-en.png" alt="FanBar-Kühleinstellungen (Dunkel, englische Oberfläche)" width="100%"></td>
  </tr>
</table>

Unter „Erscheinungsbild“ wählen Sie das Menüleisten-Symbol und die angezeigten Werte mit Live-Vorschau in einer simulierten Menüleiste.

<table>
  <tr>
    <th>Hell</th>
    <th>Dunkel</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-appearance-light-en.png" alt="FanBar-Einstellungen für Erscheinungsbild (Hell, englische Oberfläche)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-appearance-dark-en.png" alt="FanBar-Einstellungen für Erscheinungsbild (Dunkel, englische Oberfläche)" width="100%"></td>
  </tr>
</table>

„Allgemein“ umfasst lokale Kompatibilitätsprüfungen, Status des Steuerdiensts, automatische Rückgabe, Warnungen, Sprache, Anmeldestart, Updates sowie Befehlszeilen- und Raycast-Einrichtung. „Protokoll“ zeichnet Temperaturen und Drehzahlen im CSV-Format auf. Längere Seiten lassen sich scrollen.

<table>
  <tr>
    <th>Hell</th>
    <th>Dunkel</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/fanbar-settings-general-light-en.png" alt="FanBar-Einstellungen Allgemein (Hell, englische Oberfläche)" width="100%"></td>
    <td><img src="docs/screenshots/fanbar-settings-general-dark-en.png" alt="FanBar-Einstellungen Allgemein (Dunkel, englische Oberfläche)" width="100%"></td>
  </tr>
</table>

## ✨ Funktionen

- **Status auf einen Blick** — Zeigen Sie das Menüleisten-Symbol, die CPU-Temperatur, die durchschnittliche Lüfterdrehzahl oder beides an — nebeneinander oder platzsparend gestapelt.
- **Menüleisten-Symbole** — Wählen Sie Wirbel, Ring, Kräftig, Propeller, Lüfter, Schutz, Kontur oder Ohne (blendet das Symbol aus und zeigt nur den Messwert). Die gezeichneten Symbole sind optisch an Systemicons angepasst; die Nabe füllt sich, solange FanBar die Lüfter steuert. Ein gezeichnetes Symbol dreht sich mit den Lüftern mit und läuft beim Stillstand aus; in **Einstellungen → Erscheinungsbild** können Sie dies deaktivieren, um etwas CPU-Last zu sparen.
- **Desktop-Widget** — Ab macOS 14 können Sie FanBar zum Schreibtisch hinzufügen, um Durchschnitts-U/min, einzelne Lüfterdrehzahlen, CPU-Temperatur und Steuermodus zu sehen. WidgetKit aktualisiert nach Systemzeitplan und nicht sekundengenau.
- **Live-Visualisierung** — Jeder Lüfter zeigt Drehzahl und Geschwindigkeitsbereich auf einer Skala von 0 bis Maximum. Ein kompaktes Raster zeigt CPU-, GPU-, Speicher- und Speicherplatzauslastung (grün, orange oder rot je nach Stufe; der Speicherplatz richtet sich nach dem freien Platz). Überwachen Sie CPU-/GPU- sowie verfügbare SSD- und Batterietemperaturen mit einem rollierenden 10-Minuten-Verlauf.
- **Mehrere Kühlmodi** — Kehren Sie zur automatischen macOS-Steuerung zurück, setzen Sie eine feste Zieldrehzahl oder wählen Sie die Profile Leise, Ausgewogen, Leistung oder Extrem.
- **Smarte Temperaturkurven** — Jedes Panel-Profil besitzt eine eigene bearbeitbare Kurve, die die Lüfterleistung fließend nach der Chiptemperatur regelt.
- **Wählbare Temperaturquelle** — Nutzen Sie CPU-, GPU- oder SSD-Temperatur für die Kurvensteuerung; nicht verfügbare Sensoren lösen den sicheren Fallback aus.
- **Temperaturwarnungen** — Aktivieren Sie macOS-Mitteilungen, sobald CPU oder GPU einen festgelegten Grenzwert erreicht (60–105 °C / 140–221 °F, Standard 90 °C / 194 °F); jede Hitzephase warnt einmal und schaltet sich nach dem Abkühlen wieder scharf. Wählen Sie einen Warnton, der auch bei stummen Mitteilungen oder aktivem Fokus ertönt. Bei Hitze bietet das Panel einen Ein-Klick-Wechsel auf maximale Kühlung.
- **Befehlszeile und Raycast** — Das Werkzeug `fanbar` liest Status und Temperaturen, wechselt Profile, setzt feste Drehzahlen oder gibt die Lüfter aus Terminal und Skripten an macOS zurück, inklusive `--json`-Ausgabe für Automatisierungen. Die Installation erfolgt unter **Einstellungen → Allgemein → Befehlszeile & Automatisierung**, wo auch Raycast-Skriptbefehle eingerichtet werden können.
- **CSV-Protokoll** — Zeichnen Sie CPU-, GPU-, SSD- und Batterietemperaturen, Lüfterdrehzahlen und den Steuermodus alle 2–60 Sekunden als CSV unter `~/Library/Application Support/FanBar/Logs` auf — mit neuer Datei beim Start, um Mitternacht oder nie.
- **Sicherer Fallback** — Zielwerte werden auf den gemeldeten Hardwarebereich jedes Lüfters begrenzt. Beim Beenden, Verbindungsabbruch oder Dienstfehler versucht FanBar, die automatische macOS-Steuerung wiederherzustellen.
- **Nativer Freigabeablauf** — Die Ersteinrichtung erklärt, warum der Steuerdienst erforderlich ist, und öffnet die passende macOS-Einstellungsseite.
- **Acht Sprachen** — English, 简体中文, 繁體中文 (allgemein oder Taiwan), 日本語, Русский, Français, 한국어 und Deutsch — oder automatisch gemäß Systemsprache.
- **Temperatureinheit (°C / °F)** — Folgen Sie automatisch den macOS-Systemeinstellungen oder wählen Sie unter **Einstellungen → Allgemein** Celsius oder Fahrenheit; die Änderung gilt sofort in Menüleiste, Panel, Diagrammen, Kurveneditor, Warnungen, Widget und CLI.

## ⬇️ Download

Die neueste notarisierte Version finden Sie auf der Seite [GitHub Releases](https://github.com/helson-lin/FanBar/releases/latest):

| Chip | Datei |
|:--|:--|
| Apple Silicon | `FanBar-<version>-arm64.dmg` |
| Intel | `FanBar-<version>-x86_64.dmg` |
| Universal (Sparkle-Updates auf Intel nutzen diese) | `FanBar-<version>.dmg` |

### Mit Homebrew installieren

Wenn [Homebrew](https://brew.sh) installiert ist, führen Sie folgenden Befehl aus:

```sh
brew install --cask fanbar
```

Der Cask installiert die signierte, notarisierte Universal-App für Apple Silicon und Intel
nach `/Applications`. Starten Sie FanBar und geben Sie den Steuerdienst frei, um die
Lüftersteuerung zu aktivieren. Falls Sie FanBar zuvor manuell installiert haben, beenden
Sie die App und legen Sie `/Applications/FanBar.app` vor der Homebrew-Installation in den
Papierkorb.

FanBar kann sich über Sparkle selbst aktualisieren. Zum ausdrücklichen Aktualisieren mit Homebrew:

```sh
brew update
brew upgrade --cask fanbar
```

Zum Deinstallieren beenden Sie zuerst FanBar und führen dann aus:

```sh
brew uninstall --cask fanbar
```

Fügen Sie `--zap` hinzu, um auch gespeicherte Einstellungen und Caches zu entfernen. Homebrew kann ein Administratorpasswort anfordern, um den Steuerdienst zu entladen.

### Voraussetzungen

- macOS 11 Big Sur oder neuer
- Ein Mac, der Lüfterdaten über AppleSMC bereitstellt
- Xcode 26 und Swift 6 für lokale Builds

> [!WARNING]
> AppleSMC ist eine undokumentierte Hardwareschnittstelle. Niedrigere Lüfterdrehzahlen können Temperaturen erhöhen; dauerhaft hohe Drehzahlen steigern Lautstärke, Stromverbrauch und mechanischen Verschleiß. Nutzen Sie die manuelle Steuerung nur, wenn Sie die Risiken kennen, und bevorzugen Sie im Alltag „Automatisch“ oder smarte Kühlung.

## 🚀 Verwendung

1. Starten Sie FanBar und lesen Sie aktuelle Temperatur und Lüfterdrehzahlen in der Menüleiste ab.
2. Wählen Sie für die aktive Steuerung **Lüftersteuerung aktivieren** und folgen Sie der macOS-Freigabeabfrage.
3. Wählen Sie im Panel ein Profil oder eine feste Drehzahl. Mit **Automatisch** geben Sie die Steuerung jederzeit an macOS zurück.

Feste Drehzahlen und Panel-Profile können die macOS-Steuerung nach 15 Minuten, 30 Minuten oder einer Stunde automatisch wiederherstellen.

Ab macOS 14 können Sie im Widget-Editor der Mitteilungszentrale **FanBar** hinzufügen. Das Widget zeigt den zuletzt von der Haupt-App veröffentlichten Stand; WidgetKit bestimmt das Aktualisierungsintervall — nutzen Sie für sekundengenaue Werte das Menüleisten-Panel.

### Befehlszeile und Raycast

Installieren Sie `fanbar` unter **Einstellungen → Allgemein → Befehlszeile & Automatisierung → Befehlszeilenwerkzeug → Installieren…**. Dabei wird `/usr/local/bin/fanbar` auf das Werkzeug in der App verlinkt und automatisch mit FanBar aktualisiert.

```sh
fanbar status                  # Modus, Profil, Lüfter, Temperaturen
fanbar preset set performance
fanbar mode fixed 3000 --hold  # Beibehalten, bis Sie es ändern
fanbar mode auto               # Lüfter an macOS zurückgeben
```

Kann FanBar nicht bestätigen, wer die Lüfter steuert, enden `status` und `temps` mit Code 1. Prüfe das Menü oder versuche die Rückgabe mit `fanbar mode auto` erneut.

Ohne `--hold` kehrt die macOS-Steuerung nach dem in den Einstellungen festgelegten Timer zurück. `--json` liefert maschinenlesbare Ausgaben. Falls FanBar nicht läuft, startet der Befehl die App im Hintergrund; für Moduswechsel ist der freigegebene Steuerdienst erforderlich.

Für Raycast können Sie die [FanBar-Erweiterung](https://www.raycast.com/JarinHe/fanbar) aus dem Raycast Store installieren. Sie wechselt Profile (auch eigene), setzt feste Drehzahlen, kehrt zu Automatisch zurück, zeigt den Lüfterstatus und kann die CPU-Temperatur in der Menüleiste anzeigen. Sie setzt das obige `fanbar`-Werkzeug voraus.

Für Skriptbefehle ohne Erweiterung klicken Sie im selben Abschnitt auf **In Raycast einrichten…** und fügen den Skriptordner einmalig in Raycast hinzu (Settings → Extensions → **+** → Add Script Directory). Damit stehen Befehle für Profilwechsel, feste Drehzahlen, Rückkehr zu Automatisch sowie CPU-, GPU- und SSD-Temperaturen direkt in der Suche bereit.

Vollständige Referenz: [docs/cli.md](docs/cli.md).

### Sprache der Oberfläche ändern

Öffnen Sie **Einstellungen → Allgemein → Sprache** und wählen Sie:

- **System** — folgt der aktuellen Sprache des Macs (vereinfachtes oder traditionelles Chinesisch, Japanisch, Russisch, Französisch, Koreanisch, Deutsch; sonst Englisch)
- **English**
- **简体中文**
- **繁體中文** — allgemeines traditionelles Chinesisch (nur Schriftzeichenformen)
- **繁體中文（台灣）** — traditionelles Chinesisch mit taiwanesischen Begriffen; „System“ wählt es für zh-Hant, außer in Hongkong oder Macau
- **日本語**
- **Русский**
- **Français**
- **한국어**
- **Deutsch**

Die Einstellung gilt gemeinsam für Menüleisten-Panel, Einstellungsfenster, Einführung, Statusmeldungen, Helper-Fehler und das Desktop-Widget.

## 📊 Nutzungsstatistik

FanBar sucht über `update.getfanbar.com` nach Updates; der Dienst leitet an den GitHub-Appcast weiter und zählt Update-Prüfungen anonym. Standardmäßig werden nur tägliche Prüfungen nach App-Version gezählt. Wenn Sie zustimmen (standardmäßig aus, einmalige Nachfrage), sendet FanBar zusätzlich einmal pro Woche Installationswoche, Mac-Modell, macOS-Hauptversion, Chip-Architektur und das von Cloudflare aus der Anfrage abgeleitete Land. Es werden niemals IP-Adresse, Geräte-ID, Seriennummer oder App-Namen gespeichert; Gruppen unter 5 Einträgen werden nicht veröffentlicht. Aggregierte Zahlen stehen unter [getfanbar.com/stats](https://getfanbar.com/stats). Sie können dies in den Einstellungen unter den automatischen Updates deaktivieren; das Ausschalten der automatischen Suche stoppt auch die automatische Zählung. Details: [PRIVACY.md](services/update/PRIVACY.md).

## 🤝 Community

[Mitwirken](CONTRIBUTING.md) · [Verhaltenskodex](CODE_OF_CONDUCT.md) · [Support](SUPPORT.md) · [Sicherheitsrichtlinie](SECURITY.md)

Bitte melden Sie vermutete Sicherheitslücken über den privaten Kanal in der Sicherheitsrichtlinie. Fehlerberichte, Funktionswünsche und Fragen nutzen die unten verlinkten öffentlichen Issue-Formulare.

## 🐛 Fehler melden

Durchsuchen Sie zunächst [bestehende Issues](https://github.com/helson-lin/FanBar/issues). Wählen Sie anschließend ein passendes [Issue-Formular](https://github.com/helson-lin/FanBar/issues/new/choose) für Fehler, Funktionswunsch oder Nutzungsfrage. Fehlerberichte sollten FanBar-Version, macOS-Version, Mac-Modell und Schritte zum Reproduzieren enthalten. Bitte entfernen Sie persönliche Daten aus Screenshots und Protokollen.

## 🛠️ Kompilieren und ausführen

Klonen Sie das Repository und erstellen Sie ein lokales App-Paket:

```sh
zsh scripts/generate-icons.sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
open dist/FanBar.app
```

`FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=-` erzeugt ein Ad-hoc-Paket nur zur Verifizierung. Der privilegierte Helper kann sich damit nicht authentifizieren; für echte Lüftertests oder zur Verteilung ist eine echte Signaturidentität nötig. Hinweise zu Einrichtung und Prüfung finden Sie in [CONTRIBUTING.md](CONTRIBUTING.md).

### Lokales DMG erstellen

```sh
FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/build-dmg.sh
```

Standardmäßig entsteht `dist/FanBar-<version>.dmg`. Für eine einzelne Architektur:

```sh
FANBAR_ARCHS=arm64 FANBAR_APP_OUTPUT=dist/FanBar-arm64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-arm64.dmg zsh scripts/build-dmg.sh dist/FanBar-arm64.app

FANBAR_ARCHS=x86_64 FANBAR_APP_OUTPUT=dist/FanBar-x86_64.app \
  FANBAR_ALLOW_ADHOC=1 FANBAR_SIGN_IDENTITY=- zsh scripts/package-app.sh
FANBAR_SIGN_IDENTITY=- FANBAR_DMG_OUTPUT=dist/FanBar-x86_64.dmg zsh scripts/build-dmg.sh dist/FanBar-x86_64.app
```

Prüfen Sie Signatur, Architektur und Installationsstruktur eines DMG mit:

```sh
zsh scripts/test-dmg.sh dist/FanBar-0.6.3.dmg
```

## 🏗️ Architektur

FanBar trennt die Oberfläche von privilegierten Schreibzugriffen:

```text
FanBar.app → privilegiertes XPC → FanBarHelper (root) → AppleSMC
```

Der Helper bietet keine beliebigen SMC-Schreibzugriffe an. Er erlaubt nur das Lesen der Lüfter, das Setzen eines begrenzten Zielwerts/Profils/Anteils und das Wiederherstellen der Automatik. Ab macOS 13 wird `SMAppService` genutzt; macOS 11–12 verwenden einen kompatiblen launchd-Pfad.

## 📦 CI und Releases

Pull Requests müssen Lint, Formatierung, Build ohne Warnungen, Tests und Diff-Coverage bestehen; siehe [docs/code-quality.md](docs/code-quality.md).

FanBar verwendet Sparkle 2 für Online-Updates. Der stabile Feed ist die Datei `appcast.xml` im neuesten GitHub Release. Jedes Update muss Developer-ID-Signatur, Notarisierung und FanBars unabhängige EdDSA-Signaturprüfung bestehen.

Speichern Sie die Apple-Notarisierungsdaten einmalig auf dem Release-Mac:

```sh
xcrun notarytool store-credentials FanBar-notary \
  --apple-id "your Apple ID" \
  --team-id "64S5F787T9"
```

Nach dem Commit einer aktualisierten `CFBundleShortVersionString` und einer erhöhten `CFBundleVersion` auf `main` veröffentlichen Sie lokal mit:

```sh
gh auth login -h github.com
FANBAR_NOTARY_PROFILE=FanBar-notary zsh scripts/release-local.sh
```

Der lokale Release-Befehl verlangt ein sauberes `main`-Verzeichnis und erstellt den universal2-Build sowie separate `arm64`- und `x86_64`-DMGs samt Signatur, Notarisierung, DMG-Prüfung, Prüfsummen, signiertem Appcast, Git-Tag und Upload als GitHub Release. Bestehende Releases bleiben standardmäßig erhalten; `--replace-assets` ist nur für bewusste Wiederholungen gedacht.

Der private Sparkle-Schlüssel liegt im Anmeldeschlüsselbund unter dem Account `FanBar`. Erzeugen Sie ihn nach dem ersten Release nicht neu, da installierte Clients weiterhin demselben öffentlichen Schlüssel vertrauen müssen. Für CI-Releases wird derselbe Schlüssel im GitHub-Actions-Secret `SPARKLE_PRIVATE_KEY` benötigt.

GitHub Actions prüft universal2-Builds bei Pushes und Pull Requests. Standard ist die lokale Veröffentlichung. Für Tag-gesteuerte CI-Releases setzen Sie die Repository-Variable `FANBAR_PUBLISH_FROM_CI=true` sowie `SPARKLE_PRIVATE_KEY` und die weiteren Release-Secrets. Aktivieren Sie CI-Publishing nicht parallel zum lokalen Release-Befehl.

Bei aktiviertem CI-Publishing pushen Sie ein Tag passend zur App-Version:

```sh
git tag -a v0.6.3 -m "FanBar 0.6.3"
git push origin v0.6.3
```

### Homebrew-Cask aktualisieren

Bei einem CI-Release aktualisiert der Job `homebrew` in `macos-release.yml` den Cask und öffnet einen `chore/homebrew-cask-<version>`-PR; mergen Sie ihn nach erfolgreichen Checks. Nach einem lokalen Release oder zum Pinnen eines anderen Tags führen Sie das Skript selbst aus und reichen die Änderung per PR ein:

```sh
python3 scripts/update-homebrew-cask.py          # Letztes stabiles Release
# Oder: python3 scripts/update-homebrew-cask.py v0.6.3
```

Das Skript benötigt Python 3 und eine angemeldete `gh`-CLI. Es lehnt Entwürfe, Vorabversionen und Releases ohne Universal-DMG ab. Mergen Sie `Casks/fanbar.rb` in `main`, damit die neue Version über `brew update` verfügbar wird. Der Homebrew-CI-Workflow prüft Cask-Stil, Prüfsumme, Installation und Deinstallation.

## ⭐ Star-Verlauf

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=helson-lin/FanBar&type=Date)](https://star-history.com/#helson-lin/FanBar&Date)

</div>

## 💛 Apple-Signaturzertifikat-Fonds

FanBar ist kostenlos und quelloffen — ohne Konten, Abos oder Werbung. Offizielle signierte und notarisierte Releases sowie die Authentifizierung des privilegierten Helpers für die Lüftersteuerung erfordern eine Apple Developer Program-Mitgliedschaft (99 $/Jahr).

<div align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-light.svg">
      <img src="https://raw.githubusercontent.com/helson-lin/FanBar/badges/signing-fund-en-light.svg" alt="Spendenfortschritt für das Apple-Developer-Signaturzertifikat" width="680">
    </picture>
  </a>
</div>

<p align="center">
  <a href="https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1"><strong>Zum Apple-Signaturzertifikat beitragen →</strong></a>
</p>

<sub>Freiwillige Unterstützung — FanBar bleibt in jedem Fall kostenlos und quelloffen. Der Fortschritt zählt Nettobeträge (nach Zahlungsgebühren) ausschließlich für das jährliche Apple-Developer-Zertifikat (99 $/Jahr); Überschüsse werden auf Folgejahre übertragen. Daten und Grafiken werden vom Branch <a href="https://github.com/helson-lin/FanBar/tree/badges"><code>badges</code></a> synchronisiert.</sub>

**Vielen Dank an unsere Unterstützer:** Aiden Wong, Jeffrey Schumann, zhengyafan

## 🧩 Mehr vom Entwickler

- **[Framecho](https://getframecho.com/?utm_source=github&utm_medium=referral&utm_campaign=fanbar_readme)** — Native Screenshots, Bildschirmaufnahme und Videoschnitt für macOS. Lokal-first, mit kostenlosen Kernfunktionen.

## 🙏 Danksagungen und Lizenz

Copyright © 2024–2026 Jarin He. Der Quellcode von FanBar steht unter der [GNU General Public License v3.0](LICENSE).

Sie dürfen FanBar verwenden, verändern und weiterverbreiten — auch kommerziell — solange Sie die GPL-3.0 einhalten: Copyright- und Lizenzhinweise beibehalten und den Quellcode jeder verbreiteten geänderten Version unter derselben Lizenz bereitstellen.

**Name und Symbol sind ausgenommen.** Der Name „FanBar“ sowie Symbol/Logo von FanBar fallen nicht unter die GPL-3.0. Bei der Verbreitung einer geänderten Version müssen Sie sie umbenennen und das Symbol ersetzen, damit sie nicht mit dem offiziellen FanBar verwechselt werden kann.

**Keine Verbindung zu „FanBar Pro“.** Jemand hat kürzlich ein Produkt namens „FanBar Pro“ veröffentlicht. Es hat nichts mit diesem Projekt oder seinem Autor (Jarin He) zu tun und wurde weder empfohlen noch autorisiert oder geprüft. Die einzige offizielle Quelle ist dieses Repository und seine [Releases](https://github.com/helson-lin/FanBar/releases). Jeder andere Download erfolgt auf eigenes Risiko.

Die Apple-Silicon-Steuersequenz orientiert sich am MIT-lizenzierten [`agoodkind/macos-smc-fan`](https://github.com/agoodkind/macos-smc-fan). Vollständige Hinweise zu Drittanbietern finden Sie in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Vielen Dank an diese Personen für Fehlerberichte und Beiträge zur Verbesserung von FanBar:

<table>
  <tr>
    <td align="center">
      <img src="docs/contributors/qingcang.png" width="64" height="64" alt="Avatar von 倾藏"><br>
      <sub><b>倾藏</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/yisasayisa.png" width="64" height="64" alt="Avatar von 一撒撒一撒"><br>
      <sub><b>一撒撒一撒</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/taolela.png" width="64" height="64" alt="Avatar von Taolela"><br>
      <sub><b>Taolela</b></sub>
    </td>
    <td align="center">
      <img src="docs/contributors/estelle00.png" width="64" height="64" alt="Avatar von Estelle00"><br>
      <sub><b>Estelle00</b></sub>
    </td>
  </tr>
</table>

### Lokale Kompatibilitätsprüfungen

Öffnen Sie **Einstellungen → Allgemein → Gerätekompatibilität**, um einzelne Temperatursensoren, Lüfterwerte sowie den Zustand von Steuerdienst und Anfragen zu prüfen. Einführung und Kühlwarnungen führen zur selben Ansicht.

Prüfungen bleiben auf diesem Mac: Sie kontaktieren keinen Server, installieren keinen Dienst und verändern keine Lüfterdrehzahlen. Fehlende Messwerte und fehlgeschlagene Versuche beweisen keine Inkompatibilität. Dienstbereitschaft und angenommene Anfragen bestätigen keine physische Drehzahl; Anfragenachweise gelten nur für die aktuelle Sitzung.

Der integrierte Katalog gleicht Modell sowie OS-/App-/Helper-Versionen lokal ab. Er enthält derzeit keine formell bestätigten Einträge und weist ausdrücklich darauf hin. Berichte lassen sich offline in der Vorschau ansehen und als JSON speichern. Eine optionale Übermittlung an https://report.getfanbar.com erfordert ausdrückliche Zustimmung; Rohberichte bleiben privat, sofern keine Veröffentlichung nach Prüfung gewählt wird. Unabhängige Widerrufsschlüssel werden vor dem Versand im Schlüsselbund dieses Macs gespeichert. Das geschlossene Berichtsschema schließt Seriennummern, eindeutige Geräte-IDs, Benutzernamen, Pfade, Prozesse und Temperaturverläufe aus.

Der quelloffene Dienst (Workers + D1), die öffentliche Matrix, die Prüf-Oberfläche, das Upload-Schema und die Verarbeitungsregeln befinden sich in [services/compatibility](services/compatibility/README.md) und [contracts](contracts).

## 👥 Mitwirkende

Vielen Dank an alle, die Code, Korrekturen und Übersetzungen zu FanBar beigetragen haben:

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
