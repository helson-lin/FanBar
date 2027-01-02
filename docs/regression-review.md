# 面板数据与显示问题复盘

## 控制器已交回系统，面板仍显示温控曲线（#269）

写入成功后，系统可能再次接管风扇。温度保持不变时，曲线会跳过相同输出，面板却继续显示旧的控制状态。单凭转速或写入后的一次回读也无法判断控制权。

在手动控制期间读取每个风扇的模式。连续两次确认丢失控制权后，仅按当前温度或用户选择的固定转速重试一次。无法持续确认时交回系统并提示用户。休眠、切换模式以及原来的恢复定时器优先。

回归测试：`FanControlMonitorTests`、`FanControlRecoveryTests`。覆盖曲线平段、单个风扇被接管、延迟生效、读取失败、重试上限以及交回失败。

### 回读、交回与退出的边界（PR #270）

- 控制服务的注册状态和已有连接可能不同。审批状态改变后，只允许通过现有连接尝试交回控制权，禁止重新接管。交回失败时，面板、通知、CLI 和小组件都不能断言 macOS 已接管；区分 SMC 拒绝和服务断开。确认成功后立即更新小组件，并清除对应错误。
- 退出时先停止轮询，阻止排队中的恢复写入，再等待交回。保留断线保护和退出超时。
- 长时间隔会使以前的失控证据过期，但不能延长未确认的等待时间。曲线写入成功后清除写入前的失控记录，保留已经消耗的重试次数。从采集温度之前开始计时，丢弃过期的恢复操作。

