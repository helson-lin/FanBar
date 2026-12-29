# Revalidate custom preset deletion

## Requirement

Review of [#251](https://github.com/helson-lin/FanBar/pull/251) found two races.
Open the deletion sheet for an idle custom preset, activate it from the panel or
CLI, then confirm. During activation a late helper reply can leave the controller
showing Balanced with the deleted curve's output. After activation the sheet can
omit the switch to Balanced.

## Contract and impact

- Keep sampling and control active while the sheet is open. Disable Delete during
  mode changes and reject deletion in the controller while busy. Never queue a
  destructive action to run when the helper returns.
- Check the preset and consequences again on confirmation. If they changed,
  present the updated warning and require a fresh decision. Cancel always keeps
  the preset. A missing preset needs no action. An activation failure leaves the
  actual state authoritative and allows another decision once idle.
- Only settings deletion changes. Reuse existing localized alerts on macOS 11+
  for all chips and fan counts. Keep the windowless fallback. Preserve the CLI,
  storage, XPC, hardware limits, curve math and sleep and failure hand-back.

## Acceptance

| ID | Action | Expected result |
| --- | --- | --- |
| AC-1 | Delay a fake helper activation and attempt deletion | Delete is disabled, the controller retains the preset and successful activation uses that preset's curve. |
| AC-2 | Finish activation with the original sheet open, then confirm | A new warning describes Balanced. Only a second confirmation removes the preset and applies Balanced. |
| AC-3 | Change the startup selection, then confirm and cancel the new warning | The preset and startup selection survive. |
| AC-4 | Cancel or confirm with unchanged state | Cancellation preserves the preset and confirmation deletes it once. Sampling continues during dialogs. |

Verify with AppKit sheets, fake readings and a fake control client in
`RefreshDuringModalsTests`, plus the repository checks in `AGENTS.md`.
Signed hardware verification of actual fan response remains separate.
