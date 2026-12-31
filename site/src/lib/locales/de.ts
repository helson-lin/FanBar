import type { Dictionary } from "../i18n";

export const de: Dictionary = {
  meta: {
    title: "FanBar – Kostenlose Open-Source-Lüftersteuerung für den Mac",
    description:
      "Temperaturen und Lüfterdrehzahlen direkt in der Mac-Menüleiste sehen. Mit FanBar können Sie eine feste Drehzahl einstellen oder eigene temperaturabhängige Lüfterkurven erstellen.",
    ogDescription:
      "Kostenlose Lüftersteuerung für macOS mit Live-Messwerten, fester Drehzahl und anpassbaren Lüfterkurven.",
    keywords: ["FanBar", "Mac Lüftersteuerung", "Mac Lüfterdrehzahl", "Mac Temperatur überwachen", "macOS Menüleiste", "AppleSMC", "Macs Fan Control Alternative"],
  },
  nav: {
    highlights: "Funktionen",
    screenshots: "Screenshots",
    howItWorks: "Anleitung",
    faq: "Häufige Fragen",
    compare: "Vergleich (Englisch)",
    guide: "Handbuch",
    releases: "Versionshinweise (Englisch)",
    compatibility: "Kompatibilität (Englisch)",
    safety: "Sicherheit (Englisch)",
    download: "Download",
    star: "Stern",
  },
  a11y: {
    mainNav: "Hauptnavigation",
    footerNav: "Navigation in der Fußzeile",
    facts: "FanBar auf einen Blick",
    featuredOnFazier: "Auf Fazier vorgestellt",
    languageMenu: "Sprache",
    skipToContent: "Zum Inhalt springen",
    pauseAnimation: "Animation anhalten",
    playAnimation: "Animation abspielen",
    starOnGitHub: "FanBar auf GitHub einen Stern geben",
  },
  hero: {
    badge: "Kostenlos / Open Source / Nativ für macOS",
    titleLead: "Temperatur im Blick.",
    titleHighlight: "Lüfter nach Bedarf.",
    subtitle:
      "FanBar zeigt Temperaturen und Lüfterdrehzahlen direkt in der Mac-Menüleiste. Stellen Sie eine feste Drehzahl ein oder passen Sie die Lüfterkurve an. FanBar ist kostenlos, quelloffen und läuft ab macOS 11 auf kompatiblen Macs mit Apple Silicon oder Intel.",
    primaryCta: "Für macOS laden",
    secondaryCta: "Auf GitHub ansehen",
    starCta: "FanBar auf GitHub einen Stern geben",
  },
  stats: [
    { value: "11+", label: "macOS Big Sur und neuer" },
    { value: "6", label: "Kühlmodi von Auto bis Extrem" },
    { value: "GPL-3.0", label: "Kostenlos und quelloffen, ohne Konto oder Werbung" },
    { value: "100%", label: "Der Versionen von Apple notarisiert" },
  ],
  testimonials: {
    heading: "Das sagen Mac-Nutzer",
    note: "Originalzitate von GitHub, Reddit, Bilibili und aus E-Mails.",
  },
  highlights: {
    heading: "Temperaturen messen und Lüfter steuern",
    items: {
      status: {
        title: "Werte in der Menüleiste",
        description: "Zeigen Sie das App-Symbol, die CPU-Temperatur und die mittlere Lüfterdrehzahl einzeln, nebeneinander oder übereinander an.",
      },
      icons: {
        title: "Sechs Menüleistensymbole",
        description: "Wählen Sie ein Symbol, das sich passend zur Lüfterdrehzahl dreht und beim Stillstand langsam ausläuft.",
      },
      widget: {
        title: "Schreibtisch-Widget",
        description: "Ab macOS 14 zeigt das Widget Lüfterdrehzahl, CPU-Temperatur und Kühlmodus. macOS bestimmt das Aktualisierungsintervall.",
      },
      live: {
        title: "Messwerte in Echtzeit",
        description: "Sehen Sie Drehzahl und Drehzahlbereich pro Lüfter sowie den Temperaturverlauf der letzten zehn Minuten.",
      },
      resources: {
        title: "Auslastung auf einen Blick",
        description: "CPU, GPU, Arbeitsspeicher und Laufwerk in einer Übersicht mit Farben und Text. Der Laufwerkstatus richtet sich nach dem freien Speicherplatz.",
      },
      modes: {
        title: "Sechs Kühlmodi",
        description: "Überlassen Sie die Steuerung macOS, halten Sie eine feste Drehzahl oder wählen Sie Leise, Ausgewogen, Leistung oder Extrem.",
      },
      curves: {
        title: "Anpassbare Lüfterkurven",
        description: "Legen Sie für jedes Profil fest, wie die Lüfter auf Temperaturänderungen reagieren.",
      },
      source: {
        title: "Wählbare Temperaturquelle",
        description: "Verwenden Sie die Temperatur von CPU, GPU oder SSD. Ist ein Sensor nicht verfügbar, verwendet FanBar eine verfügbare Ersatzquelle.",
      },
      alerts: {
        title: "Temperaturwarnungen",
        description: "Wählen Sie eine Warntemperatur von 60 bis 105 °C und einen Hinweiston. Bei Bedarf wechseln Sie mit einem Klick zu maximaler Kühlung.",
      },
      automation: {
        title: "Befehlszeile und Raycast",
        description: "Installieren Sie fanbar in den Einstellungen. In Terminal, Skripten oder Raycast können Sie den Status abfragen, Profile wechseln und eine feste Drehzahl einstellen.",
      },
      log: {
        title: "CSV-Protokoll",
        description: "Zeichnen Sie Temperaturen, Lüfterdrehzahlen und den aktuellen Modus alle 2 bis 60 Sekunden in einer CSV-Datei auf.",
      },
      safe: {
        title: "Steuerung innerhalb der Hardwaregrenzen",
        description: "FanBar hält die Drehzahlgrenzen jedes Lüfters ein und versucht, beim Beenden, bei Verbindungsverlust oder bei einem Dienstfehler an macOS zurückzugeben.",
      },
      language: {
        title: "Acht Sprachen",
        description: "Deutsch, English, 简体中文, 繁體中文, 日本語, Русский, Français und 한국어. Die Sprache lässt sich ohne Neustart wechseln.",
      },
    },
  },
  trust: {
    heading: "Manuelle Steuerung erst nach Ihrer Freigabe.",
    body: "Standardmäßig steuert macOS die Lüfter. Für die manuelle Steuerung müssen Sie den signierten Steuerungsdienst ausdrücklich freigeben. FanBar erklärt beim ersten Start, wofür der Dienst gebraucht wird.",
    points: [
      "Temperaturen und Lüfterdrehzahlen lassen sich ohne Steuerungsdienst ablesen.",
      "Der Dienst liest Lüfterdaten und setzt Sollwerte nur innerhalb der Hardwaregrenzen.",
      "Profile können die Steuerung nach 15 Minuten, 30 Minuten oder einer Stunde an macOS zurückgeben.",
      "Apple notarisiert jede Version. Der Quellcode einschließlich des Steuerungsdienstes ist öffentlich.",
    ],
    cta: "Aufgaben und Rechte des Steuerungsdienstes (Englisch)",
  },
  screenshots: {
    heading: "FanBar in der Mac-Menüleiste",
    items: {
      popover: {
        alt: "FanBar-Menüleisten-Panel mit zwei Lüftern in englischer Sprache",
        title: "Menüleisten-Panel",
        description: "Sehen Sie Drehzahl, Temperatur und Auslastung und wechseln Sie den Kühlmodus. Die Abbildungen zeigen die englische Oberfläche.",
      },
      cooling: {
        alt: "FanBar-Lüfterkurve in den englischen Einstellungen",
        title: "Lüfterkurven",
        description: "Passen Sie für jedes Profil die Lüfterdrehzahl an die gemessene Temperatur an.",
      },
      menubar: {
        alt: "Englische FanBar-Einstellungen mit Vorschau der Menüleistenanzeige",
        title: "Menüleisteneinstellungen",
        description: "Wählen Sie aus, welche Werte in der Menüleiste erscheinen, und prüfen Sie die Vorschau.",
      },
    },
  },
  howItWorks: {
    heading: "In drei Schritten zur manuellen Steuerung",
    guideCta: "Handbuch zur Einrichtung lesen",
    homebrew: {
      heading: "Mit Homebrew installieren",
      description: "Der offizielle Tap installiert die signierte und notarisierte Universalversion für Apple Silicon und Intel.",
      note: "FanBar schon per DMG installiert? Beenden Sie die App und verschieben Sie /Applications/FanBar.app in den Papierkorb, bevor Sie sie mit Homebrew installieren.",
    },
    steps: [
      { step: "01", title: "FanBar öffnen", description: "Lesen Sie Temperatur und Lüfterdrehzahl direkt in der Menüleiste ab." },
      { step: "02", title: "Dienst einmalig freigeben", description: "Erlauben Sie beim ersten Moduswechsel den Dienst in macOS. Zum Ablesen der Messwerte ist keine Freigabe nötig." },
      { step: "03", title: "Modus wählen", description: "Wählen Sie ein Profil oder eine feste Drehzahl. Über Auto können Sie jederzeit zu macOS zurückkehren." },
    ],
  },
  faq: {
    heading: "Häufige Fragen",
    body: "Unterstützte Macs, Berechtigungen und Lüftersteuerung.",
    items: [
      {
        question: "Was ist FanBar?",
        answer: "FanBar ist eine kostenlose Open-Source-App für die Mac-Menüleiste. Sie zeigt Temperaturen von CPU, GPU, SSD und Akku sowie Lüfterdrehzahlen an. Standardmäßig steuert macOS die Lüfter. Bei Bedarf können Sie einen manuellen Modus wählen und jederzeit wieder zu Auto zurückkehren.",
      },
      {
        question: "Ist FanBar kostenlos und brauche ich ein Konto?",
        answer: "FanBar ist kostenlos und erfordert weder Konto noch Abo. Die App enthält keine Werbung. Apple-notarisierte Versionen finden Sie unter GitHub Releases. Der Quellcode einschließlich des Steuerungsdienstes steht unter GPL-3.0. Der Name FanBar und das App-Symbol sind von der Lizenz ausgenommen.",
      },
      {
        question: "Welche Macs und macOS-Versionen werden unterstützt?",
        answer: "FanBar läuft ab macOS 11 Big Sur auf Macs mit Apple Silicon oder Intel, sofern AppleSMC lesbare Lüfterdaten liefert. Das Schreibtisch-Widget benötigt macOS 14 oder neuer. Der Steuerungsdienst verwendet SMAppService ab macOS 13 und launchd unter macOS 11 und 12.",
      },
      {
        question: "Benötigt FanBar Administratorrechte oder einen Hilfsdienst?",
        answer: "Nur die manuelle Lüftersteuerung benötigt eine Freigabe. Danach kommuniziert FanBar über eine privilegierte XPC-Verbindung mit dem signierten FanBarHelper. Der Dienst liest Lüfterdaten, setzt begrenzte Sollwerte und gibt die Steuerung an macOS zurück. Er erlaubt keine beliebigen SMC-Schreibvorgänge.",
      },
      {
        question: "Welche Temperaturen und Lüfterdrehzahlen kann ich ablesen?",
        answer: "FanBar zeigt CPU- und GPU-Temperaturen sowie SSD- und Akkutemperaturen, wenn die Sensoren verfügbar sind. Pro Lüfter sehen Sie die aktuelle Drehzahl und den zulässigen Bereich. Die Warnschwelle für CPU oder GPU lässt sich von 60 bis 105 °C einstellen und liegt standardmäßig bei 90 °C.",
      },
      {
        question: "Welche Kühlmodi bietet FanBar?",
        answer: "Auto überlässt die Lüfter macOS. Alternativ wählen Sie eine feste Drehzahl oder eines der vier Profile Leise, Ausgewogen, Leistung und Extrem. Jedes Profil hat eine anpassbare Lüfterkurve und lässt sich im Menüleisten-Panel anzeigen. Die Rückkehr zu Auto ist nach 15 Minuten, 30 Minuten oder einer Stunde möglich.",
      },
      {
        question: "Kann ich FanBar über Terminal, Skripte oder Raycast steuern?",
        answer: "Ja. Ab FanBar 0.7.0 können Sie das Werkzeug fanbar unter Einstellungen → Allgemein installieren. Nutzen Sie fanbar status für Messwerte, fanbar preset set performance für das Leistungsprofil, fanbar mode fixed 3000 für eine feste Drehzahl und fanbar mode auto für die Rückkehr zu Auto. --json gibt JSON aus und --hold hält den Modus bis zum nächsten Wechsel. FanBar kann auch Raycast-Skriptbefehle einrichten. Moduswechsel erfordern den freigegebenen Steuerungsdienst.",
      },
      {
        question: "Was passiert bei einem Fehler oder wenn ich die App beende?",
        answer: "FanBar begrenzt die Sollwerte auf den gemeldeten Hardwarebereich jedes Lüfters. Nach Ablauf eines Profils, beim Beenden, bei einer unterbrochenen Verbindung oder bei einem Dienstfehler versucht FanBar, die automatische Steuerung durch macOS wiederherzustellen.",
      },
      {
        question: "Welche Sprachen unterstützt FanBar?",
        answer: "Deutsch, Englisch, vereinfachtes und traditionelles Chinesisch, Japanisch, Russisch, Französisch und Koreanisch. Wählen Sie unter Einstellungen → Allgemein → Sprache die Systemsprache oder eine der unterstützten Sprachen. Die Änderung wird sofort übernommen.",
      },
    ],
  },
  finalCta: {
    heading: "FanBar für Ihren Mac herunterladen",
    body: "Wählen Sie die Version für Apple Silicon, Intel oder beide Chiptypen. Alle Varianten sind kostenlos und von Apple notarisiert.",
    primaryCta: "DMG herunterladen",
    secondaryCta: "Auf GitHub ansehen",
    caption: "macOS 11+ / Apple Silicon und Intel / DMG und Homebrew",
    latest: "Aktuelle Version: FanBar {version} vom {date}",
    latestLink: "Neuerungen (Englisch)",
    starCta: "FanBar auf GitHub einen Stern geben",
  },
  footer: {
    copyright: "FanBar / GPL-3.0",
    github: "GitHub",
    releases: "Versionshinweise (Englisch)",
    contact: "Kontakt",
    feedback: "Schreiben Sie uns, wenn Sie eine Frage, einen Vorschlag oder ein Problem mit FanBar haben.",
    reportBug: "Fehler melden",
    donate: "FanBar unterstützen",
    donateWhy: "Bei den Kosten für Signierung und Updates helfen",
  },
  promo: {
    eyebrow: "Eine weitere Mac-App vom selben Entwickler",
    name: "Framecho",
    tagline: "Bildschirmaufnahmen, Screenshots und Videoschnitt für macOS. Die Grundfunktionen sind kostenlos und ohne Wasserzeichen.",
    cta: "Framecho ansehen",
    toastLead: "Der FanBar-Download wurde gestartet",
    toastBody: "Framecho ist die App desselben Entwicklers für Bildschirmaufnahmen und Screenshots.",
    toastCta: "Framecho ansehen",
    dismiss: "Schließen",
  },
};