回归测试：`FanControlContinuityTests`、`HelperConnectionLossTests` 和 `RaycastScriptTests`。详见[维护者的六项反馈](https://github.com/helson-lin/FanBar/pull/270#issuecomment-8255649463)。

### 定时交回、曲线编辑和授权变化（PR #270）

- 定时结束或温度传感器失效时，如果 SMC 拒绝交回，旧曲线不能继续显示为生效。结束会话，标记控制权未确认，只重试交回。系统时钟向前跳过截止时间时，在刷新时执行交回；睡眠期间仍暂停计时。
- 曲线编辑与唤醒、重连分开处理。提交一次写入即消耗强制标记，写入失败后仍要检查各风扇模式。恢复写入如果已包含等待温度的编辑，下一次刷新不再重复写入。
- 服务授权缓存可能晚于系统设置。交回之前和异步等待之后都检查授权状态。授权已撤销时只通过现有连接交回，跳过可能重连的回读。

回归测试：`FanControlContinuityTests` 使用模拟时钟、温度和服务，统计被拒绝的写入。详见[维护者的复查意见](https://github.com/helson-lin/FanBar/pull/270#issuecomment-8258625865)。

### 交回期间的异步写入和兼容性测试（PR #270）

- 曲线任务排队后，用户可能切换到自动模式，定时器也可能到期。之前任务仍会写入，迟到的第五次 SMC 拒绝还会启动重试。现在发送前和收到回复后都检查会话，交回开始后忽略旧任务。普通曲线更新不能重连，唤醒或重连时重新确认授权。
- 恢复指令已经包含发送前的编辑，清除这批待处理编辑，保留等待回复期间的新编辑。所有温度读数缺失时，等待下一次采样，不使用图表里保留的历史温度。
- 兼容性测试从自动模式开始，两次交回失败后，原来的模式值无法说明风扇由谁控制。此时标记控制权未确认，CLI 不再报告成功。审批撤销后，用户重试和退出只通过已有连接交回。后台重试成功后也要清除兼容性警告。

普通更新和兼容性测试的回读只使用已有连接。连接检查和获取代理共用同一把锁，避免检查后断线又自动重连。曲线重连沿用固定转速的三次上限，仍然失败时结束会话并尝试交回。兼容性测试失败后，只有所有预期风扇都回读为自动模式，才清除警告。每次回读都要计入测试期间新识别出的风扇。

回归测试见 `FanControlContinuityTests+HandBack.swift` 和 `HelperConnectionLossTests.swift`，覆盖定时到期、断连、唤醒、编辑时序、温度缺失及兼容性测试失败后的 CLI、后台重试和退出。

## 删除自定义预设时，菜单或 CLI 同时启用该预设

设置窗口的删除确认框打开后，菜单和 CLI 仍可切换控制模式。若在 Helper 返回前删除目标预设，控制器无法选中已删除的曲线，却仍会记录这次写入的输出。若切换已完成，旧警告也没有说明删除后将改用“均衡”。

切换期间禁用“删除”，控制器同时拒绝删除请求。确认时重新核对预设名称、运行状态和启动选项。若有变化，显示新的警告并等待再次确认。取消或预设已经不存在时结束操作。

[删除确认规格](../plans/011-preset-deletion-spec.md)对应的 `RefreshDuringModalsTests` 覆盖延迟返回的模拟 Helper、启用后重新确认并切换到“均衡”、启动选项改变后取消删除。保留原来的曲线算法、采样周期、XPC 和存储格式。

## 小组件把示例数据当作真实读数，以及视图重绘丢失状态

根因：

- 小组件读不到快照（应用从未发布，或文件损坏）时，时间线回退到示例数据，桌面上显示 1,800 RPM 与 48 °C，而且固定为中文。
- `Timer.publish(...).autoconnect()` 存为视图的普通属性，父视图每次重绘都会重新订阅。面板与设置每 2 秒重绘一次，30 秒的日志用量扫描因此从不触发，1 秒倒计时约每 2 秒才走一次。
- 风扇图标的 `repeatForever` 动画只在开始转动时取一次周期，之后转速变化不影响图标速度。

修复：

- 已放置的小组件读不到快照时显示“风扇数据不可用”，不显示模式与更新时间；示例数据只用于小组件库预览，并使用系统语言与温度单位。
- 计时器发布者保存在 `@State` 中（`View.onTimer(every:perform:)`）。
- `FanSpin` 记录当前角度，转速周期变化超过 10% 时从该角度以新速度继续转动。
- 曲线画布只在切换预设时重建，编辑控制点后不再重建。

规格见 [010](../plans/010-view-state-and-widget-spec.md)。

回归测试：`FanBarWidgetSnapshotTests`（文件缺失与损坏、示例仅用于预览）、`ViewRedrawTests`（重绘期间计时器仍触发、画布跟随编辑后的控制点）、`FanSpinTests`。

影响范围：小组件、面板与设置的显示。未改动快照文件格式、风扇控制或 XPC 协议；没有新增文案。

## 打开对话框或菜单时温控停止

根因：`FanController` 的刷新计时器只加入默认 run loop 模式。模态对话框打开、菜单或滑块跟踪期间计时器不触发，温度不再采样，曲线也不再更新。删除自定义预设使用 `NSAlert.runModal()`，对话框开着多久，曲线就停多久；此时 XPC 连接仍在，Helper 不会把风扇交还 macOS。

修复：刷新计时器改为加入 common 模式，并在回调中直接刷新，不再排入主队列任务，否则从主队列打开的对话框会让刷新积压并在关闭后一次执行；删除确认改为设置窗口的 sheet，不再嵌套 run loop。规格见 [009](../plans/009-refresh-during-modals-spec.md)。

回归测试位于 `Tests/FanBarTests/RefreshDuringModalsTests.swift`，覆盖模态、菜单跟踪以及从主队列打开对话框期间持续采样，以及确认与取消删除。

影响范围：刷新时机与删除对话框的呈现方式。未改动 Helper、SMC、XPC 协议、曲线计算、睡眠交还、CLI、存储格式或文案。

## 已用内存偏低，应用内存包含联动内存

FanBar 0.16.0 将联动页算进应用，再把应用和压缩内存相加作为已用量。这个和遗漏了可清除页，以及物理内存中没有单列在这些计数器里的部分。用户在 24 GB Mac 上看到菜单栏显示 62%，活动监视器读数约为 69%。

同一份 VM 样本按物理内存减空闲页和文件页计算已用量。应用内存扣除可清除页，联动内存单独显示。图中「其他」承接已用量与已分类内存的差额，灰色缓存只画文件页，避免重复计算。面板、菜单栏和内存压力文案共用已用量，提醒触发条件保持不变。

[内存统计规格](../plans/009-memory-accounting-spec.md)对应的回归测试覆盖 24 GB 样本、不同页大小、零值和计数异常（`SystemUsageReaderTests`）、分段宽度与图例（`MemoryPressureRenderingTests`），以及通知与面板提醒中的已用量（`MemoryPressureAlertCopyTests`）。

## 外接 NVMe 首次读温成功，下一次刷新不可用

在 Predator SSD GM7 1TB 上，同一进程按同一注册 ID 首读成功，之后创建 SMART 插件返回 `0xe00002be`。读取函数只调用插件的 `Release`，未停止已启动的独占客户端。应用留在后台时，下次查询无法再次打开控制器。

在释放查询取得的 SMART 接口后，统一调用 `IODestroyPlugInInterface` 停止并释放插件。查询接口或读取数据失败也经过该清理路径。外接盘与原有 SSD 回退共用此函数，保持原来的设备选择、采样周期和读取错误。

[连续读温规格](../plans/008-nvme-smart-repeat-reads-spec.md)由 `NVMeSMARTTests.testExclusiveClientCanReopenAfterSuccessfulAndFailedSamples` 配合 `Tests/AppleSMCTests/NVMeSMART.c` 验证。模拟独占客户端，检查连续不同读数、创建与查询及读取失败、清理顺序和失败后重试。

## 无头或关屏保活（DarkWake）被误判为系统休眠

根因：Root Helper 的 `SystemPowerObserver` 之前使用旧版 `IORegisterForSystemPower`（`kIOAppPowerStateInterest`），主程序 `FanController` 监听 `NSWorkspace.willSleepNotification` / `didWakeNotification`。在 macOS 内核 `IOPMrootDomain` 中，系统从 FullWake 降级到 DarkWake（失去显示/图形能力，但尚未检查 `PreventSystemSleep` 断言）时就会向所有旧版应用客户端广播 `kIOMessageSystemWillSleep`。当机器在无头模式或关闭显示器时通过 `caffeinate -s` 保持系统不休眠，DarkWake → 真实休眠会被内核取消、机器保持在 DarkWake 持续运行，但旧版通知要等到重新点亮显示器进入 FullWake 才会收到唤醒事件。结果 Helper 在整个无头运行期间将 `isSystemSleeping` 锁死为 `true`，把风扇交回 macOS（转速无法保持 0 RPM 或曲线目标），并拒绝所有预设与手动切换请求（`SYSTEM_SLEEPING`）；主程序也误暂停自动交还计时器。

修复：
- 将电源观察器抽到 `FanBarShared/SystemPowerObserver.swift`，新增纯状态机 `SystemPowerStateMachine` 与运行时动态加载（`dlsym`）的 `IOPMConnectionAPI`，优先通过 `IOPMConnection` 监听系统能力位（`kIOPMCapabilityCPU`、`kIOPMCapabilityVideo`、`kIOPMEarlyWakeNotification`），仅在 `IOPMConnection` 不可用时回退到 `IORegisterForSystemPower`。
- FullWake → DarkWake 期间 CPU 能力位保持开启，状态维持 `.awake`，既不交还风扇也不锁定写入；只有 CPU 能力位清零（真正进入系统休眠 `SYSTEM_WILL_SLEEP_TO_S0`）时才触发 `.willSleep`，并在同步执行完 `driver.restoreAutomatic()` 之后再调用 `IOPMConnectionAcknowledgeEvent` 放行休眠（保留 #114 的硬件保护）。
- 区分真实休眠后的后台 DarkWake 与用户完整唤醒（FullWake）：Helper 在真实休眠唤醒（含 SSH/WoL 无头唤醒）后解除写入拦截，并记录 `needsAutomaticRestore`，避免休眠后的短暂 DarkWake 抖动反复触发冗余 SMC 写入；主程序通过新增的纯协调器 `SystemPowerSleepCoordinator` 与可注入的 `SystemPowerRuntime` 接入同一 `SystemPowerObserver`，在真实休眠及休眠后的后台 DarkWake 期间暂停后台曲线轮询、延迟曲线写入、启动预设、锁死重试与唤醒重施，跨 `Sleep → DarkWake → Sleep` 保留首次休眠剩余的自动交还倒计时，且仅在用户/CLI 显式切换真正成功后才解除休眠暂停。

回归测试：
- `Tests/FanBarHelperTests/SystemPowerObserverTests.swift`：`testHeadlessDarkWakeFromFullWakeNeverTriggersSleep`、`testRealSleepClearsCPUCapabilityAndRecoversOnFullWake`、`testDarkWakeAfterRealSleepTransitionsCleanlyToSleepOrFullWake`、`testCapabilityConnectionHoldsRealSleepUntilHandlerReturnsAndSkipsDarkWake`、`testCapabilityConnectionFailuresCleanUpAndFallBackToLegacySystemPower`，以及旧路径映射与时序测试。
- `Tests/FanBarHelperTests/FanBarHelperServiceTests.swift`：`testHeadlessDarkWakeKeepsFanControlAndAllowsPresetSwitches`、`testSleepAfterReadOnlyQueriesOrCleanHandBackSkipsRedundantSMCWrites`、`testFailedSleepHandBackRetriesOnNextSleep`。
- `Tests/FanBarTests/FanControllerSleepTests.swift`：`testSleepCoordinatorPreservesRemainingTimerAcrossSleepDarkWakeSleepCycles`、`testSleepCoordinatorLiftsPauseOnSwitchAndResumesPausedTimerWhenNotResetting`、`testFullWakeToDarkWakeKeepsCurveTicksAndRestoreTimerActive`、`testRealSleepAndPostSleepDarkWakeSuppressCurveTicksDeferredApplyAndConnectionResetUntilFullWake`、`testSleepDarkWakeSleepPreservesRemainingRestoreTimerAcrossStandby`、`testFailedOrRejectedSwitchDuringSleepOrDarkWakeKeepsPauseAndReappliesOnFullWake`、`testSuccessfulExplicitSwitchDuringDarkWakeResumesControlAndRestoresFrozenTimerWhenNotResetting`、`testStartupPresetAndSMCLockoutRecoveryWaitWhilePausedForSleep`。

影响范围：Helper 与主程序的系统休眠/唤醒状态检测。未改动 `FanBarHelperProtocol` XPC 签名、SMC 转速上下限校验、硬件解锁逻辑、CLI 契约、存储格式或本地化文案。

## Helper 退出后界面仍显示手动模式

根因：固定转速或温度稳定的曲线没有正在进行的 XPC 请求。Helper 此时退出，`HelperClient` 的中断和失效回调只清除连接，不通知 `FanController`；控制器只在自身请求超时后才会重新应用模式。结果界面继续显示手动模式，却不再写入。Helper 正常退出时已把风扇交回 macOS；崩溃时则无人交回，风扇可能停在最后的目标转速（按代码推断，未在实机观察）。

修复：
- `HelperClient` 在曾经应答过的连接丢失时通知一次；从未应答的连接和自身主动关闭的连接不通知，避免服务不可用时无限重试。
- 控制器收到通知后立即检查服务状态，并重新应用当前模式。固定转速连续三次连不上服务时结束会话，切回自动并显示提示；服务已被关闭时直接结束会话。仅状态变化而连接仍可用时保持会话。睡眠期间不写入，完整唤醒后先核对服务状态再恢复定时器和重新应用，避免定时器抢在刷新前宣布未确认的 macOS 接管。
- 曲线模式的强制重写状态在短暂缺温期间持续保留，温度恢复原值后仍会下发而不被死区吞掉；等待忙碌切换期间不消耗重写次数，切换成功后覆盖恢复，失败后立即接续恢复或结束旧会话。
- 服务丢失或无响应时，用户选择自动或定时结束的请求即使失败也会结束会话，不再重写旧转速；此前恢复请求失败后，待执行的重新应用会覆盖用户的选择（超时路径早已存在同样问题）。
- 在 Helper 确认交回之前，界面不再声称由 macOS 管理；每 30 秒最多保持一个未确认交回请求在途，并在挂起恢复后重新检查休眠、模式与会话状态；后台确认成功后自动清除对应的恢复失败横幅，但不影响之后的无关错误。

回归测试：`HelperConnectionLossTests` 与 `HelperConnectionLossEdgeTests` 通过匿名 `NSXPCListener` 使用真实 XPC 连接，覆盖固定转速、稳定曲线、服务不可达、服务被关闭、仅状态变化、睡眠与唤醒定时竞态、短暂缺温后曲线恢复、忙碌切换不耗尽恢复次数、未确认交回合并与休眠重检、匹配失败横幅清理与无关错误保留、未应答连接、超时、丢失期间选择自动、定时结束，以及新 Helper 拒绝写入；`FanControllerSleepTests` 覆盖恢复请求超时和唤醒后重写失败不计入兼容性证据；`ControlNoticeTests.testServiceStoppedNoticeNamesTheEndedModeAndOffersARetry` 覆盖提示文案。规格见 [011](../plans/011-helper-connection-loss-spec.md)。

影响范围：仅主程序的控制路径与提示。未改动 Helper、`FanBarHelperProtocol`、SMC 转速上下限、CLI、存储键或文件格式。

## 菜单栏旋转风扇图标呈逆时针转动

根因：两条菜单栏图标动画路径的坐标系旋转符号均与屏幕顺时针方向相反：
1. Apple silicon 路径的 `MenuBarIconRotor` 挂载在 `isFlipped = true`（Y 轴向下）的状态栏按钮与 `RotorHostView` 中，`transform.rotation.z` 从 `0` 动画到 `-2π` 在屏幕空间表现为逆时针。
2. Intel / 帧替换路径的 `MenuBarIconStyle.rotatedIcon` 在非翻转（Y 轴向上）的 `NSImage` 绘图上下文中向 `NSAffineTransform.rotate(byDegrees:)` 直接传入正角度，同样产生屏幕逆时针旋转。

修复：
- `MenuBarIconRotor` 将 `transform.rotation.z` 目标值由 `-2π` 改为 `+2π`，在翻转坐标系中沿屏幕顺时针旋转。
- `MenuBarIconStyle` 将 `NSAffineTransform.rotate(byDegrees:)` 角度取反（`-degrees`），使 `MenuBarIconAnimator` 递增角度帧在屏幕上顺时针步进，与面板内 `SpinningFanGlyph` 一致。保留 0 RPM 惯性停转与转速映射。

回归测试：
- `Tests/FanBarTests/MenuBarIconRotorTests.swift`：`testRotorAnimationTurnsClockwiseInFlippedButtonGeometry`，验证翻转按钮坐标系下动画目标角为 `+2π` 且单步矩阵将 12 点钟位置旋向 3 点钟方向。
- `Tests/FanBarTests/MenuBarIconStyleTests.swift`：`testRotatedIconTurnsClockwiseInScreenCoordinates`，以不对称测试图像验证正角度在屏幕坐标中顺时针旋转。
- `Tests/FanBarTests/MenuBarIconAnimatorTests.swift`：`testAdvancingFramesRotateClockwiseInScreenCoordinates`，验证帧替换路径随时间推进的量化帧在屏幕上顺时针转动。

影响范围：菜单栏动态风扇图标的旋转方向。未改动转速映射、0 RPM 停转、风扇控制、SMC、Helper、XPC 协议、CLI 或文案。

## 温控曲线转速卡死在同一数值、实时圆点偏离曲线

根因：`FanCurveProfile.minimumFractionStep`（可在「高级 → 每步最大变化」选为 2%）与 `FanController.curveUpdateDeadband` 同为 32 位浮点数 `Float(0.02)`。`FanCurveControlTarget.fraction` 按 `previousFraction ± 0.02` 限幅后，在 `[0.50, 1.00]` 区间（含 66%）以及多个低区间的 IEEE-754 单精度舍入结果满足 `abs((previous ± 0.02) - previous) == 0.019999981 < Float(0.02)`。`FanController.updateTemperatureCurve` 更新 `curveTemperatureCelsius` 后在死区判断处直接返回，永久丢弃后续升速与降速写入，导致转速锁死且曲线图上的实时圆点脱离曲线（直到切换预设跳过死区才恢复）。此外，当剩余差值小于 2%（例如 `1% → 0%` 停转、`99% → 100%` 满转，或奇数峰值预设 65%/85%/95% 的最后 1%）时，原有死区也会阻止曲线收尾到达端点。

修复：
- 将死区与是否下发判断提取到纯函数 `FanCurveControlTarget.shouldApply`（常量 `updateDeadband = 0.02`），引入 `roundingTolerance`（`1e-5`）吸收单精度浮点舍入误差，确保 2% 最小步进在 `0%–100%` 任一位置上下调节都不会被死区吞掉，同时继续抑制非端点的 2% 以内抖动。
- 在 `FanCurveControlTarget.fraction` 中消去多步累积到目标 `1e-5` 以内的单精度尾差，避免降速到 0% 前多出一拍微小正值（仍按硬件最低转速运行）。
- 对到达曲线下界（如 0% 怠速）或上界（如 100% 满速或预设峰值 65%/85%/95%）的过渡放行死区，避免卡在距端点 1% 处；离开端点的小幅抖动仍受死区抑制。
- `FanController.updateTemperatureCurve` 改用 `FanCurveControlTarget.shouldApply`，移除重复的私有 `curveUpdateDeadband`。

回归测试位于 `Tests/FanBarTests/FanCurveControlTargetTests.swift`：
- `testMinimumStepNeverStallsAtDeadbandAcrossAllIntegerPercentages`：遍历 `0%–100%` 全部整数百分比的升速与降速，断言 2% 最小步进永不被死区吞掉。
- `testExtremePresetAtMinimumStepConvergesFromSixtySixPercentToMaxAndIdle`：复现 #209 截图场景（Extreme 在 88°C 卡在 66%），验证多拍收敛到精确 100% 并降温回精确 0% 怠速。
- `testAllBuiltInPresetsConvergeEndToEndAtMinimumAndDefaultSteps`：覆盖四个内置预设（含奇数峰值 65%/85%/95%）在 2% 与 5% 步进下的双向端到端收敛。
- `testSubDeadbandInteriorJitterRemainsSuppressed`、`testEndpointReachabilityFinishesIdleAndMaximumTransitions`、`testForceAndMissingPreviousFractionAlwaysApply`：覆盖非端点抖动抑制、端点可达性、强制重写与失败后无基值恢复。

影响范围：智能温控曲线的步进收敛与死区过滤。未改动 SMC 驱动、Helper、XPC 协议、硬件转速上下限、睡眠交还、CLI、存储格式或本地化文案。

## 菜单栏变暗时风扇图标与上下叠放读数仍保持高亮

根因：非活跃显示器的菜单栏变暗时，AppKit 会切换状态项的活跃状态并递归标记按钮及其 `NSView` 子视图重绘，但 `NSColor.labelColor` 在深色/浅色外观下仍解析为全亮前景色，只有 `NSStatusBarButtonCell` 自身的模板绘制管线会套用变暗状态。FanBar 的两处自定义绘制均绕过了该管线：
1. `MenuBarIconRotor` 把着色层直接挂在 `button.layer` 下，既收不到 AppKit 对 `NSView` 子视图的变暗重绘通知，也只读取 `NSColor.labelColor.cgColor`。
2. `StackedReadoutView` 直接以 `.foregroundColor: NSColor.labelColor` 绘制两行文字，没有经过 `NSStatusBarButtonCell` 的模板图像绘制。

修复：
- 新增 `MenuBarButtonTint`，通过 `NSButtonCell.drawImage(_:withFrame:in:)` 绘制 4×4 模板色块来采样按钮当前实际的前景色（窗口色彩空间不兼容 8-bit RGBA 上下文时自动回退 sRGB，仅在采样为空时回退到 `labelColor`），并提供 `appearsDisabled` 观察辅助以把状态按钮的变暗切换及时通知给 layer-backed 子视图。
- `MenuBarIconRotor` 改为通过轻量的 `RotorHostView`（`isFlipped = true`、`wantsUpdateLayer = true`、不拦截点击、无 Core Image 过滤器）承载旋转层，在 `updateLayer()`、外观变化、backing 属性变化及 `appearsDisabled` 切换时刷新着色与缩放比例，并在 `detach()` 中清理半挂载状态。
- 将叠放读数拆为 `MenuBarStackedReadoutView`，缓存模板文字 `NSImage` 并交由父按钮的 `NSButtonCell.drawImage(_:withFrame:in:)` 绘制，观察父按钮 `appearsDisabled` 触发重绘，同时保持无固有尺寸，不触发多显示器重绘循环。

回归测试：
- `Tests/FanBarTests/MenuBarIconRotorTests.swift`：`testSpinningIconTintDimsWhenStatusButtonDims`、`testButtonTintRetriesSRGBWhenPreferredColorSpaceIsIncompatible`、`testDetachRemovesHostViewAfterPartialAttachment` 与 `testButtonTintFallsBackToLabelColorWhenCellDrawsNothing`，覆盖深浅色变暗、`appearsDisabled` 自动同步、backing 缩放与着色刷新、非兼容色彩空间回退 sRGB、点击透传与半挂载清理；原有 `testSpinningIconUsesNoBackdropOrCoreImageFilters` 继续约束无滤镜。
- `Tests/FanBarTests/MenuBarStackedReadoutViewTests.swift`：`testStackedReadoutDimsWhenStatusButtonDims`、`testStackedReadoutInvalidatesCachedTemplateWhenTextChanges` 与 `testStackedReadoutRendersStandaloneAndHandlesEmptyState`，验证深浅色下 `appearsDisabled` 触发重绘与亮度/透明度下调、挂载状态下文本变更失效模板缓存，以及空文本与独立渲染路径。

影响范围：主菜单栏项的旋转图标与「温度与转速（上下排列）」读数渲染。未改动风扇控制、SMC、Helper、XPC 协议、CLI、存储格式或本地化文案。

## 启动盘与 CPU 详情直接切换时出现空白

根因：启动盘与 CPU 详情共用 `PanelResourceList` 上的一个 `@State private var isDetailRevealed`，且 `.onAppear` 挂在外层 `.id(detail)` 之外。已展开其中一项后直接点另一项切换时，`setExpanded` 先将 `isDetailRevealed` 设为 `false`，但外层详情容器并没有离开视图树，`.onAppear` 不会再次触发，导致新展开的详情区停留在 `.opacity(0)`、占满高度却只显示空白。

修复：将详情入场状态拆到 `PanelDetailReveal`（`PanelDetailRevealStyle` 与 `PanelDetailRevealModifier`），挂在启动盘与 CPU 各自的分支视图上；每次切换分支都会挂载全新的揭示状态，且状态只单向从隐藏过渡到显示（关闭动画或开启减少动态效果时初始即完全可见），不再在切换时把共享状态写回隐藏。`setExpanded` 与 `FanMenu.updateContentHeight` 的无插值即时调高行为保持不变。

回归测试：`Tests/FanBarTests/PanelResourceDetailSwitchTests.swift` 的 `testSwitchingDirectlyBetweenDiskAndCPUDetailsNeverLeavesDetailBlank` 与 `testRevealStyleIsImmediatelyVisibleWhenAnimationsAreOff`，分别验证开启与关闭面板动画时，启动盘 → CPU → 启动盘及快速连续切换后详情区域实际像素可见、不会出现空白。

影响范围：菜单面板中资源区详情的显现过渡。未改动风扇控制、SMC、Helper、XPC 协议、CLI、存储格式或本地化文案。

## 曲线上除了最后一个点都点不中

根因：控制点的拖动手势和悬停写在 `.position()` 后面。macOS 15 的 SwiftUI 会让这个修饰符之后的命中区域变成整张曲线图，后画的点（温度最高、最靠右）接走每一次按下。手势里虽然判断了距离，但事件已经被这个点吃掉，不会再传给左边的点。点与点相距几十度时也会发生，不是热区重叠。macOS 27 已把 `.position()` 的命中收回到圆点本身，所以在这台系统上点得出厂曲线的每个点。

修复：手势、悬停、帮助和辅助功能都放在 `.position()` 之前，并用 28 pt 的圆形作为命中形状。温度读数改成 overlay，避免高亮时把热区撑大。

回归测试：`Tests/FanBarTests/FanCurvePointSelectionTests.swift` 的 `testEarlierCurvePointStaysSelectableAfterALaterPointIsSelected`。先点最右边的点，再点最左边和中间的点，三次都应选中指针下的那个点。

影响范围：设置里的温控曲线编辑。未改曲线计算、控制点排序、步进器、SMC、睡眠交还或文案。

## 旋转的菜单栏图标让菜单栏出现品红色块

根因：Apple silicon 上旋转图标是在按钮自己画的静止图标之上叠一层 Core Animation 转子，再用 Core Image 背景过滤器把静止图标擦掉。WindowServer 每帧都要重绘该过滤区域，在双显示器的 Mac mini M4 上表现为 FanBar 与相邻 app（如 Stats）的菜单栏项闪出品红色块、整项消失再出现、窗口服务器占用升高。0.9.0 的主菜单栏项还在每次刷新时无条件重写标题、字体与提示文字，每次写入都让 AppKit 对所有显示器的菜单栏重新快照。

修复：转子不再使用任何过滤器，旋转期间按钮持一张与图标同尺寸的透明占位图，图标槽位不塌陷。新增 `MenuBarButtonContent` 与 `MenuBarButtonWriter`，逐属性比对后只写入变化项；同一轮 run loop 内多次控制器变更合并为一次刷新；资源项宽度改为按按钮自身对最宽标题的排布计算。

回归测试：

- `Tests/FanBarTests/MenuBarButtonContentTests.swift`：用计数按钮证明读数不变时不写按钮、变化时只写标题，叠放模式的值变化不动标题，切换模式同时改标题与图标位置。
- `Tests/FanBarTests/MenuBarIconRotorTests.swift`：`testSpinningIconUsesNoBackdropOrCoreImageFilters` 遍历按钮下所有图层，断言没有 `filters`、`backgroundFilters`，且 `layerUsesCoreImageFilters` 为假。
- `Tests/FanBarTests/MenuBarIconAnimatorTests.swift`：`testRotorSpinsWithoutSwappingTheButtonImage` 断言旋转时按钮持透明占位图（与静止图标不同实例、同尺寸），而非静止图标本身。
- `Tests/FanBarTests/MenuBarResourceTests.swift`：`testItemWidthMatchesTheButtonsOwnFitForTheWidestTitle` 断言资源项宽度不小于按钮对最宽标题的排布宽度，且不超过 2 pt。

影响范围：菜单栏项的绘制方式与刷新时机，以及资源项宽度。未改动 SMC 访问、硬件边界、自动模式交还、XPC 协议、CLI、存储格式、设置键或七种语言文案。副显示器的菜单栏在旋转期间显示空槽：渲染服务器不复制状态项的子层，这是去掉过滤器的代价。未在真机验证品红色块消失与 WindowServer 负载回落。

## 无风扇时用量重复采样

根因：风扇读取失败会清空 SMC 连接。旧版 `refresh()` 在采样用量后调用重连方法，重连方法又调用 `refresh()`，导致同一次刷新采样两次。第二次 CPU 计数差分的时间窗口极短，历史也会重复追加。

修复：连接恢复在当前刷新内完成，用量每次刷新只采样一次。空风扇列表是有效读数，不触发重连。

回归测试位于 `Tests/FanBarTests/FanControllerReadingTests.swift`：

- `testEachRefreshSamplesUsageOnceAcrossFanReadFailuresAndRecovery`：持续读取失败及恢复时，采样次数和历史条数保持一致。
- `testEmptyFanListSamplesUsageOnceAndKeepsTheConnection`：无风扇时保持连接，逐次检查采样次数、核心读数、历史顺序及长度上限。
- `testUnavailableSMCStillSamplesUsageOncePerRefreshAndRecovers`：连接完全不可用时，用量仍按一次刷新一次采样更新，恢复时不重复采样。

## 模式行写死 CPU

根因：模式行用了正确的控制温度，却在文字中固定写 CPU。只测温度选择函数无法发现显示名称错误。

修复：面板模式行根据所选温度来源生成说明，与控制逻辑共用温度选择规则。GPU 缺失并回退到 CPU 时明确说明；SSD 缺失时显示无读数，不借用 CPU 温度。

回归测试位于 `Tests/FanBarTests/FanCurveSensorDisplayTests.swift`：

- `testPanelModeLineNamesItsActualTemperatureSource`：直接测试面板使用的模式说明函数，覆盖 CPU、GPU、SSD 和 CPU/GPU 较高者。CPU 平均值和最高值刻意设置为不同数值。
- `testPanelModeLineHandlesMissingSensorsAndOtherModes`：覆盖 GPU 回退、SSD 缺失、无温度数据、自动模式和固定模式。

## 磁盘总览掩盖启动盘空间不足

根因：把多个卷的容量加总后判断剩余空间。其他卷的空闲空间不能用于启动盘，但会把启动盘告警稀释为正常。

修复：总览明确显示启动盘，容量、剩余空间、使用比例和告警均来自挂载点 `/`，不依赖卷的排列顺序。启动盘读数缺失时显示无数据，不用其他内置卷或外置卷代替。展开列表仍显示每个卷及各自的告警。

回归测试位于 `Tests/FanBarTests/PanelDiskOverviewTests.swift`：

- `testStartupDiskFullWarningSurvivesLargeExternalVolume`：启动盘空间不足、大容量外置盘空闲时仍告警，并验证所有总览数字来自同一卷。
- `testStartupDiskLowSpaceUsesAbsoluteAndPercentageThresholds`：分别覆盖固定剩余容量及剩余比例触发的预警。
- `testHealthyStartupDiskIsNotReplacedByFullExternalVolume`：总览名称和数据的范围一致，不混用其他卷。
- `testMissingStartupDiskDoesNotBorrowOtherVolumesCapacity`：覆盖无磁盘、仅外置卷及仅数据卷的情况。
- `testFreeSpaceThresholdBoundaries`：覆盖临界值，防止边界判断回退。

## 菜单栏设置的资源分组保留旧语言

根因：资源行已监听界面语言，但外层 `MenuBarResourceSettings` 只观察控制器；读数不变时，分组标题和说明没有语言依赖，可能保留切换前的文本。仅重建行内 Picker 没有覆盖整个分组。

修复：外层分组监听语言偏好，并以语言作为视图标识，切换时一并重建标题、说明和资源行，不依赖新读数触发刷新。

回归测试：`MenuBarResourceLanguageTests.testResourceSectionRepaintsWithoutNewReadings` 在固定读数、外观、Locale 和资源偏好下，对比保留视图与同语言新视图，覆盖六种界面语言。修复前简体和繁体中文比较失败，修复后通过。原有 `SettingsLanguageRefreshTests` 继续检查全部设置页的语言切换。

## 菜单栏快捷键设置保留旧语言

根因：快捷键设置区只观察快捷键状态，`fanBarText` 读取的语言偏好没有触发该视图刷新。

修复：快捷键设置区观察语言偏好并更新视图的 Locale，使标题、说明和按钮随语言切换。

回归测试：`MenuPanelShortcutTests.testShortcutSettingsRepaintWhenOnlyTheInterfaceLanguageChanges` 固定快捷键状态，将从法语切换到简体中文后的渲染结果与新建视图比较。`SettingsLanguageRefreshTests` 覆盖设置各页的七种界面语言。

## macOS 11 批准后控制服务仍未启用

根因：macOS 11–12 没有 `SMAppService`，走 launchd 旧路径。旧版把守护进程 plist 写进当前用户的临时目录，再以管理员身份执行 `launchctl bootstrap system <临时文件>`。launchd 只接受属主为 root、其他用户不可写的系统域 plist，因此用户批准授权提示后命令仍失败，服务保持未启用。即使加载成功，临时 plist 随即被删除，重启后服务也会消失。该问题自 v0.4.0 引入旧路径起就存在，不是 #155 引入的。

修复：新增纯类型 `LegacyHelperDaemon`，安装改为由管理员脚本完成全部步骤：

- 把助手连同其读取版本号用的 `Info.plist` 和 macOS 11 缺少的 Swift 并发运行库，复制到 root 所有的 `/Library/PrivilegedHelperTools/local.fanbar.helper/`，保持原有相对路径；复制后用 `codesign` 校验副本由同一团队签名。旧版 launchd 不校验签名，若直接运行用户可写的应用包内文件，任何以用户身份运行的进程都能替换助手并在重启后获得 root。
- 由 root 脚本直接写入 `/Library/LaunchDaemons/local.fanbar.helper.plist`（root:wheel、0644），不再从用户临时目录复制，避免输入密码期间被替换。
- 先卸载已加载的任务并清除禁用标记，再加载。任务标签改为与 macOS 13+ 一致的 `local.fanbar.helper`。卸载时任务未加载也不报错，并删除 plist 和助手副本。
- 升级到 macOS 13+ 后，若仍有旧版 plist，先删除旧安装再通过 `SMAppService` 注册，避免同名任务冲突。
- 未签名或 ad-hoc 构建不安装（这类助手本来就会拒绝所有客户端）。

macOS 13+ 的 `SMAppService` 注册方式和助手的客户端认证未改动；读取自身团队 ID 的代码移到 `FanBarShared/OwnCodeSignature.swift` 供应用和助手共用，行为不变。

回归测试位于 `Tests/FanBarTests/LegacyHelperDaemonTests.swift`：

- `testMacOS11InstallLoadsARootOwnedPlistFromLaunchDaemons`：传入 macOS 11，要求 plist 属主为 root:wheel、权限 644，并从 `/Library/LaunchDaemons` 加载。
- `testMacOS11JobPlistIsWrittenByRootNotCopiedFromTheUser`：plist 由 root 脚本写入，内容可解析，不引用用户临时目录。
- `testMacOS11RootRunsAVerifiedRootOwnedCopyOfTheHelper`：任务运行 root 所有的副本；复制、改属主、校验签名、加载依次进行。
- `testMacOS13RemovesALeftoverLegacyInstallBeforeRegistering`：13 及以上有旧 plist 时先删除，11、12 不受影响。
- `testInstallScriptCopiesTheHelperLayoutAndWritesAValidPlist`、`testInstallScriptStopsBeforeLoadingWhenTheSignatureCheckFails`、`testInstallScriptFailsWhenBootstrapFailsAndRemoveSucceedsWithoutAJob`：在临时目录中实际运行生成的脚本（仅替换 chown、codesign、launchctl），验证复制结果、签名失败时不加载、加载失败返回非零。
- `testUnsignedBuildsInstallNothing`、`testBigSurAndMontereyRegisterTheHelperThroughLaunchd`、`testMacOS11StatusFollowsWhetherTheJobIsLoaded` 等覆盖其余分支。

## 后续约束

- 刷新入口负责采样次数，重连不得再次进入刷新入口。
- 显示名称和显示数值必须来自同一数据来源；测试覆盖实际面板使用的说明函数。
- 容量汇总用于统计，单卷告警按单卷判断；测试同时检查状态、名称和数值范围。
- 明确区分读取失败、合法的零值和缺少数据，不用零值或其他设备数据掩盖缺失。

## 温度日志与 Raycast 脚本的文件写入

根因：
1. `TemperatureLogWriter` 只在日期或列变化时重新打开文件。记录期间删除、移动或替换当前 CSV 后，已打开的句柄仍可写入，之后的行进入用户看不到的旧文件，界面却继续显示“正在记录”。此外，重新打开时间戳回退文件时从基础路径重算会反复新建文件，`firstLine(of:)` 直接裁剪换行并解码整段 4 KB 前缀会误改仅含表头的 CRLF 文件或在 UTF-8 跨边界时误判表头。
2. “温度历史”设置页在主线程读取日志文件夹的大小，出现时和每 30 秒各读一次。文件夹位于休眠或网络磁盘时，会阻塞同在主线程的风扇曲线循环；切换文件夹时若只拦截迟到回调而不绑定目录，旧文件夹容量会残留到新目录返回前。
3. `RaycastScriptsInstaller` 先删除旧脚本，再非原子写入新脚本。写入中断（例如磁盘已满）会留下残缺脚本，其摘要与清单和应用包都不一致，因此被当作用户的修改，不再更新；清单写入失败或暂时不可读时也会丢失既有记录，导致脚本滞留旧版本。

修复：
- `TemperatureLogWriter` 每次写入前比较句柄与路径的设备号和 inode，基础路径和列未变时优先重开或重建当前 `openedURL`（含写入失败后恢复），续写前补齐缺少的末尾换行符；`firstLine(of:)` 按字节定位首个 LF，拒绝 CR/CRLF 表头且只解码表头行。
- 文件夹统计移到日志的串行队列，上一次读取未结束时只保留最新请求；抽出 `TemperatureLogFolderUsage` 将缓存容量绑定到所选目录，切换目录立即隐藏旧统计并忽略迟到回调。
- `RaycastScriptsInstaller` 改为原子替换，无法读取的脚本保持不变；仅在清单缺失时初始化空记录（不可读、断链或损坏时中止且不覆盖原清单），替换脚本前先原子落盘新旧摘要，完成后收敛为单摘要格式。

回归测试：`TemperatureLogTests`（删除重建、替换续写、补末尾换行）、`TemperatureLogReopenTests`（时间戳回退文件替换/删除/不兼容分叉/失败恢复、仅表头 CRLF 保留原文件、跨 4 KB UTF-8 边界续写）、`TemperatureLogMaintenanceTests`（主线程不阻塞与目录切换缓存隔离）、`RaycastScriptsInstallerTests`（原子替换失败重试、部分失败后继续升级、清单写失败不遗弃、未收敛多摘要恢复、清单不可读/断链/损坏保护、不可读脚本保留）。

影响范围：CSV 格式、文件名、保留策略、偏好设置键和脚本内容均未改变。旧版本已经留下的残缺脚本无法与用户的修改区分，需删除该文件后由 FanBar 重新写入。
