# Notice when the control service exits

## Requirement and context

- Source: a review of how testable the app's external dependencies are.
- Problem: while a fixed speed is held, or a curve sits at a steady temperature, FanBar has no request in flight. If the helper exits then, `HelperClient` only forgets the connection. The controller hears about a lost connection from its own timeout path alone, so it keeps showing the manual mode and never writes again.
- Measured with the real `HelperClient`, the real `FanController` and an XPC peer that drops the connection: mode stays `fixed(3000)`, no second write; with a curve at a steady temperature, no second write in 40 refreshes; with the service switched off as well, the mode and message still do not change.
- What the fans do meanwhile, from reading the helper: on `SIGTERM` it hands them back to macOS, so FanBar claims control it does not have. After a crash nothing hands them back, so they may stay at the last target with nobody watching. Not observed on hardware.
- Goal: after the helper exits, FanBar either controls the fans again within seconds or says that it does not.

## Impact analysis

1. **Control and safety.** Touches the app side of the control path only. The helper, SMC access, RPM bounds, client authentication, curve math, sleep pause and hand-back are unchanged. New writes repeat the active mode through the existing paths and bounds, and never after the user or the timer asked for Automatic. No write is sent during sleep.
2. **Compatibility.** No change to `FanBarHelperProtocol`, contracts, CLI commands, stored keys or file formats. An older helper behaves the same: any reply counts, whatever its content.
3. **Platforms.** Same code on macOS 11 and later, Apple Silicon and Intel, any number of fans. On macOS 11–12 the service status comes from `launchctl`.
4. **Surfaces.** Menu panel (a hand-back notice), notifications (one new kind), menu bar glyph, widget and `fanbar status`, which follow the mode.
5. **Languages.** Two new strings, in every catalog.
6. **Out of scope.** Handing the fans back when the helper crashes and cannot be started again, a helper that hangs without exiting (the timeout path covers it), and retrying a failed helper update.

## Behavior

- `HelperClient` reports a lost connection once, when the connection had answered at least one request and FanBar did not close it itself. A connection that never answered is not reported: re-applying the mode opens a new one, and reporting that failure too would repeat forever while the service is unreachable.
- On a report, the controller checks the service status at once instead of waiting up to 30 seconds, then repeats the active mode after a second, as it already does after a timeout. launchd starts the helper again on that request.
- A fixed speed that cannot be repeated because the service is unreachable is tried three times in total. Then the session ends: the mode becomes Automatic, FanBar asks the helper to hand back, and a notice names the mode that ended and offers "Try again".
- If a new helper answers the repeat with an error, the session ends at once in the same way: that helper has already left the fans with macOS.
- Automatic chosen by the user, or due by the timer, while the service is lost or stops answering ends the session even when the request fails. The old mode is never written again. The user sees that the request failed; an expired timer also shows the notice.
- After a session ended this way, nobody knows who drives the fans until a helper confirms the hand-back. FanBar repeats that request every 30 seconds, never during sleep or a switch, and until it succeeds the panel header says that the service cannot be reached instead of "macOS in control", and neither the failure banner nor the overheat text names macOS. `fanbar status` keeps reporting the mode, `automatic`.
- A curve keeps trying on every refresh, as before, and reports each failure in its message, without a limit or a notice. **Product decision for the maintainer:** keep this, or end the session as for a fixed speed.
- If the connection was lost and the service is not enabled, the session ends the same way for both modes. The hand-back waits until the service is enabled again.
- A status other than "enabled" does not end a session by itself: while the connection works, the helper still controls the fans.
- A helper that answers and then exits again every time is re-applied every time; only failed attempts since the last answer count towards the limit.
- During sleep nothing is written, and only a request for Automatic already in flight can end the session. An attempt that sleep cuts short does not count. The check runs after a full wake.
- A failed repeat, whatever the reason, is not recorded as evidence that this Mac does not support manual control.
- A repeat that times out keeps its current handling.

## Acceptance criteria

| ID | Trigger | Outcome | Verification |
| --- | --- | --- | --- |
| AC-1 | The helper exits while a fixed speed is held | The same speed is written again on a new connection; the mode and the restore timer stay | `HelperConnectionLossTests.testFixedSpeedIsWrittenAgainAfterTheHelperExits` |
| AC-2 | The helper exits while a curve sits at a steady temperature | The curve output is written again | `HelperConnectionLossTests.testSteadyCurveIsWrittenAgainAfterTheHelperExits` |
| AC-3 | The helper exits and cannot be reached | Three attempts, then Automatic with a notice; the speed is not written again | `HelperConnectionLossTests.testUnreachableHelperEndsTheFixedSessionWithANotice` |
| AC-4 | The helper exits because the service was switched off | Automatic with a notice, no write | `HelperConnectionLossTests.testSwitchedOffServiceEndsTheSession` |
| AC-5 | The status changes while the connection works | The session continues | `HelperConnectionLossTests.testStatusChangeAloneKeepsTheSession` |
| AC-6 | A connection that never answered fails, or the client closes one after a timeout | No report for the first, exactly one for the second | `HelperConnectionLossTests.testOnlyAConnectionThatAnsweredIsReportedLost`, `testTimeoutIsReportedOnce` |
| AC-7 | The helper exits during sleep | No write and no end of the session until full wake | `HelperConnectionLossTests.testNothingIsWrittenDuringSleep`, `testServiceSwitchedOffDuringSleepEndsTheSessionAfterWake`, `testLastAttemptCutShortBySleepDoesNotEndTheSession`; existing `FanControllerSleepTests` unchanged |
| AC-8 | The notice and the notification, in every language | Text present, "Try again" offered | `ControlNoticeTests`, catalog tests |
| AC-12 | Automatic is chosen, or the timer ends, while the helper is gone, refuses or times out | Automatic, no further write of the old mode, the hand-back is repeated until confirmed | `HelperConnectionLossTests.testAutomaticChosenWhileTheHelperIsGoneIsNotOverridden`, `testTimerEndingWhileTheHelperIsGoneIsNotOverridden`, `testANewHelperThatRefusesToHandBackIsNotGivenTheOldSpeed`; `FanControllerSleepTests.testTimedOutRestoreIsNotOverriddenByTheOldSpeed` |
| AC-13 | The hand-back is not confirmed yet | The panel does not claim that macOS drives the fans; the repeated request never overtakes a new switch | `HelperConnectionLossTests.testUnreachableHelperEndsTheFixedSessionWithANotice`, `testRepeatedHandBackNeverOvertakesANewSwitch`; `PanelLabelFitTests.testStatusDoesNotNameMacOSWhileNobodyKnowsWhoDrivesTheFans` |
| AC-14 | A new helper refuses the repeated speed | Automatic with a notice; the compatibility evidence stays | `HelperConnectionLossTests.testANewHelperThatRefusesTheSpeedEndsTheSession`; `FanControllerSleepTests.testFailedRepeatAfterWakeIsNotCompatibilityEvidence` |
| AC-15 | A repeat succeeds | Earlier failures and the lost connection no longer count | `HelperConnectionLossTests.testARepeatedSpeedPutsTheLossBehindIt` |
| AC-9 | Signed build, fixed speed, `sudo launchctl kill SIGTERM system/local.fanbar.helper` | The fans return to the target within about 5 seconds | Signed, on a Mac with fans |
| AC-10 | Same with `SIGKILL` | Same | Signed, on a Mac with fans |
| AC-11 | Signed build, fixed speed, FanBar switched off in Login Items & Extensions | FanBar shows Automatic and the notice; the fans follow macOS | Signed, on a Mac with fans |
