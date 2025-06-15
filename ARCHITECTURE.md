# Live Voicemail for Chinese — Architecture Spec

## 1. 项目信息

- **展示名**：Live Voicemail for Chinese
- **包标识**：`com.starmoor.livevoicemailcn`
- **代码前缀**：`LVM`
- **目标环境**：iPhone 15 Pro / iOS 17.2 / roothide Dopamine 3（源码兼容 rootless 构建）
- **V1 范围**：零配置无感启用——不改系统语言与地区，直接解锁原生「实时语音留言」开关、打通中文端侧实时转写与可用中文问候语、保证录音留存与中途接听。

---

## 2. 进程与产物边界

遵循「不同进程拆独立 dylib + 精准 Filter」原则，隔离 UI 门禁、通话服务与端侧语音识别：

| Dylib | Filter 目标 | 职责 |
| --- | --- | --- |
| `LVMGate.dylib` | `Bundles`: `com.apple.Preferences`、`com.apple.InCallService`、`com.apple.mobilephone` | 懒加载 Hook `TelephonyUtilities` 地区门禁，露出设置开关、来电实时转写卡片与电话 App 留言入口 |
| `LVMCore.dylib` | `Executables`: `callservicesd` | 放行 `callservicesd` 门禁，确保 `AVCCaptionsConfig` 传入中文转写 locale |
| `LVMASR.dylib` | `Executables`: `avconferenced` | 仅针对 `callscreeningcaptions` 任务对齐中文识别 locale，并将端侧中文模型不支持的私有 `taskHint (1004)` 映射为连续听写模式 `Dictation (1)`，不干扰 FaceTime 实时字幕 |

---

## 3. Hook 清单

> 每次增删改 Hook 时必须同步更新本节。

### `LVMGate.dylib` (`com.apple.Preferences`, `com.apple.InCallService`, `com.apple.mobilephone`)
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，通过 `_dyld_register_func_for_add_image` + `dispatch_once` 线程安全懒加载 `MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。

### `LVMCore.dylib` (`callservicesd`)
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，`MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。
- `AVCCaptionsConfig` / `-setLocale:`：系统主语言为中文时确保传入中文 ASR locale（简体默认 `zh_CN`，繁中按端侧资产可用性自动回退 `zh_CN`）。

### `LVMASR.dylib` (`avconferenced`)
- `VCAudioCaptions` / `-setLocale:`：仅对 `callscreeningcaptions` 任务兜底修正转写 locale 为中文。
- `VCAudioCaptions` / `-createRecognizer:`：在 `_captionsQueue` 上直接读写 `_locale` ivar（规避 `self.locale` 导致的同队列 `dispatch_sync` 死锁），按类 ivar layout 安全管理 MRC/ARC 引用计数，防止识别器初始化时 `_locale == nil` 回退英文。
- `SFSpeechRecognizer` / `-recognitionTaskWithRequest:delegate:`：仅对中文来电筛选识别请求，将私有语音留言 `taskHint (1004)` 映射为 `SFSpeechRecognitionTaskHintDictation (1)`，规避中文端侧模型报 `Failed to find task for recognizer`。

---

## 4. 模块与数据边界

- `src/Common/LVMLog.h`：统一 `os_log_t` 句柄（subsystem `com.starmoor.livevoicemailcn`）。
- `src/Common/LVMGateHook.{h,m}`：线程安全的 `TUCallScreeningEnabledForCurrentLocale` 懒加载 Hook。
- `src/Common/LVMLocaleHelper.{h,m}`：读取 `AppleLanguages` 主语言并按端侧 ASR 资产可用性（带锁缓存）解析目标中文 `NSLocale`。
- `src/Hooks/LVMGate.x` / `LVMCore.x` / `LVMASR.x`：各进程薄胶水 Hook 入口。
- 系统原生数据库与配置目录只读，卸载 `.deb` 后零残留。

---

## 5. 真机实测防卡点（iOS 17.2）

- **`avconferenced` 语言环境失真**：系统语言设为简体中文时，`avconferenced` 进程内 `NSLocale.currentLocale` 仍返回 `en_CN`，不可用于判断系统主语言，必须通过 `CFPreferencesCopyValue` 读取 `AppleLanguages`。
- **`VCAudioCaptions -createRecognizer:` 同队列死锁**：该方法执行在 `_captionsQueue` 上，内部调用 `self.locale` getter 会触发同队列 `dispatch_sync` 死锁并导致 `avconferenced` 崩溃；只能直接读写 `_locale` ivar，并校验 ivar 类型编码与类 MRC/ARC 布局管理引用计数。
- **中文端侧 ASR 缺失语音留言任务**：`localspeechrecognition` 加载的中文端侧模型 `com.apple.siri.asr.assistant` 不含私有 `taskHint=1004` 任务，会报 `Failed to find task for recognizer` 并让界面长期停在 `waiting`；必须将中文来电筛选请求映射为 `Dictation (1)`。
- **共享组件作用域红线**：`VCAudioCaptionsCoordinator` 与 FaceTime 实时字幕共用，切勿无条件 Hook 其 locale 设置；`LVMASR` 仅限拦截 `callscreeningcaptions` 任务。
- **问候语 TTS 依赖 Siri 语音**：`callservicesd` 原生复用系统 `zh_CN` 文案并用当前中文 Siri 语音合成 `GreetingWithTone.m4a`；无可用中文 Siri 语音时原生逻辑会回退 `en-US`（关闭 Siri 后的完整真机表现未实测）。
- **守护进程沙盒与探针限制**：`avconferenced` 与 `callservicesd` 沙盒禁止写 `/tmp`，日志统一走 `os_log` 并用 `idevicesyslog` 实时观测；独立 CLI 探针因缺 `com.apple.private.speech-recognition` entitlement 无法拉起端侧识别，ASR 排障须在真实守护进程链路内进行。

---

## 6. 实施进度

- **Phase 0（已完成）**：真机提取分析 iOS 17.2 门禁、问候语 TTS 与 `VCAudioCaptions` -> `localspeechrecognition` 管线。
- **Phase 1（已完成）**：解锁原生「实时语音留言」开关与来电筛选入口，验证原生中文 Siri 问候语自动合成。
- **Phase 2（已完成）**：定位并修复 `VCAudioCaptions` `_locale` 竞态死锁与 `localspeechrecognition` `taskHint=1004` 模型任务缺失，打通中文端侧实时转写。
- **Phase 3（已完成）**：按进程拆离、移除未限定作用域的 `VCAudioCaptionsCoordinator` Hook、加固线程安全与 ivar 类型校验、清理调试日志，完成 roothide + rootless 双方案构建验证。
