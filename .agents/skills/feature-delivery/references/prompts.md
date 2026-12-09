# 功能与缺陷交付提示词

适用于 **Claude**、**Codex** 或 **Antigravity (AG)**。复制当前阶段的代码块，填好方括号里的内容；已有材料可贴链接，执行会话无法读取时再贴正文。

所有阶段均以仓库根目录的 [AGENTS.md](../../../../AGENTS.md) 与 [CONTRIBUTING.md](../../../../CONTRIBUTING.md) 为单一规则源；任何向 GitHub 推送共享分支、发评论、提交评审或切换 PR 状态的操作，均须遵守 `AGENTS.md` 的 `Acting outside the repository`（先获维护者明确批准）。

---

## 1. 分析需求或缺陷（与风险分流）

把反馈转成可判断的需求，区分已观察到的行为、推断和缺失信息，并按 `AGENTS.md` 完成风险分流（低风险小改动可在此步直接短路，不必强走完整 7 步）。

```text
请分析这个功能请求或 Bug，产出一份供风险分流与写 Spec 使用的问题分析。

仓库或工作区：[仓库链接或路径]
原始需求：[Issue 链接、原文或复现信息]
补充背景：[目标平台、macOS/App 版本、机型、日志或限制，可留空]

先读 AGENTS.md 和 CONTRIBUTING.md，检查相关实现和调用方。
- 对 Bug：优先通过单元测试、FakeSMC / FakeFanReadingSource 或只读诊断路径做安全复现（不要从自动测试驱动真实风扇；注意无签名/ad-hoc 构建无法认证 FanBarHelper），记录环境、步骤、实际结果和预期结果。
- 对新功能：用一个典型用户场景说明当前缺口与目标。

列出受影响的入口、已有约束、可能的根因、每项判断的证据或不确定性（明确区分已观察行为、推断与缺失信息），并完成 AGENTS.md 的 6 项 Impact analysis。

最后：
1. 给出风险分级：
   - 低风险小改动（未命中 AGENTS.md 高风险范围）：直接输出可贴入 Issue 或任务记录的小改动记录（复现/背景、预期行为、验证方式），无需强走完整 Spec。
   - 高风险改动（或要求完整交付）：列出会改变用户行为、数据处理或验收结果的待定产品问题。
2. 能通过源码或已有资料确认的细节请自行确认，不要把可自查细节抛给需求方。本步交付问题分析、风险分级与关键待定项。
```

---

## 2. 写 Spec

把 Issue 原意转成用户可观察、可证伪的规格说明，用编号 `AC-1`、`AC-2` 贯穿后续实现、审查与验收。遇到会改变验收标准的产品取舍，先由需求方确认。

```text
请根据原始需求和问题分析，写一份可供实现、审查与验收的 Markdown Spec。

原始需求：[Issue 链接或原文]
问题分析：[步骤 1 的结果]
已确认的产品取舍：[已知决定，可留空]
仓库约束：AGENTS.md、CONTRIBUTING.md（涉及 UI 时同时阅读 .impeccable.md）

可参考 .agents/skills/feature-delivery/references/templates.md 中的 Spec 模板，按以下结构组织：
1. 用户目标、影响范围（6 项 Impact analysis）与明确的不做事项（Out of scope）。
2. 预期行为、边界条件与失败回退规则（遵循诚实状态原则：区分读取失败、合法的 0 与缺失数据；不要用 0 或其他设备数据填补缺失）。
3. 编号验收标准（AC-1、AC-2 ...）：每条写清触发条件、操作、可观察结果，并标明属于「自动检查（CI/单测）」还是「签名实机测试（On-Mac）」。
4. 关键假设列表：逐条回查是否符合原始 Issue，把会改变验收结果的产品取舍列为待定并说明影响。
5. 高风险与兼容性约束：若涉及 Helper/SMC/曲线/睡眠交还、FanBarHelperProtocol、SMAppService/launchd、contracts/ + services/compatibility、fanbar CLI、UserDefaults 或 macOS 11+ / 8 语言，写清受影响的不变量、错误路径与必需的签名实机验证项。

输出一份可直接贴到 Issue 或 PR 的 Markdown Spec；存在未决产品取舍时明确停在 Spec 确认阶段。
```

---

## 3. 实现与自测（本地）

从已确认的 Spec 出发，在本地完成实现、回归测试与必跑检查；此步只做本地交付，不越权执行 GitHub 外部操作。

