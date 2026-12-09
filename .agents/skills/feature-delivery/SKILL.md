---
name: feature-delivery
description: >-
  Deliver a software feature or fix from issue analysis and a testable Spec
  through implementation, Draft PR, mandatory independent review (different
  model or fresh context), and acceptance. Use for the full delivery workflow
  or a requested stage or handoff. Do not use for pure Q&A, read-only
  exploration, or release publishing (see docs/releasing.md).
---

# Feature and defect delivery

Read the repository's [AGENTS.md](../../../AGENTS.md) and
[CONTRIBUTING.md](../../../CONTRIBUTING.md) first for FanBar's high-risk
thresholds, six-point impact analysis, mandatory verification commands,
signed on-Mac test scenarios, and Ready criteria. Do not duplicate or weaken
those rules here; `AGENTS.md` is the single source of truth.

Use the stages the task calls for:

- **Minor, low-risk changes**: combine analysis, reproduction steps or usage
  context, expected behavior, and verification results in the linked Issue or
  task record. Upgrade immediately to the full workflow if investigation shows
  any high-risk path in `AGENTS.md` is affected.
- **High-risk or requested full delivery**: run the complete loop —
  requirement analysis → testable Spec → implementation & self-test → Draft PR
  → mandatory independent review → post-review fix & SHA-bound re-review →
  Draft → Ready acceptance gate.

Use [references/prompts.md](./references/prompts.md) for seven standalone
copyable prompts (Claude, Codex, or Antigravity) covering each stage and
handoff; fill in the bracketed inputs for the active stage. Use
[references/templates.md](./references/templates.md) for structured Spec,
independent review report, minor-change record, and Draft PR checklists.

## Hand off and close the loop

- **Carry full provenance into every handoff.** Carry the original issue or
  requirement and a testable Spec with numbered acceptance criteria (`AC-1`,
  `AC-2`, ...) through implementation and self-test. When a PR is in scope,
  hand off its link, the exact `HEAD` SHA (`git rev-parse HEAD`), checks run
  (with results/coverage), and user/on-Mac scenarios awaiting verification.
- **Enforce independent review in a different model or fresh context.** Never
  self-accept work from the authoring session. Independent review must run in
  a **new session** using a **different model instance** (preferred) or a
  **completely fresh context** with no shared authoring history. Pass only
  clean inputs: original issue, current Spec, PR link, exact `HEAD` SHA, and
  available verification evidence. If the PR moved after handoff, record the
  old SHA and re-anchor the diff and checks to current `HEAD`. If a required
  independent reviewer is unavailable, record the pending handoff and keep
  the PR in **Draft**.
- **Route defects to the right stage before coding.**
  - Review must verify **Issue ↔ Spec alignment first**, then **Spec ↔
    Implementation**.
  - Route any mismatch between the original issue and the Spec back to the
    Spec. Resolve product decisions that affect acceptance before implementing
    a revision.
  - Route implementation findings back to the implementer on the same PR.
- **Keep every signal bound to `HEAD` SHA.** After any fix, re-review the
  affected scope in a different model or fresh context and validate required
  user/on-Mac scenarios on the latest `HEAD`. Keep review reports, CI results,
  and hands-on acceptance evidence tied to the exact SHA they cover.
- **Honor the Draft → Ready gate and external-action rules.** Apply the
  repository's Ready criteria in `AGENTS.md` strictly to the current `HEAD`
  (exact SHA match with accepted review, zero open blockers, mandatory checks
  and applicable signed on-Mac tests complete). While any review or
  verification remains pending, leave the PR as **Draft** with open items
  listed. Always obtain the maintainer's explicit approval before posting on
  GitHub or changing PR state (`AGENTS.md` → `Acting outside the repository`).
