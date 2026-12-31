# FanBar – Kostenlose Open-Source-Lüftersteuerung für den Mac

[Deutsche Startseite](https://getfanbar.com/de) · [English](https://getfanbar.com/)

FanBar zeigt Temperaturen von CPU, GPU, SSD und Akku sowie Lüfterdrehzahlen direkt in der macOS-Menüleiste an. Die App unterstützt feste Drehzahlen und temperaturabhängige Lüfterkurven. Sie läuft ab macOS 11 Big Sur auf Apple-Silicon- und Intel-Macs, die über AppleSMC lesbare Lüfterdaten bereitstellen.

Unter Einstellungen → Allgemein → Sprache können Sie ohne Neustart zwischen Deutsch, Englisch, vereinfachtem und traditionellem Chinesisch, Japanisch, Russisch, Französisch und Koreanisch wechseln.

## Funktionen

- Menüleistenanzeige für CPU-Temperatur und mittlere Lüfterdrehzahl mit sechs animierten Symbolen
- Lüfterdrehzahl und Drehzahlbereich pro Lüfter, Systemauslastung und Temperaturverlauf der letzten zehn Minuten
- Schreibtisch-Widget für Lüfterdrehzahl, CPU-Temperatur und Kühlmodus ab macOS 14
- Auto, feste Drehzahl und vier anpassbare Kühlprofile mit wählbarer Temperaturquelle
- Temperaturwarnungen zwischen 60 und 105 °C, standardmäßig bei 90 °C
- CSV-Protokoll für Temperaturen, Drehzahlen und Kühlmodus im Abstand von 2 bis 60 Sekunden
- Steuerung im Terminal und in Raycast über das Werkzeug `fanbar`

## Sicherheit

Zum Ablesen der Messwerte ist kein Steuerungsdienst erforderlich. Die manuelle Steuerung setzt Ihre Freigabe des signierten Steuerungsdienstes voraus. FanBar begrenzt Sollwerte auf den gemeldeten Hardwarebereich und versucht, beim Beenden, nach Verbindungsverlust oder bei einem Dienstfehler die automatische Steuerung durch macOS wiederherzustellen. [Details zum Steuerungsdienst (Englisch)](https://getfanbar.com/is-fanbar-safe)

## Installation

Laden Sie das notarisierte DMG unter [GitHub Releases](https://github.com/helson-lin/FanBar/releases/latest) herunter oder installieren Sie FanBar mit Homebrew.

```sh
brew tap helson-lin/fanbar https://github.com/helson-lin/FanBar.git
brew install --cask helson-lin/fanbar/fanbar
```

Wenn Sie FanBar bereits per DMG installiert haben, beenden Sie die App und verschieben Sie /Applications/FanBar.app in den Papierkorb, bevor Sie sie mit Homebrew installieren.

[Handbuch](https://getfanbar.com/de/guide) · [Deutsche README](https://github.com/helson-lin/FanBar/blob/main/README.de.md) · [Versionshinweise (Englisch)](https://getfanbar.com/releases)