```text
请在本地仓库中实现以下 Spec，并完成与改动范围匹配的自测。

仓库或工作区：[路径]
基线：[目标分支或 commit]
Issue：[链接或编号]
Spec：[内容或可读链接]

先查看工作区状态、AGENTS.md、CONTRIBUTING.md、相关代码和调用方。
- 按仓库惯例在独立分支或 worktree 上实现，不要破坏已有无关改动；新 clone/worktree 请先确认 `git config --get core.hooksPath` 为 `.githooks` 且已安装对应版本的 lint 工具（不要绕过 hook）。
- 遵循 FanBar 约束：把新增判断逻辑放进可测纯类型/函数以达标 60% diff coverage；圈复杂度 <= 10；新增 fanBarText/fanBarFormat 同步补齐 4 份非中文翻译 catalog；涉及 contracts/ 时通过 `npm run schema` 生成并同步 ServiceContract.swift；修复数据或显示回归时同步更新 docs/regression-review.md。
- 沿正常入口添加修复前必失败的回归测试，并按 AGENTS.md 跑完所有适用的必跑检查（SwiftLint、SwiftFormat、零警告 swift build、find-unused-code.py、swift test --enable-code-coverage、coverage-report.py；以及按需运行 services/compatibility 或 .claude/hooks 检查）。

逐项对照 AC-1、AC-2 ... 记录运行过的命令、结果、覆盖率，以及仍需维护者签名实机验证的事项。发现 Spec 与实际约束冲突时，先说明证据和影响，等待确认后再改实现。本步交付工作区改动、变更摘要和按 AC 对照的验证记录。
```

---

## 4. 创建 Draft PR

把原始需求、Spec、当前 `head SHA` 与自测证据汇到同一个 Draft PR，让 CI 与独立审查并行。

```text
请核对当前实现并准备 Draft PR（先获维护者明确批准再执行推送和 GitHub 操作，除非本提示已明确授权）。

仓库：[owner/repo]
任务分支：[分支名]
目标分支：[目标分支名，默认 main]
Issue 与 Spec：[链接或编号]
自测记录：[步骤 3 的结果]
是否已授权直接推送并创建/更新 PR：[否（先给我审阅正文）/ 是]

执行前检查：
1. 核对相对目标分支的 diff，只纳入任务范围内的文件。
2. 注意 FanBar 的 pre-commit hook 会测试工作区，提交 Swift 改动前须暂存 Sources/ 与 Tests/ 下全部改动（严禁 `--no-verify`）。
3. 若同一任务分支已有 PR，将本轮更新提交到该 PR；否则准备新建 Draft PR。

PR 正文须包含：用户问题、改动效果与摘要、6 项 Impact analysis、Issue 与 Spec 链接、当前 head SHA、逐条 AC 的自测结果（含命令与覆盖率）、UI 前后截图（如适用），以及明确的「待独立审查 / 待签名实机验证项」。

交付 PR 链接（或可直接使用的 PR 正文）、当前完整 head SHA 与 CI 状态。若推送或建 PR 受阻（或尚未获授权），交付已完成提交、PR 正文和具体阻塞/待确认原因。
```

---

## 5. 独立审查并提交报告

将本段发给**不同模型的新会话（优先）**或**完全无共享历史的全新上下文**。只交接原始 Issue、Spec、PR、SHA 与证据，不要携带实现会话的聊天记录。若无可用独立审阅者，记录待交接并保持 PR 为 Draft。

```text
你是这份 PR 的独立审查者（当前会话为独立新会话，无实现上下文）。请先判断 Spec 是否解决原始问题，再判断 PR 是否满足 Spec。

原始需求：[Issue 链接或原文]
Spec：[内容或链接]
PR：[链接或本地分支 diff]
待审 head SHA：[完整 SHA]
验证入口：[CI 链接、测试命令或复现步骤]
是否已授权直接把报告发布到 GitHub PR：[否（先输出报告由维护者确认）/ 是]

先读 AGENTS.md（及涉及 UI 时的 .impeccable.md），核对 PR 当前 head SHA：
- 如果 PR 在交接后已更新，记录旧 SHA，并以当前 head 为准重新定位 diff 和验证结果。

严格按两阶段审查：
1. 阶段一（Issue ↔ Spec 一致性）：对照原始 Issue 与 Spec，指出缺失的用户场景、未经确认的假设、安全/兼容性遗漏（如老 Helper XPC、macOS 11+、8 语言、诚实状态）以及验收缺口。发现需求偏差时，明确指出应回到 Spec 的哪一条（AC 编号或章节），不要在产品决策未定前要求直接改代码。
2. 阶段二（Spec ↔ 实现与回归风险）：阅读目标分支与待审 SHA 之间的完整 diff、关联实现、调用方和测试；核对 AC 覆盖、边界条件、错误路径与已有数据兼容性；必要时运行能验证判断的只读/本地检查。

按严重度列出发现（区分「阻塞项 Blockers」与「非阻塞建议」），每条写清文件与行号、触发条件、用户影响、预期与实际行为，以及可复核证据。使用 .agents/skills/feature-delivery/references/templates.md 的独立审查报告结构，注明：审查模型/全新上下文说明、审查 SHA、阶段一结论、阻塞项、已验证项、待验证项（特别是签名实机场景）与结论（`CHANGES_REQUESTED` 或 `APPROVED_AT_SHA <sha>`）。仅在获得维护者明确授权后发布到 GitHub PR。
```

