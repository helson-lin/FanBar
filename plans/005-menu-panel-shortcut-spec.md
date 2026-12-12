# Issue #196: menu panel keyboard shortcut

Source: https://github.com/helson-lin/FanBar/issues/196 (the requester clarified that the target is the menu bar panel).

## Acceptance criteria

- AC-1: In Menu Bar settings, users can record a global keyboard shortcut and clear it. No shortcut is configured by default.
- AC-2: A configured shortcut opens the existing main menu bar panel while another app is active; pressing it again closes the panel. It does not change fan control.
- AC-3: The choice persists across app restarts. Missing or invalid stored data leaves the shortcut disabled and does not affect existing settings.
- AC-4: Registration conflicts or errors are visible in settings; an unavailable shortcut is not presented as working. Changing or clearing a shortcut unregisters the old binding.
- AC-5: Recording works with the keyboard, allows cancellation and requires a modifier. Controls and feedback are accessible and localized in all supported interface languages.
- AC-6: The feature supports macOS 11 and later, with no accessibility or input-monitoring permission requirement. Existing status-item behavior remains intact.

## Verification

Unit tests cover validation, persistence, registration failure and replacement/clearing behavior with a fake registrar. Run repository Swift lint, format, warning-free build, unused-code scan, tests and diff coverage. On a signed app, verify registration, conflict, persistence, keyboard navigation, VoiceOver, language switching, light/dark appearance and opening/closing while another app is active on supported macOS versions. Hardware fan behavior is unchanged and is not inferred from these tests.

## Impact

No helper, SMC, control, protocol, CLI, service, widget or file format changes. A new optional UserDefaults key is ignored by older versions. Settings and the existing menu panel are the affected surfaces. New strings require all catalogs and Traditional Chinese conversion. Physical hardware and every supported macOS version require separate on-Mac verification.
