extension GermanCatalog {
    static let compatibilityStrings: [String: String] = [
        "Waiting for the first sample": "Warten auf den ersten Messwert",
        "Writing failed. Check the folder’s permissions.":
            "Schreiben fehlgeschlagen. Prüfen Sie die Ordnerrechte.",
        "Reveal in Finder": "Im Finder zeigen",
        "Sampling interval": "Messintervall",
        "%d s": "%d s",
        "Logged Data": "Erfasste Daten",
        "Temperatures": "Temperaturen",
        "Fan speeds and mode": "Lüfterdrehzahlen und Modus",
        "Choose": "Auswählen",
        "Close": "Schließen",
        "Uploading…": "Wird hochgeladen…",
        "Confirm upload": "Upload bestätigen",
        "Public records": "Öffentliche Einträge",
        "Control tests restore system automatic control. Results are saved locally; retest after version changes.":
            "Steuerungstests stellen die macOS-Automatik wieder her. "
            + "Ergebnisse werden lokal gespeichert; nach Versionsänderungen erneut testen.",
        "Temperatures and Sensors": "Temperaturen und Sensoren",
        "Normal (no built-in battery)": "Normal (keine integrierte Batterie)",
        "This Mac has no built-in battery; battery temperature testing is not needed.":
            "Dieser Mac hat keine integrierte Batterie; ein Batterietest ist nicht nötig.",
        "Control results recorded": "Steuerungsergebnisse gespeichert",
        "Works on this Mac (user confirmed)": "Funktioniert auf diesem Mac (vom Benutzer bestätigt)",
        "Deselect all": "Alle abwählen",
        "Select all tested features": "Alle getesteten Funktionen wählen",
        "Local hands-on confirmation (optional)": "Eigene Bestätigung (optional)",
        "Not available: the automatic check shows this control could not run on this Mac.":
            "Nicht verfügbar: Laut automatischem Test lief diese Steuerung hier nicht.",
        "Select only if you have actually used the feature and confirmed it works. Uploaded as user confirmation; " +
            "automatic results stay unchanged.":
            "Nur wählen, wenn Sie die Funktion selbst erfolgreich genutzt haben. "
            + "Wird als Benutzerbestätigung hochgeladen; automatische Ergebnisse bleiben unverändert.",
        "I have used %@ on this Mac and confirmed it works":
            "Ich habe %@ auf diesem Mac genutzt und die Funktion bestätigt",
        "Upload report…": "Bericht hochladen…",
        "No control result yet. Click Check Again to test.":
            "Noch kein Ergebnis. Klicken Sie auf „Erneut prüfen“, um zu testen.",
        "Restore request accepted, but automatic mode was not confirmed by readback.":
            "Rückgabe angenommen, der Automatikmodus wurde aber beim Auslesen nicht bestätigt.",
        "Restoring system control failed: %@. Retry Restore System Control.":
            "Rückgabe fehlgeschlagen: %@. Versuchen Sie „Systemsteuerung wiederherstellen“ erneut.",
        "Control test cancelled. System automatic control restored.":
            "Steuerungstest abgebrochen. Automatische Systemsteuerung wiederhergestellt.",
        "Control test failed: %@. System automatic control restored.":
            "Steuerungstest fehlgeschlagen: %@. Automatische Systemsteuerung wiederhergestellt.",
        "Testing control and restoring system control…":
            "Steuerung wird getestet und Systemsteuerung wiederhergestellt…",
        "Control test finished; system automatic control restored. Review the results below.":
            "Steuerungstest beendet; Systemsteuerung wiederhergestellt. Prüfen Sie die Ergebnisse unten.",
        "Test fan control?": "Lüftersteuerung testen?",
        "Fan speed will change briefly to test manual control and the current cooling curve, then return to system " +
            "automatic control. Fan noise may change.":
            "Die Drehzahl ändert sich kurz, um manuelle Steuerung und Kühlkurve zu testen, "
            + "und kehrt dann zur Automatik zurück. Das Lüftergeräusch kann sich ändern.",
        "Start test": "Test starten",
        "Switch to system automatic control before testing.":
            "Vor dem Test zur automatischen Systemsteuerung wechseln.",
        "Restore system control": "Systemsteuerung wiederherstellen",
        "90 days online. Reviewed reports feed public counts; raw reports stay private. Cloudflare handles network " +
            "data.":
            "90 Tage online. Geprüfte Berichte fließen in öffentliche Zählungen ein; "
            + "Rohdaten bleiben privat. Cloudflare verarbeitet Netzwerkdaten.",
        "Only model, chip, versions, capability states, failure codes for failed controls, and report ID. No personal" +
            " identifiers, logs, temperatures or error text.":
            "Nur Modell, Chip, Versionen, Funktionsstatus, Fehlercodes fehlgeschlagener Steuerungen und Berichts-ID. "
            + "Keine persönlichen Kennungen, Protokolle, Temperaturen oder Fehlertexte.",
        "Also upload diagnostic logs (administrators only)":
            "Diagnoseprotokolle ebenfalls hochladen (nur Administratoren)",
        "Diagnostic logs follow their own rules: sensor probes, recent control events and error codes, filed under " +
            "this report’s ID so both can be read together. Never published or counted; withdraw them separately.":
            "Diagnoseprotokolle unterliegen eigenen Regeln: Sensortests, letzte Ereignisse und "
            + "Fehlercodes unter dieser Berichts-ID. Nie öffentlich oder gezählt; separat widerrufbar.",
        "A control check failed. Attaching diagnostic logs helps find the cause.":
            "Ein Steuerungstest ist fehlgeschlagen. Diagnoseprotokolle helfen bei der Ursachensuche.",
        "Diagnostic logs uploaded.": "Diagnoseprotokolle hochgeladen.",
        "Uploading diagnostic logs…": "Diagnoseprotokolle werden hochgeladen…",
        "Retry diagnostic upload": "Diagnose-Upload erneut versuchen",
        "Also publish this report after review": "Diesen Bericht nach Prüfung auch veröffentlichen",
        "Collection and processing rules": "Erfassungs- und Verarbeitungsregeln",
        "Confirm submission": "Übermittlung bestätigen",
        "Confirm this submission first.": "Bestätigen Sie zuerst diese Übermittlung.",
        "Connection failed. A timed-out report may have arrived; retrying does not count it twice.":
            "Verbindung fehlgeschlagen. Ein Bericht mit Zeitüberschreitung kam evtl. an; "
            + "ein erneuter Versuch zählt nicht doppelt.",
        "Detection and local saving stay offline. Preparing submission fetches rules without sending device " +
            "information.":
            "Erkennung und lokales Speichern bleiben offline. "
            + "Vor dem Senden werden nur Regeln ohne Gerätedaten abgerufen.",
        "Each report has a separate credential in this Mac’s Keychain. It never appears in public reports.":
            "Jeder Bericht hat einen eigenen Schlüssel im Schlüsselbund dieses Macs. "
            + "Er erscheint nie öffentlich.",
        "Fetching rules…": "Regeln werden abgerufen…",
        "I agree to submit this report under these rules":
            "Ich stimme der Übermittlung dieses Berichts nach diesen Regeln zu",
        "Invalid report. Check this Mac again and create a new report.":
            "Ungültiger Bericht. Prüfen Sie diesen Mac erneut und erstellen Sie einen neuen Bericht.",
        "No submitted reports on this Mac.": "Keine übermittelten Berichte auf diesem Mac.",
        "Prepare submission · review rules": "Übermittlung vorbereiten · Regeln prüfen",
        "Rare model and version combinations may be identifiable.":
            "Seltene Modell- und Versionskombinationen könnten identifizierbar sein.",
        "Report ID or content conflicts. Create a new report.":
            "Konflikt bei Berichts-ID oder Inhalt. Erstellen Sie einen neuen Bericht.",
        "Report received. Publication depends on review.":
            "Bericht erhalten. Eine Veröffentlichung erfolgt nach Prüfung.",
        "Report withdrawn or already expired.": "Bericht widerrufen oder bereits abgelaufen.",
        "Reporting is not configured. You can save a local report.":
            "Das Melden ist nicht eingerichtet. Sie können den Bericht lokal speichern.",
        "Retry submission…": "Übermittlung erneut versuchen…",
        "Save withdrawal credential…": "Widerrufsschlüssel sichern…",
        "Service rules changed. Update FanBar before reporting.":
            "Dienstregeln wurden geändert. Aktualisieren Sie FanBar vor dem Senden.",
        "Submission unconfirmed; you can withdraw a report that may have arrived.":
            "Übermittlung unbestätigt; ein evtl. angekommener Bericht lässt sich widerrufen.",
        "Submitted Reports and Withdrawal": "Gesendete Berichte & Widerruf",
        "Submitted reports and withdrawal…": "Gesendete Berichte & Widerruf…",
        "Submitting…": "Wird übermittelt…",
        "The online report and its community contribution will be removed.":
            "Der Online-Bericht und sein Beitrag zur Statistik werden entfernt.",
        "The service cannot process this request right now. Retry later.":
            "Der Dienst kann diese Anfrage derzeit nicht verarbeiten. Bitte später erneut versuchen.",
        "The withdrawal credential is in this Mac’s Keychain. Withdraw from submitted reports.":
            "Der Widerrufsschlüssel liegt im Schlüsselbund. "
            + "Widerrufen Sie unter „Gesendete Berichte & Widerruf“.",
        "This credential can delete the report. Keep it private.":
            "Dieser Schlüssel kann den Bericht löschen. Bitte vertraulich behandeln.",
        "Too many submissions. Please retry later.":
            "Zu viele Übermittlungen. Bitte versuchen Sie es später erneut.",
        "Unable to save the withdrawal credential. Check Keychain and retry.":
            "Widerrufsschlüssel konnte nicht gespeichert werden. Schlüsselbund prüfen und wiederholen.",
        "View public compatibility records": "Öffentliche Kompatibilitätsdaten anzeigen",
        "Withdraw report": "Bericht widerrufen",
        "Withdraw this report?": "Diesen Bericht widerrufen?",
        "A valid reading was obtained this time.": "Diesmal wurde ein gültiger Messwert gelesen.",
        "Authorization required": "Freigabe erforderlich",
        "Battery temperature": "Batterietemperatur",
        "Check again": "Erneut prüfen",
        "Check now": "Jetzt prüfen",
        "Check this Mac’s compatibility…": "Kompatibilität dieses Macs prüfen…",
        "Checks run locally. Device information is not automatically uploaded.":
            "Prüfungen laufen lokal. Gerätedaten werden nicht automatisch hochgeladen.",
        "Compatibility Report Preview": "Vorschau des Kompatibilitätsberichts",
        "Device Compatibility": "Gerätekompatibilität",
        "Done": "Fertig",
        "Enable and approve the service to continue verifying control.":
            "Aktivieren Sie den Dienst und geben Sie ihn frei, um die Steuerung weiter zu prüfen.",
        "Fan reading failed. Retry; this does not establish incompatibility.":
            "Lüfter konnten nicht gelesen werden. Erneut versuchen; dies beweist keine Inkompatibilität.",
        "Fan speed readings": "Lüfterdrehzahlen",
        "Fan speeds and ranges were read this time.":
            "Lüfterdrehzahlen und Bereiche wurden diesmal gelesen.",
        "Fans readable; control needs authorization":
            "Lüfter lesbar; Steuerung benötigt Freigabe",
        "Fans readable; review individual results":
            "Lüfter lesbar; Einzelergebnisse prüfen",
        "GPU temperature": "GPU-Temperatur",
        "Manual fan control": "Manuelle Lüftersteuerung",
        "No current reading; this does not establish incompatibility.":
            "Kein aktueller Messwert; dies beweist keine Inkompatibilität.",
        "No fans reported; control is not yet verified":
            "Keine Lüfter gemeldet; Steuerung noch nicht geprüft",
        "No record does not mean unsupported. Refer to this Mac’s results.":
            "Kein Eintrag bedeutet nicht „nicht unterstützt“. Maßgeblich sind die lokalen Ergebnisse.",
        "No temperature reading is currently available for curve control.":
            "Derzeit kein Temperaturwert für die Kurvensteuerung verfügbar.",
        "No valid readings this time. Retry detection":
            "Diesmal keine gültigen Messwerte. Erkennung wiederholen",
        "No verified record for this version combination":
            "Kein bestätigter Eintrag für diese Versionskombination",
        "Not detected this time": "Diesmal nicht erkannt",
        "Not yet checked.": "Noch nicht geprüft.",
        "Not yet verified": "Noch nicht bestätigt",
        "Reading verified": "Messwert bestätigt",
        "Request failed": "Anfrage fehlgeschlagen",
        "Request succeeded": "Anfrage erfolgreich",
        "SSD temperature": "SSD-Temperatur",
        "Save locally…": "Lokal sichern…",
        "See which features are available on this Mac.":
            "Prüfen Sie, welche Funktionen auf diesem Mac verfügbar sind.",
        "Smart cooling": "Smarte Kühlung",
        "Temperature monitoring available; fan reading failed":
            "Temperaturmessung verfügbar; Lüfterlesen fehlgeschlagen",
        "Temperatures and fans readable; control needs authorization":
            "Temperaturen und Lüfter lesbar; Steuerung benötigt Freigabe",
        "Temperatures and fans readable; review control results":
            "Temperaturen und Lüfter lesbar; Steuerungsergebnisse prüfen",
        "Temporarily unavailable": "Vorübergehend nicht verfügbar",
        "The catalog ships with the app and is matched locally.":
            "Der Katalog ist Teil der App und wird lokal abgeglichen.",
        "The control service is missing. Reinstall the signed FanBar app.":
            "Der Steuerdienst fehlt. Installieren Sie die signierte FanBar-App neu.",
        "The interface reports zero fans; physical configuration is not inferred.":
            "Die Schnittstelle meldet null Lüfter; die Hardware wird nicht erraten.",
        "The latest control request failed; incompatibility is not inferred.":
            "Die letzte Steueranfrage schlug fehl; Inkompatibilität wird nicht abgeleitet.",
        "The latest control request was accepted; physical RPM is not verified.":
            "Die letzte Steueranfrage wurde angenommen; die tatsächliche Drehzahl ist nicht bestätigt.",
        "This Mac’s capabilities and compatibility": "Funktionen und Kompatibilität dieses Macs",
        "Unable to connect to the hardware interface. Retry.":
            "Verbindung zur Hardwareschnittstelle fehlgeschlagen. Erneut versuchen.",
        "Unable to create the report. Please retry.":
            "Bericht konnte nicht erstellt werden. Bitte erneut versuchen.",
        "Unable to save. Choose another location and retry.":
            "Speichern fehlgeschlagen. Anderen Speicherort wählen und erneut versuchen.",
        "The running Helper is an older build (%@). Reauthorize the Helper in Settings or restart your Mac, then " +
            "collect again.":
            "Der laufende Helper ist eine ältere Version (%@). "
            + "In den Einstellungen erneut freigeben oder den Mac neu starten und dann erneut erfassen.",
        "Verified Model Records": "Bestätigte Modelleinträge",
        "Without current fan readings, control capability cannot be determined.":
            "Ohne aktuelle Lüfterwerte ist die Steuerbarkeit nicht bestimmbar.",
    ]
}
