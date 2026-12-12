# Feature Delivery Templates

Use these templates alongside `SKILL.md` and `references/prompts.md`. Keep them
concise and falsifiable — remove inapplicable items rather than leaving
placeholders.

## 1. Verifiable Spec Template (High-Risk / Full Delivery)

```markdown
## Spec: <short title>

### Requirement & Context
- Source: <Issue # / task link / user report>
- Problem: <user-visible defect or missing capability>
- Goal: <observable behavior after the change>

### Impact Analysis (AGENTS.md)
1. Control and safety: <touched paths, invariants preserved, pinning tests>
2. Compatibility: <XPC / contracts / CLI / UserDefaults / older helper impact>
3. Platforms: <macOS 11–13, Apple Silicon vs Intel, 0/1/2 fans>
4. Surfaces: <menu panel, settings, onboarding, menu bar, widget, notifications, CLI, diagnostics, READMEs>
5. Languages: <new/changed strings across all 8 language options>
6. Out of scope & unverified limits: <explicit non-goals and hardware/OS limits>

### Behavioral Contract
- Inputs & preconditions: <types, ranges, OS/helper states>
- State transitions & outputs: <exact expected behavior>
- Failure & fallback rules: <read failure vs legitimate 0 vs missing data; rollback; hand-back to Automatic>
- Compatibility constraints: <no XPC signature breaks, timeout bounds, UserDefaults migration, `#available` macOS 11 branch, `FanBarResources`>

### Key Assumptions & Open Product Decisions
- Assumptions (verified against original Issue):
  - <assumption and why it aligns with the Issue>
- Open product decisions (must be resolved before implementation if non-empty):
  - <decision and acceptance impact, or "None">

### Acceptance Criteria
| ID | Trigger & Action | Observable Outcome | Verification |
| --- | --- | --- | --- |
| AC-1 | <condition + user/system action> | <exact observable result> | Auto (`<TestFile>.<testMethod>`) |
| AC-2 | <condition + signed hardware/UI action> | <exact observable result> | Signed On-Mac (<target Mac/macOS>) |

### Mandatory Checks
- <exact commands from AGENTS.md>
```

## 2. Independent Review Report Template

Run this in a **new session** using a **different model instance** (preferred)
or a **completely fresh context**.

```markdown
## Independent Review Report

- **Reviewed SHA**: `<full git rev-parse HEAD>` (if PR moved since handoff, note old SHA: `<old SHA>`)
- **Base**: `origin/main` (`<merge-base SHA>`)
- **Reviewer**: `<model / session mode — confirm different model or fresh context>`
- **Verdict**: `CHANGES_REQUESTED` | `APPROVED_AT_SHA <sha>`

### Stage 1: Issue ↔ Spec Alignment
- Status: `ALIGNED` | `GAPS_FOUND`
- Findings:
  - <Missing user scenarios, unconfirmed assumptions, safety/compatibility gaps, or AC gaps. Point to the exact Spec section / AC ID when routing back to Spec.>

### Stage 2: Spec ↔ Implementation Audit
- **Blockers** (must fix and re-review on new SHA):
  - `[B1]` `<file:line>` — Trigger: <...> | User impact: <...> | Expected vs Actual: <...> | Evidence: <...>
- **Non-blocking notes**:
  - `[N1]` `<file:line>` — <concise suggestion>

### Verification Status
- **Verified in this review**: <AC IDs / checks confirmed against Reviewed SHA>
- **Items requiring further verification**: <unverified ACs, macOS versions, signed helper or physical fan scenarios. If non-empty, PR must stay Draft.>
```

## 3. Minor-Change Task / Issue Record Template

```markdown
### Minor Change Record
- **Reproduction / Usage context**: <observed steps or context>
- **Expected behavior**: <observable result after the change>
- **Verification**:
  - Commands/tests run: `<commands and pass/fail summary>`
  - Manual/visual checks: <appearance/language check or N/A>
  - Pending items (if any): <list or "None">
```

## 4. Draft PR Readiness Checklist

Include this block in the PR description while the PR is in Draft (and verify
all boxes on the exact latest `HEAD` before marking Ready):

```markdown
### Delivery & Readiness Gate
- Original issue: <#issue / link>
- Spec: <link or section>
- Reviewed SHA: `<sha>` | CI SHA: `<sha>` | Current `HEAD`: `<sha>`
- [ ] Current `HEAD` matches accepted independent-review SHA (different model or fresh context) and no new commits landed during acceptance
- [ ] All review blockers resolved
- [ ] All mandatory local & CI checks passed on current `HEAD`
- [ ] All applicable signed on-Mac ACs verified on current `HEAD` (Mac model, macOS/app versions, signing mode, observed results recorded)
- [ ] `docs/regression-review.md` updated (if fixing a data or display regression)
- **Pending before Ready**: <explicit list of open reviews, checks, or on-Mac ACs, or "None">
```
