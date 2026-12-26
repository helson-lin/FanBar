# Keep the widget, timers and fan glyph true to their data

## Requirement and context

- Source: the same SwiftUI review as [009](009-refresh-during-modals-spec.md). This Spec was written after the code, when an independent review of the pull request found that the interface part had none.
- Problems:
  - A placed widget that cannot read the app's snapshot shows sample values (1,800 RPM, 48 °C) as if they were readings, always in Chinese.
  - The panel and settings redraw every 2 seconds, and each redraw restarts SwiftUI timers stored as plain view properties. The 30-second log usage scan does not fire, and the 1-second countdown ticks about every 2 seconds.
  - The fan glyph keeps the speed it had when it started turning.
  - The curve canvas is rebuilt after every edit of a point, which drops its hover and focus state.
  - The "Start from" picker of the new preset form has an empty accessibility label.
- Goal: each of these shows the current data, or says that there is none.

## Impact analysis

1. **Control and safety.** None. Nothing here reads or writes the SMC or changes the curve.
2. **Compatibility.** The snapshot file format is unchanged. An older or newer app and widget read each other's snapshots as before.
3. **Platforms.** The widget needs macOS 14. The rest runs on macOS 11 and later and does not depend on the chip. A Mac without fan data still publishes its own "unavailable" snapshot, with an update time.
4. **Surfaces.** Widget, menu panel (countdown and glyph) and settings (log usage, curve editor, new preset form).
5. **Languages.** No new or changed strings.
6. **Out of scope.** Giving the widget FanBar's own language setting when it has no snapshot: the setting reaches the widget only through the snapshot.

## Behavior

- **Widget.** With a readable snapshot, nothing changes. With a missing or damaged one, a placed widget says that fan data is unavailable, without a mode, an update time or numbers. The text uses the system language. Sample values appear only in the widget gallery and in the system's redacted placeholder.
- **Timers.** They keep their schedule however often the parent redraws, and stop with their view.
- **Fan glyph.** It follows a change of more than 10% in its turning period and continues from its current angle. Smaller changes do not restart it, but a slow drift is followed once it adds up. At 0 RPM, with the panel closed, with panel animation off or with Reduce Motion on, it stays still.
- **Curve canvas.** It is rebuilt when another preset is shown, which keeps the preset switching fix from `2da4159`. After an edit it redraws in place.
- **Picker.** VoiceOver reads its label. The form looks the same.

## Acceptance criteria

| ID | Trigger | Outcome | Verification |
| --- | --- | --- | --- |
| UI-1 | The snapshot is missing or damaged | A placed widget gets no numbers and counts as unpublished | `FanBarWidgetSnapshotTests.testMissingSnapshotFileReturnsNil`, `testInvalidSnapshotDataIsIgnored` |
| UI-2 | The widget gallery asks for a preview without a snapshot | Sample values are shown; a readable snapshot wins over them | `FanBarWidgetSnapshotTests.testSampleValuesAppearOnlyInTheGallery` |
| UI-3 | The parent redraws faster than the timer interval | The timer still fires | `ViewRedrawTests.testATimerSlowerThanTheRedrawsStillFires` |
| UI-4 | The fan speed changes, drifts, stops or starts | The glyph follows as described above | `FanSpinTests` |
| UI-5 | A control point is edited | The canvas shows the new curve without being rebuilt | `ViewRedrawTests.testTheCurveCanvasFollowsEditedPointsWithoutBeingRebuilt` covers the redraw; the kept identity by reading |
| UI-6 | Placed widget without data, light and dark, one non-English system language | The unavailable text is readable and complete | Signed build |
| UI-7 | Panel closed and reopened, Reduce Motion on and off | The glyph stops and continues without a jump | On a Mac with fans |
| UI-8 | Curve points dragged and hovered; another preset selected | Dragging, hover labels and preset switching work | On a Mac |
| UI-9 | VoiceOver on the curve editor and the "Start from" picker | Focus stays on the edited point; the picker is announced with its label | On a Mac |
