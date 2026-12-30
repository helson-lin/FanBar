/// German copy keyed by the English text at each localized call site.
/// Split by surface to keep the catalogs small without changing lookup behavior.
enum GermanCatalog {
    static func text(for english: String) -> String? {
        strings[english]
    }

    static let strings = interfaceStrings
        .merging(compatibilityStrings) { _, translated in translated }
        .merging(settingsStrings) { _, translated in translated }
        .merging(controlStrings) { _, translated in translated }
        .merging(usageStatisticsStrings) { _, translated in translated }

    static let interfaceStrings: [String: String] = [
        "Email feedback": "Feedback per E-Mail",
        "Changes made in the menu apply to that session only.":
            "Änderungen im Menü gelten nur für die aktuelle Sitzung.",
        "If nothing changes, once more after the hand-back. With the panel open, it shows there instead.":
            "Ohne Änderung folgt ein weiterer Hinweis nach der Rückgabe. Bei geöffnetem Panel erscheint er dort.",
        "Launch at login": "Bei der Anmeldung öffnen",
        "Startup preset": "Startprofil",
        "Applied each time FanBar starts": "Wird bei jedem Start von FanBar angewendet",
        "Switching modes later won't change this setting.":
            "Ein späterer Moduswechsel ändert diese Einstellung nicht.",
        "None (Automatic)": "Keines (Automatisch)",
        "Startup preset will also reset to None (Automatic).":
            "Das Startprofil wird ebenfalls auf „Keines (Automatisch)“ zurückgesetzt.",
        "Manual modes last": "Dauer manueller Modi",
        "Notify me when it gets too hot": "Bei Überhitzung benachrichtigen",
        "Once per hot spell": "Einmal pro Hitzephase",
        "One minute before, with a button to extend":
            "Eine Minute vorher, mit Schaltfläche zum Verlängern",
        "Remind before hand-back": "Vor Rückgabe erinnern",
        "Resets after cooling down. The panel shows the same warning.":
            "Wird nach dem Abkühlen zurückgesetzt. Das Panel zeigt dieselbe Warnung.",
        "Switch presets, set a fixed speed, see temperatures":
            "Profile wechseln, feste Drehzahl setzen, Temperaturen prüfen",
        "Then macOS takes over": "Danach übernimmt macOS",
        "%d days recorded": "%d Tage aufgezeichnet",
        "%d days": "%d Tage",
        "1 day recorded": "1 Tag aufgezeichnet",
        "About %@ a day, never cleaned up": "Etwa %@ pro Tag, keine Bereinigung",
        "Can’t write. Retrying in %d min": "Schreiben fehlgeschlagen. Neuer Versuch in %d Min.",
        "Can’t write. Retrying shortly": "Schreiben fehlgeschlagen. Neuer Versuch in Kürze",
        "Change Location…": "Speicherort ändern…",
        "Change anytime": "Jederzeit änderbar",
        "Change…": "Ändern…",
        "Compare changes over months": "Veränderungen über Monate vergleichen",
        "Custom": "Eigene",
        "Daily": "Täglich",
        "Each time FanBar starts": "Bei jedem Start von FanBar",
        "Every %d s": "Alle %d s",
        "Everyday": "Alltag",
        "Forever": "Unbegrenzt",
        "History": "Verlauf",
        "Keep %d days": "%d Tage behalten",
        "Keep forever": "Unbegrenzt behalten",
        "Keep": "Aufbewahren",
        "Keeps temperatures and fan speeds so you can see when your Mac got hot":
            "Speichert Temperaturen und Lüfterdrehzahlen, damit Sie sehen, wann Ihr Mac heiß wurde",
        "Leave it on and look back anytime": "Aktiviert lassen und jederzeit nachsehen",
        "Long term": "Langfristig",
        "New file": "Neue Datei",
        "Open Spreadsheet": "Tabelle öffnen",
        "Opens the current file in Numbers or Excel":
            "Öffnet die aktuelle Datei in Numbers oder Excel",
        "Paused": "Pausiert",
        "Recommended": "Empfohlen",
        "Record temperature history": "Temperaturverlauf aufzeichnen",
        "Recording mode": "Aufzeichnungsmodus",
        "Recording": "Aufzeichnung läuft",
        "Retry": "Erneut versuchen",
        "Save location": "Speicherort",
        "Stays on this Mac · Saved as a spreadsheet for Numbers or Excel":
            "Bleibt auf diesem Mac · Tabelle für Numbers oder Excel",
        "Stays on this Mac": "Bleibt auf diesem Mac",
        "Troubleshooting": "Fehlerbehebung",
        "Uses up to about %@": "Belegt bis zu ca. %@",
        "When fans get loud or your Mac runs hot": "Wenn Lüfter laut werden oder der Mac heiß läuft",
        "No fan data": "Keine Lüfterdaten",
        "This Mac may have no fans, or macOS doesn't report them.":
            "Dieser Mac hat evtl. keine Lüfter oder macOS meldet keine.",
        "Fans return to macOS on disconnect, sleep, or a failed write.":
            "Bei Trennung, Ruhezustand oder Schreibfehler übernimmt wieder macOS.",
        "1 fan": "1 Lüfter",
        "%d fans": "%d Lüfter",
        "It follows your Menu Bar settings.": "Folgt den Menüleisten-Einstellungen.",
        "Panels": "Panel",
        "Fan Speed": "Lüfterdrehzahl",
        "CPU usage": "CPU-Auslastung",
        "Memory usage": "Speicherauslastung",
        "MEM": "RAM",
        "GPU usage": "GPU-Auslastung",
        "Each item appears separately; ⌘-drag to reorder. Click to open the panel; CPU, Memory & GPU highlight that resource.":
            "Jeder Eintrag steht einzeln; mit ⌘-Ziehen neu ordnen. "
            + "Ein Klick öffnet das Panel; CPU, Speicher & GPU heben die Ressource hervor.",
        "CPU average": "CPU Ø",
        "CPU avg": "CPU Ø",
        "CPU max": "CPU max.",
        "CPU (GPU unavailable)": "CPU (GPU nicht verfügbar)",
        "CPU alerts use the average temperature; the highest-temperature trace shows peaks.":
            "CPU-Warnungen nutzen die Durchschnittstemperatur; die Höchstwertkurve zeigt Spitzen.",
        "Alert %d°": "Warnung %d°",
        "Click it to open this panel": "Klicken, um dieses Panel zu öffnen",
        "Default %@. The panel and the curve's alert line use the same value.":
            "Standard %@. Panel und Warnlinie der Kurve nutzen denselben Wert.",
        "Look for this in the menu bar": "Halten Sie in der Menüleiste danach Ausschau",
        "Max %d%%": "Max. %d%%",
        "On the right: this Mac’s live readings.": "Rechts: aktuelle Messwerte dieses Macs.",
        "See at a glance whether the fans are fine": "Auf einen Blick sehen, ob die Lüfter in Ordnung sind",
        "Stay on Auto day to day; switch to a preset or a fixed speed, and back, at any time.":
            "Nutzen Sie im Alltag „Automatisch“; Sie können jederzeit zu einem Profil "
            + "oder einer festen Drehzahl wechseln und zurückkehren.",
        "Stopped · target 0 RPM": "Angehalten · Ziel 0 U/min",
        "Switching modes needs one-time permission":
            "Für Moduswechsel ist eine einmalige Freigabe erforderlich",
        "Take over only when you need to": "Übernehmen Sie nur bei Bedarf",
        "Temperatures and fan speeds work without it.":
            "Temperaturen und Lüfterdrehzahlen funktionieren auch ohne.",
        "The panel says how the fans are and who controls them, and warns you when it gets too hot.":
            "Das Panel zeigt Zustand und Steuerung der Lüfter und warnt bei Überhitzung.",
        "Stopped": "Angehalten",
        "FanBar in control": "FanBar steuert",
        "macOS in control": "macOS steuert",
        "Fans normal": "Lüfter normal",
        "Following %@ at %@": "Folgt %@ bei %@",
        "Switch to %@": "Zu %@ wechseln",
        "%@ is at %d°, past its %d° limit.": "%@ liegt bei %d°, über dem Grenzwert von %d°.",
        " macOS is in control and may be throttling.": " macOS steuert und drosselt möglicherweise.",
        "Low speed": "Niedrig",
        "Medium speed": "Mittel",
        "High speed": "Hoch",
        "Min %@": "Min. %@",
        "Max %@": "Max. %@",
        "%@ RPM, %@, range %@ to %@": "%@ U/min, %@, Bereich %@ bis %@",
        "Memory %@": "Speicher %@",
        "%@ total": "%@ gesamt",
        "Startup disk": "Startvolume",
        "Space low": "Wenig Platz",
        "Almost full": "Fast voll",
        "%@ used": "%@ belegt",
        "free": "frei",
        "%@ free": "%@ frei",
        "Hide disk details": "Laufwerksdetails ausblenden",
        "Show disk details": "Laufwerksdetails einblenden",
        "Disks · %d": "Laufwerke · %d",
        " · External": " · Extern",
        "%@ free of %@": "%@ frei von %@",
        "High": "Hoch",
        "Very high": "Sehr hoch",
        "Wired": "Reserviert",
        "Other": "Sonstiges",
        "Cache": "Cache",
        "Comp.": "Kompr.",
        "CPU highest temperature": "CPU-Höchsttemperatur",
        "CPU average %@ · highest %@": "CPU Ø %@ · max. %@",
        "Also includes bounded launch, approval, XPC, and control events from the last 24 hours and sanitized crash " +
            "summaries. Files stay local until you confirm upload.":
            "Enthält auch begrenzte Start-, Freigabe-, XPC- und Steuerungsereignisse der letzten 24 Stunden "
            + "sowie bereinigte Absturzberichte. Dateien bleiben bis zur Bestätigung lokal.",
        "If FanBar cannot open, run the supplied FanBar-Diagnostics.command to export diagnostics without starting " +
            "the app.":
            "Wenn FanBar nicht startet, führen Sie FanBar-Diagnostics.command aus, "
            + "um Diagnosedaten ohne App-Start zu exportieren.",
        "More": "Mehr",
        "Upload diagnostic logs…": "Diagnoseprotokolle hochladen…",
        "Upload diagnostic logs": "Diagnoseprotokolle hochladen",
        "Help investigate missing temperatures and sensor failures. Collection only reads information and does not " +
            "adjust fans.":
            "Helfen Sie bei der Untersuchung fehlender Temperaturen und Sensorfehler. "
            + "Es wird nur gelesen; Lüfter werden nicht verstellt.",
        "Includes device versions, recent samples (up to one minute), sensor probes, data formats and raw bytes, " +
            "fallback results, and error codes.":
            "Enthält Geräteversionen, aktuelle Messwerte (bis zu einer Minute), Sensortests, "
            + "Datenformate und Rohbytes, Fallback-Ergebnisse und Fehlercodes.",
        "Excludes serial numbers, usernames, file paths, process lists, and system logs.":
            "Ohne Seriennummern, Benutzernamen, Dateipfade, Prozesslisten und Systemprotokolle.",
        "View log details": "Protokolldetails anzeigen",
        "Collecting diagnostics…": "Diagnosedaten werden erfasst…",
        "Uploaded. Share the diagnostic ID with the developer.":
            "Hochgeladen. Teilen Sie die Diagnose-ID mit dem Entwickler.",
        "Copy diagnostic ID": "Diagnose-ID kopieren",
        "Logs are visible only to administrators, excluded from public compatibility statistics, and retained online " +
            "for 90 days. Withdraw them below.":
            "Protokolle sind nur für Administratoren sichtbar, nicht Teil öffentlicher Statistiken "
            + "und werden 90 Tage online gespeichert. Unten widerrufbar.",
        "Cloud restore points may retain data for up to 30 more days. Cloudflare processes network metadata to " +
            "deliver the service.":
            "Cloud-Wiederherstellungspunkte können Daten bis zu 30 weitere Tage speichern. "
            + "Cloudflare verarbeitet Netzwerk-Metadaten für den Betrieb.",
        "I agree to upload these diagnostic logs for troubleshooting":
            "Ich stimme dem Hochladen dieser Diagnoseprotokolle zur Fehlerbehebung zu",
        "Fetch upload rules": "Upload-Regeln abrufen",
        "Diagnostic history and withdrawal": "Diagnoseverlauf und Widerruf",
        "Retry upload": "Upload erneut versuchen",
        "Withdraw": "Widerrufen",
        "Export logs…": "Protokolle exportieren…",
        "External drive temperature": "Externe Laufwerkstemperatur",
        "External drive": "Externes Laufwerk",
        "Find external drives again": "Externe Laufwerke erneut suchen",
        "Reading external drive temperature…": "Externe Laufwerkstemperatur wird gelesen…",
        "Finding external drives…": "Externe Laufwerke werden gesucht…",
        "No external drives found": "Keine externen Laufwerke gefunden",
        "Choose an external drive": "Externes Laufwerk wählen",
        "Could not read the temperature of %@": "Temperatur von %@ konnte nicht gelesen werden",
        "Add %@": "%@ hinzufügen",
        "Alerts": "Warnungen",
        "All modules are shown · drag a menu bar reading here to hide it":
            "Alle Module sichtbar · Menüleisten-Wert hierher ziehen zum Ausblenden",
        "All modules shown · drag out of the preview to hide":
            "Alle Module sichtbar · aus der Vorschau ziehen zum Ausblenden",
        "Applies to items without an override": "Gilt für Einträge ohne eigene Vorgabe",
        "Average RPM across all readable fans.": "Durchschnittliche U/min aller lesbaren Lüfter.",
        "Click a module for details or removal; drag in the preview to reorder.":
            "Modul anklicken für Details oder Entfernen; in der Vorschau ziehen zum Sortieren.",
        "Custom style for this item": "Eigener Stil für diesen Eintrag",
        "Default style": "Standardstil",
        "Defaults": "Standard",
        "Drag directly to reorder": "Zum Sortieren direkt ziehen",
        "Drag into panel, or click to add": "Ins Panel ziehen oder zum Hinzufügen klicken",
        "Drag to reorder, or drop top/bottom to stack (max 2). Click to edit below, or drag modules up.":
            "Ziehen zum Sortieren oder oben/unten stapeln (max. 2). "
            + "Unten bearbeiten per Klick oder Module hochziehen.",
        "Drag to arrange or stack · Click to edit": "Ziehen zum Ordnen/Stapeln · Klicken zum Bearbeiten",
        "Drag up to show, or click to add": "Hochziehen zum Anzeigen oder klicken",
        "Drop onto top or bottom half to stack": "Auf obere oder untere Hälfte ziehen zum Stapeln",
        "Drop here": "Hier ablegen",
        "Got it": "Verstanden",
        "Hidden modules": "Ausgeblendete Module",
        "Shows the percentage of installed memory in use.":
            "Zeigt den belegten Anteil des installierten Arbeitsspeichers.",
        "Left": "Links",
        "Move Earlier": "Nach vorne",
        "Move Later": "Nach hinten",
        "Move left": "Nach links",
        "Move right": "Nach rechts",
        "No modules shown · monitoring area hidden": "Keine Module sichtbar · Überwachung ausgeblendet",
        "Own column": "Eigene Spalte",
        "Privacy & Feedback": "Datenschutz & Feedback",
        "Reads live graphics core load from macOS.": "Liest die Live-Grafiklast von macOS.",
        "Reads native macOS NVMe SMART temperature every 30 s.":
            "Liest die native macOS-NVMe-SMART-Temperatur alle 30 s.",
        "Reads whole-system power (PSTR) from SMC every 2 s.":
            "Liest die Gesamtleistung (PSTR) alle 2 s vom SMC.",
        "Remove": "Entfernen",
        "Reset to default": "Auf Standard zurücksetzen",
        "Right": "Rechts",
        "Run & Safety Policy": "Betrieb & Sicherheit",
        "Samples overall performance and efficiency core load every 2 s.":
            "Misst die Last von P- und E-Kernen alle 2 s.",
        "Set Active": "Aktivieren",
        "Stacked with %@": "Gestapelt mit %@",
        "Synced with the alert line on the Fan Speed curve":
            "Synchron mit der Warnlinie der Lüfterkurve",
        "Unstack": "Stapel lösen",
        "Usage statistics off": "Nutzungsstatistik aus",
        "Usage statistics on": "Nutzungsstatistik an",
        "Uses the highest reading across all CPU cores.":
            "Zeigt den höchsten Wert aller CPU-Kerne.",
        "Using default style": "Standardstil wird verwendet",
        "Whole-system power (PSTR) is unavailable on this Mac and hidden.":
            "Die Gesamtleistung (PSTR) ist auf diesem Mac nicht verfügbar und ausgeblendet.",
        "With Startup Disk hidden, the panel won't warn when space runs low.":
            "Ohne „Startvolume“ warnt das Panel nicht bei knappem Speicherplatz.",
        "fanbar installed": "fanbar installiert",
        "· macOS control": "· macOS steuert",
    ]
}
