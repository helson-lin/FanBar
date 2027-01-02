extension GermanCatalog {
    static let controlStrings: [String: String] = [
        "Power %d watts": "Leistung %d Watt",
        "Whole-system power from the System Management Controller, updated every 2 seconds":
            "Gesamtleistung vom System Management Controller, alle 2 Sekunden aktualisiert",
        "The fan holds a fixed speed": "Der Lüfter hält eine feste Drehzahl",
        "restores in %@": "Rückgabe in %@",
        "%d cores": "%d Kerne",
        "App": "App",
        "CPU usage per core": "CPU-Auslastung pro Kern",
        "Controlled by macOS": "Von macOS gesteuert",
        "Now": "Jetzt",
        "That RPM is outside the fans' supported range":
            "Diese Drehzahl liegt außerhalb des unterstützten Bereichs",
        "The fan control service did not respond. Reauthorize it or restart FanBar.":
            "Der Steuerdienst hat nicht geantwortet. Geben Sie ihn erneut frei oder starten Sie FanBar neu.",
        "The hub turns solid while FanBar controls the fans. None hides the icon.":
            "Die Nabe füllt sich, solange FanBar steuert. „Ohne“ blendet das Symbol aus.",
        "The icon spins with the fans and coasts to a stop when they halt.":
            "Das Symbol dreht mit den Lüftern mit und läuft bei Stillstand aus.",
        "The menu panel shows up to two presets. Uncheck one to choose another.":
            "Das Panel zeigt höchstens zwei Profile. Deaktivieren Sie eines, um ein anderes zu wählen.",
        "This Mac did not return readable fan data.": "Dieser Mac lieferte keine lesbaren Lüfterdaten.",
        "This Mac does not support SMC key %@ (error %d).":
            "Dieser Mac unterstützt den SMC-Schlüssel %@ nicht (Fehler %d).",
        "This Mac's SMC has no fan mode key (F0Md/F0md/FS!), so manual fan control is unavailable":
            "Das SMC dieses Macs hat keinen Lüftermodus-Schlüssel (F0Md/F0md/FS!); "
            + "manuelle Steuerung ist nicht verfügbar",
        "Timed out unlocking system mode for fan %d":
            "Zeitüberschreitung beim Freigeben des Systemmodus für Lüfter %d",
        "Timer ended; macOS automatic control restored":
            "Timer abgelaufen; automatische macOS-Steuerung wiederhergestellt",
        "Unable to connect to AppleSMC (error %d).": "Verbindung zu AppleSMC fehlgeschlagen (Fehler %d).",
        "Unable to connect to AppleSMC with privileges (%d)":
            "Privilegierte Verbindung zu AppleSMC fehlgeschlagen (%d)",
        "Unable to connect to the fan control service":
            "Verbindung zum Lüfter-Steuerdienst fehlgeschlagen",
        "Unable to enable %@ curve: %@": "%@-Kurve konnte nicht aktiviert werden: %@",
        "Unable to read fan %d": "Lüfter %d konnte nicht gelesen werden",
        "Unable to read the fan count": "Lüfteranzahl konnte nicht gelesen werden",
        "Unable to register control service: %@": "Steuerdienst konnte nicht registriert werden: %@",
        "Unable to run the system service command: %@":
            "Systemdienstbefehl konnte nicht ausgeführt werden: %@",
        "An unsigned FanBar build can't install the control service":
            "Ein unsignierter FanBar-Build kann den Steuerdienst nicht installieren",
        "Unable to update login item: %@": "Anmeldeobjekt konnte nicht aktualisiert werden: %@",
        "Unable to write %@ (error %d).": "%@ konnte nicht geschrieben werden (Fehler %d).",
        "Unknown cooling preset": "Unbekanntes Kühlprofil",
        "Use custom actions to adjust temperature or fan speed":
            "Eigene Aktionen nutzen, um Temperatur oder Drehzahl zu steuern",
        "Used in Finder, Launchpad, and the menu bar panel.":
            "Wird in Finder, Launchpad und dem Menüleisten-Panel verwendet.",
        "Waiting for approval · Open Settings": "Wartet auf Freigabe · Einstellungen öffnen",
        "Waiting for control service approval": "Wartet auf Freigabe des Steuerdiensts",
        "Welcome to FanBar": "Willkommen bei FanBar",
        "Your curves are saved and apply once the service is available. %@.":
            "Ihre Kurven sind gespeichert und gelten, sobald der Dienst verfügbar ist. %@.",
        "≈ %@ RPM": "≈ %@ U/min",
        "Select a preset to edit its curve; Control-click it for more actions. “Show in menu” adds up to two to the " +
            "panel.":
            "Profil wählen, um die Kurve zu bearbeiten; Control-Klick für weitere Aktionen. "
            + "„Im Menü zeigen“ fügt bis zu zwei ins Panel ein.",
        "You can have up to six custom presets. Delete one to create another.":
            "Bis zu sechs eigene Profile sind möglich. Löschen Sie eines, um ein neues zu erstellen.",
        "Preset name": "Profilname",
        "%@. The previous name was kept.": "%@. Der bisherige Name wurde beibehalten.",
        "New…": "Neu…",
        "New Preset": "Neues Profil",
        "Up to six custom presets": "Bis zu sechs eigene Profile",
        "Limit reached": "Limit erreicht",
        "Create your own preset": "Eigenes Profil erstellen",
        "Delete one to create another": "Eines löschen, um ein neues anzulegen",
        "Give editing, gaming or meetings their own temperature curve, and add it to the menu panel.":
            "Erstellen Sie eigene Kurven für Schnitt, Gaming oder Meetings und zeigen Sie sie im Panel.",
        "Start from any preset's curve, then adjust it":
            "Mit einer vorhandenen Profilkurve starten und anpassen",
        "Copy any preset's curve": "Beliebige Profilkurve kopieren",
        "Duplicate as Custom Preset": "Als eigenes Profil duplizieren",
        "Rename…": "Umbenennen…",
        "Change Icon": "Symbol ändern",
        "Duplicate": "Duplizieren",
        "Delete…": "Löschen…",
        "Delete “%@”?": "„%@“ löschen?",
        "Its curve is deleted too. This can't be undone.":
            "Die zugehörige Kurve wird ebenfalls gelöscht. Dies lässt sich nicht rückgängig machen.",
        "This preset is in use. FanBar will switch to Balanced.":
            "Dieses Profil wird verwendet. FanBar wechselt zu „Ausgewogen“.",
        "Delete": "Löschen",
        "Name": "Name",
        "Start from": "Ausgangskurve",
        "Create": "Erstellen",
        "Favorite": "Favorit",
        "Night": "Nacht",
        "Eco": "Eco",
        "Meetings": "Meetings",
        "Gaming": "Gaming",
        "Video editing": "Videoschnitt",
        "Building": "Build",
        "Computing": "Berechnung",
        "Hot": "Heiß",
        "External display": "Externes Display",
        "Work": "Arbeit",
        "Enter a name": "Namen eingeben",
        "Names can be up to %d characters": "Namen dürfen höchstens %d Zeichen lang sein",
        "A preset named “%@” already exists": "Ein Profil namens „%@“ existiert bereits",
        "Custom %d": "Eigenes Profil %d",
        " Copy": " Kopie",
        "More actions": "Weitere Aktionen",
        "FanBar wants to install the fanbar command in /usr/local/bin.":
            "FanBar möchte den Befehl „fanbar“ in /usr/local/bin installieren.",
        "FanBar wants to remove the fanbar command from /usr/local/bin.":
            "FanBar möchte den Befehl „fanbar“ aus /usr/local/bin entfernen.",
        "Could not install the command-line tool: %@":
            "Befehlszeilenwerkzeug konnte nicht installiert werden: %@",
        "Could not remove the command-line tool: %@":
            "Befehlszeilenwerkzeug konnte nicht entfernt werden: %@",
        "Command-line tool": "Befehlszeilenwerkzeug",
        "Lets Terminal and scripts switch modes and read status with the fanbar command.":
            "Erlaubt Terminal und Skripten, mit „fanbar“ Modi zu wechseln und den Status zu lesen.",
        "Move FanBar to the Applications folder before installing the command-line tool.":
            "Bewegen Sie FanBar vor der Installation in den Ordner „Programme“.",
        "Installed at /usr/local/bin/fanbar.": "Installiert unter /usr/local/bin/fanbar.",
        "/usr/local/bin/fanbar points to another copy of FanBar. Update it to use this one.":
            "/usr/local/bin/fanbar verweist auf eine andere FanBar-Kopie. "
            + "Aktualisieren Sie den Link für diese Version.",
        "/usr/local/bin/fanbar is used by another file, which FanBar will not replace.":
            "/usr/local/bin/fanbar wird von einer anderen Datei genutzt und wird nicht ersetzt.",
        "Install…": "Installieren…",
        "Update Link…": "Link aktualisieren…",
        "Uninstall…": "Deinstallieren…",
        "Your shell finds %@ first, so it does not run this command. Remove it or reorder PATH.":
            "Ihre Shell findet zuerst %@ und führt diesen Befehl nicht aus. "
            + "Entfernen Sie die Datei oder passen Sie PATH an.",
        "/usr/local/bin is not on your shell's PATH, so the shell cannot find fanbar.":
            "/usr/local/bin liegt nicht im PATH Ihrer Shell, sodass „fanbar“ nicht gefunden wird.",
        "Show in Finder": "Im Finder zeigen",
        "Get Raycast…": "Raycast laden…",
        "Set Up in Raycast…": "In Raycast einrichten…",
        "Install Raycast to control FanBar from it.":
            "Installieren Sie Raycast, um FanBar darüber zu steuern.",
        "The scripts are in FanBar's Raycast folder. If Raycast does not list them yet: in its Settings › Extensions," +
            " click + › Add Script Directory, press ⌘⇧G and paste the path this button copies.":
            "Die Skripte liegen in FanBars Raycast-Ordner. Falls sie noch fehlen: "
            + "in Raycast unter Settings › Extensions auf + › Add Script Directory klicken, "
            + "⌘⇧G drücken und den kopierten Pfad einfügen.",
        "Could not prepare the Raycast scripts: %@":
            "Raycast-Skripte konnten nicht vorbereitet werden: %@",
        "Command Line & Automation": "Befehlszeile & Automatisierung",
        "%@ hands back to macOS in %@": "%@ gibt in %@ an macOS zurück",
        "After %@, %@ handed back to macOS": "Nach %@ wurde %@ an macOS zurückgegeben",
        "Couldn't read the %@ temperature; %@ handed back to macOS":
            "%@-Temperatur nicht lesbar; %@ an macOS zurückgegeben",
        "The Mac is going to sleep; macOS has the fans":
            "Der Mac geht in den Ruhezustand; macOS steuert die Lüfter",
        "The SMC is refusing fan writes for now; %@ handed back to macOS and FanBar will keep retrying":
            "Das SMC lehnt Lüfterbefehle vorerst ab; %@ wurde an macOS übergeben und FanBar versucht es weiter",
        "The SMC is refusing fan writes; %@ paused": "SMC lehnt Schreibzugriffe ab; %@ pausiert",
        "Common after sleep; usually clears in minutes. macOS runs the fans while FanBar retries.":
            "Tritt häufig nach dem Ruhezustand auf und löst sich meist in Minuten. "
            + "Während FanBar es weiter versucht, steuert macOS.",
        "The SMC is refusing fan writes for now; FanBar will keep retrying":
            "Das SMC lehnt Lüfterbefehle vorerst ab; FanBar versucht es weiter",
        "The SMC still refuses fan writes; restarting your Mac clears it":
            "Das SMC lehnt Befehle weiterhin ab; ein Neustart des Macs behebt dies",
        "FanBar couldn't retry the fan mode; macOS still controls the fans":
            "FanBar konnte den Modus nicht erneut setzen; macOS steuert weiter",
        "The fan control service never answered; macOS still controls the fans":
            "Der Steuerdienst hat nicht geantwortet; macOS steuert weiter",
        "%@ hands back to macOS in 1 minute": "%@ gibt in 1 Minute an macOS zurück",
        "The timer you set for %@ is almost up.": "Der Timer für %@ läuft gleich ab.",
        "%@ handed back to macOS": "%@ wurde an macOS zurückgegeben",
        "The timer you set for %@ ended; macOS now controls the fans.":
            "Der Timer für %@ ist abgelaufen; macOS steuert jetzt die Lüfter.",
        "For safety, macOS now controls the fans.": "Zur Sicherheit steuert jetzt macOS die Lüfter.",
        "Keep %@ more": "%@ verlängern",
        "Keep on": "Aktiv lassen",
        "Turn on again": "Erneut aktivieren",
        "Try again": "Erneut versuchen",
        "Choose %@–%@ RPM": "%@–%@ U/min wählen",
        "Fans keep their current speed": "Lüfter behalten ihre aktuelle Drehzahl",
        "The fans didn't respond; the fixed speed didn't apply":
            "Die Lüfter haben nicht reagiert; die feste Drehzahl wurde nicht übernommen",
        "Can't read the %@ temperature, so %@ can't start":
            "%@-Temperatur nicht lesbar; %@ kann nicht starten",
        "The fans didn't respond; %@ didn't start":
            "Die Lüfter haben nicht reagiert; %@ wurde nicht gestartet",
        "Couldn't hand back to macOS": "Rückgabe an macOS fehlgeschlagen",
        "Fan control unconfirmed": "Steuerung unbestätigt",
        "Can't reach the control service": "Steuerdienst nicht erreichbar",
        "macOS is still controlling the fans": "macOS steuert weiterhin die Lüfter",
        "Fans are still held at %@ RPM": "Lüfter bleiben bei %@ U/min",
        "Fans still follow %@": "Lüfter folgen weiterhin %@",
        "The last switch hasn't finished yet": "Der letzte Wechsel ist noch nicht abgeschlossen",
        "The control service stopped; %@ ended": "Steuerdienst beendet; %@ gestoppt",
        "FanBar no longer controls the fans. Open the panel to try again.":
            "FanBar steuert die Lüfter nicht mehr. Öffnen Sie das Panel für einen neuen Versuch.",
        "The control service is off": "Der Steuerdienst ist ausgeschaltet",
        "Error details": "Fehlerdetails",
        "Dismiss": "Schließen",
        "Turn on control service": "Steuerdienst aktivieren",
        "Change source": "Quelle ändern",
        "Include this when reporting a problem": "Bitte bei Problemberichten beifügen",
        "Copy": "Kopieren",
        "Extend": "Verlängern",
        "Keep %@ on for": "%@ beibehalten für",
        "Turn %@ on again for": "%@ erneut aktivieren für",
        "This Mac has no fan mode key, so fans can't be controlled manually. Temperatures and speeds still show.":
            "Dieser Mac hat keinen Lüftermodus-Schlüssel; manuelle Steuerung ist nicht möglich. "
            + "Temperaturen und Drehzahlen werden weiter angezeigt.",
        "Compatibility": "Kompatibilität",
        "Menu Bar Panel": "Menüleisten-Panel",
        "With no modules, the panel hides the monitoring area.":
            "Ohne Module blendet das Panel den Überwachungsbereich aus.",
        "Move Up": "Nach oben",
        "Move Down": "Nach unten",
        "Restore Defaults": "Standard wiederherstellen",
        "%@ moved to position %d": "%@ an Position %d verschoben",
        "Remove “%@”": "„%@“ entfernen",
        "Overall load, performance and efficiency cores":
            "Gesamtlast, Performance- und Effizienzkerne",
        "App, compressed and cached memory": "App-, komprimierter und Cache-Speicher",
        "Load and graphics memory": "Auslastung und Grafikspeicher",
        "Free space; expand to see every disk": "Freier Platz; ausklappen für alle Laufwerke",
        "%d processes for this user · 100%% is one core":
            "%d Prozesse dieses Benutzers · 100%% entspricht einem Kern",
        "Apps using the most CPU": "Apps mit höchster CPU-Last",
        "Hide app list": "App-Liste ausblenden",
        "Hide the apps using the most CPU": "Apps mit höchster CPU-Last ausblenden",
        "Measuring…": "Wird gemessen…",
        "Opens Activity Monitor": "Öffnet die Aktivitätsanzeige",
        "Show the apps using the most CPU": "Apps mit höchster CPU-Last anzeigen",
    ]
}
