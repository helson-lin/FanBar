# Physical memory accounting

## Report and scope

FanBar 0.16.0 on Mac17,13 with 24 GB of RAM and macOS 27.3 (26C62) showed 14.89 GB used (62%) while Activity Monitor showed 16.59 GB (69%). The App segment also included 3.97 GB of wired memory. The report supplies rounded observations and a proposed calculation. Use a reconstructed sample for regression tests and verify agreement on hardware separately.

1. **Control and safety** — Read a single existing VM snapshot. Keep helper, fan control, authentication, bounds and sleep behavior unchanged.
2. **Compatibility** — Keep installed RAM as the denominator. No XPC, CLI, Raycast, service, preference or file format changes.
3. **Platforms** — Use the host page size on macOS 11+ for Intel and Apple silicon, independent of fan count. No model-specific offset.
4. **Surfaces** — Update the shared reading used by the menu bar, history, panel, pressure banner and notifications. Correct the menu bar settings description. Preserve existing pressure and swap triggers. No widget, onboarding or diagnostics changes.
5. **Languages** — Localize the legend, breakdown and settings copy in English, Simplified Chinese, both Traditional Chinese variants via conversion, Japanese, Russian, French and Korean. Keep live switching and System selection.
6. **Limits** — Do not infer the cause of each unclassified page or change sampling frequency, units or how macOS determines pressure. Signed app and hardware comparisons need separate evidence.

## Acceptance

| ID | Case | Expected result |
| --- | --- | --- |
| AC-1 | Reconstruct the 24 GB sample with 16 KiB pages. Check 4 KiB pages too. | Used equals installed bytes less free and external pages. Purgeable and unclassified memory stay in Used. The example shows 69%, 16.6 / 24 GB and 16.6 GB in kernel pressure copy. |
| AC-2 | Vary wired and purgeable counters. | App equals the positive part of internal minus purgeable. Wired and compressed use their own counters. Keep the file-backed plus purgeable cache measurement. The bar distinguishes Wired from App, shows the residual as Other, and uses only file-backed cache outside Used to avoid overlap. Segments fit the track. |
| AC-3 | Test zero used, excess purgeable, inconsistent page totals and unavailable inputs. | A fully free or file-backed sample can show zero. If free plus external reaches or exceeds RAM, use App plus Wired plus Compressed, bounded by total. With no allocations this is zero. Fit inconsistent category widths inside the used fraction. No underflow. Missing reads remain unavailable. |
| AC-4 | Exercise the 80% and 90% panel thresholds, high usage with normal pressure and a kernel pressure event. | The panel uses the corrected fraction. Capacity alone never triggers a pressure notification. Swap and kernel level survive sampling. |
| AC-5 | Render the panel in light and dark, including a non-English language. Run catalog and layout tests. | Keep the grid height, readable legend, status colors, neutral file cache and accessible descriptions. No new motion. |
| AC-6 | Run the repository Swift gates and independent review on the final commit. Compare the signed app to Activity Monitor on the reported Mac and check Intel, older macOS, VoiceOver, Reduce Motion and Reduce Transparency. | Record measurements with sampling times, relevant hardware, OS, build and any outstanding checks. |

## Panel comparison

Both columns use the same reconstructed 24 GB VM snapshot. The English and Chinese examples show the change in the headline and the separate Wired segment at the normal two-column panel width.

| Appearance | Before | After |
| --- | --- | --- |
| English, light | ![62%, App includes Wired](../docs/screenshots/memory-accounting-before-light-en.png) | ![69%, App and Wired separated](../docs/screenshots/memory-accounting-after-light-en.png) |
| 简体中文，深色 | ![62%，应用包含联动内存](../docs/screenshots/memory-accounting-before-dark-zh-CN.png) | ![69%，应用与联动内存分开显示](../docs/screenshots/memory-accounting-after-dark-zh-CN.png) |