---

## 6. 修复并申请复审

在同一个 PR 中闭环审查发现；涉及需求/产品行为偏差的条目必须先对齐 Spec 与产品决定，再动代码。

```text
请处理这个 PR 的独立审查发现，更新原 PR，并准备好交给独立审查者按新 SHA 复审。

PR 与任务分支：[链接及分支名]
Spec：[最新版本或链接]
审查报告与被审 SHA：[链接、SHA 或正文]
已确认的产品决定：[如有，可留空]
是否已授权直接推送到原 PR：[否（先本地提交并汇报）/ 是]

执行要求：
1. 先核对审查报告基于哪个 SHA，逐条核验每项发现是否在当前代码中依然成立：
   - 成立的实现问题：用聚焦提交修复，并补齐对应回归测试（数据/显示回归同步更新 docs/regression-review.md）。
   - 无需改动的条目：给出可核验的代码/测试证据说明原因，不要盲目迎合修改。
   - 需求或 Spec 偏差：明确指出需更新的 Spec 条目；若涉及未决产品取舍，先停下等待维护者决定再改实现。
2. 按 AGENTS.md 重跑受影响检查与全部适用的必跑门禁（不绕过 pre-commit hook）。
3. 获维护者授权后将修复推送到原 PR。

交付修复交接单：逐条列出发现编号、处理方式、证据与状态，写明旧 SHA、新 `HEAD` SHA、建议复审范围、最新检查结果与待实机验证项，并提醒 PR 在新 SHA 通过独立复审前保持 Draft。
```

---

## 7. 复审、实机证据核验与 Ready 验收

在**独立新会话（优先不同模型，至少全新上下文）**执行。把 Agent 可核验的 SHA/阻塞/CI 与维护者提供的签名实机证据分开对齐到同一个最新 `HEAD` SHA，严格执行 Draft → Ready 门禁。

```text
你是这份 PR 的独立复审与验收者（当前会话为独立新会话）。请基于最新 SHA 核验阻塞项、CI 与实机验收证据，并给出 Draft → Ready 门禁结论。

原始需求与最新 Spec：[链接或正文]
PR：[链接]
待验 head SHA：[完整 SHA]
原审查报告与修复记录：[链接或正文]
最新 CI / 本地检查结果：[链接或命令结果，含对应 SHA]
维护者提供的签名实机验收证据：[机型、macOS/App 版本、签名方式、对应 SHA 与各实机 AC 观察结果；若尚未实测填「待补」]
是否已授权直接发布验收结论或将 PR 标记为 Ready：[否（先输出结论供维护者确认）/ 是]

先读 AGENTS.md，核对 PR 当前 head 与待验 SHA：
- 如 SHA 已变，记录旧 SHA 并以当前 head 重新界定验收范围与证据。

逐项核验：
1. 对照原报告确认每个阻塞项在 `旧 SHA..当前 head` 中已关闭，且修复未引入新回归或 Spec 漂移。
2. 逐条对照 AC-1、AC-2 ...：确认所有自动检查与 CI 均对应同一个当前 `head SHA`；确认所有必需的签名实机 AC 均已有维护者提供的实测证据（绝不把 FakeSMC、VM 绿灯或 SMC 写入成功当成物理风扇/签名行为已验证）。
3. 输出验收结论（验收 SHA、通过项、失败项、待验证项、是否需补记 docs/regression-review.md）：
   - 仅当：独立审查已完成、全部阻塞项已关闭、必跑检查与 CI 在当前 SHA 全绿、全部必需实机场景均有对应当前 SHA 的证据，且二次确认验收期间无新提交时，给出 `READY_CANDIDATE_AT_SHA <head>`（获维护者授权后再标记为 Ready）。
   - 只要仍有未决审查、阻塞项、CI/SHA 不一致、缺失实机证据或验收期间出现新提交，给出 `KEEP_DRAFT`，并逐条列出待修复或待维护者补验的清晰清单。
```
