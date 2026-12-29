# Keep the control loop running during dialogs and menus

## Requirement and context

- Source: a SwiftUI review of the whole project.
- Problem: `FanController` refreshes from a timer scheduled in the default run-loop mode only. While a modal dialog is open or a menu or slider is being tracked, the timer does not fire, so no temperature is read and the curve does not react. The preset deletion dialog used `NSAlert.runModal()`, so leaving it open stopped the curve for as long as it stayed open. The helper connection stays alive meanwhile, so the helper does not hand the fans back to macOS.
- Measured with the real `FanController` at a 0.2 s interval, 3 s each: 14 refreshes normally, 1 during a modal session.
- Goal: sampling, alerts and logging continue every 2 seconds whatever dialog or menu FanBar opens, and so does curve control.

## Impact analysis

1. **Control and safety.** Touches only when the refresh runs. The helper, SMC access, RPM bounds, curve math, dead band, sleep pause and hand-back are unchanged.
2. **Compatibility.** No change to XPC, contracts, CLI, stored keys or file formats.
3. **Platforms.** Run-loop modes and alert sheets behave the same from macOS 11 on; nothing depends on the chip or the number of fans.
4. **Surfaces.** The deletion dialog becomes a sheet of the settings window. The menu bar, panel and settings keep updating while a menu is open or a slider is dragged; before, they froze.
5. **Languages.** No new or changed strings.
6. **Out of scope.** Handing fans back when the app hangs, and dialogs shown by Sparkle or the system.

## Behavior

- The refresh timer runs in the common run-loop modes, which include modal panels and event tracking.
- Deleting a preset shows a sheet and returns at once. Delete removes the preset; Cancel keeps it. Cancel stays the default button and Delete has no key equivalent.
- The timer calls the refresh directly instead of queueing a main-actor task. A modal loop entered from a block on the main queue holds such tasks back, and they would all run at once when it ends.
- That alone is not enough for the deletion dialog: in the same case, curve writes and helper replies still wait for the main queue. The sheet does not nest a run loop, so nothing waits.
- If there is no settings window to attach to, the dialog falls back to `runModal()` rather than doing nothing.
- A drag of the fixed-speed slider is not overwritten by a refresh (`isDraggingFixedSlider`, unchanged).

## Acceptance criteria

| ID | Trigger | Outcome | Verification |
| --- | --- | --- | --- |
| AC-1 | The run loop is in modal-panel mode | Sampling continues | `RefreshDuringModalsTests.testSamplingContinuesWhileADialogIsOpen` |
| AC-2 | The run loop is in event-tracking mode | Sampling continues | `RefreshDuringModalsTests.testSamplingContinuesWhileAMenuIsTracked` |
| AC-3 | Delete is chosen for a custom preset | A sheet opens, the call returns, and the preset is removed only after confirmation | `RefreshDuringModalsTests.testDeletionSheetRemovesThePresetOnlyAfterConfirmation` |
| AC-4 | Cancel is chosen | The preset is kept | `RefreshDuringModalsTests.testCancellingTheDeletionSheetKeepsThePreset` |
| AC-5 | Signed build, curve active, deletion sheet open, CPU under load | Fan RPM follows the curve | Signed, on a Mac with fans |
| AC-6 | Signed build, a menu or picker left open for 10 s | The menu stays open and usable; readings keep updating | Signed, on a Mac |
| AC-7 | A modal loop runs inside a block on the main queue | Sampling continues | `RefreshDuringModalsTests.testSamplingContinuesInADialogOpenedFromTheMainQueue` |
