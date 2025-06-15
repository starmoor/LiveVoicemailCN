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
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，通过 `_dyld_register_func_for_add_image` 过滤镜像路径 + `dispatch_once` 线程安全懒加载 `MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。

### `LVMCore.dylib` (`callservicesd`)
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，`MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。
- `AVCCaptionsConfig` / `-setLocale:`：系统主语言为中文时确保传入中文 ASR locale（简体默认 `zh_CN`，`zh-Hant-HK`/`MO` 优先匹配 `zh_HK`，其余繁中匹配 `zh_TW`；繁中按端侧资产可用性自动回退 `zh_CN`）。

### `LVMASR.dylib` (`avconferenced`)
- `VCAudioCaptions` / `-setLocale:`：仅对 `callscreeningcaptions` 任务兜底修正转写 locale 为中文。
- `VCAudioCaptions` / `-createRecognizer:`：在 `_captionsQueue` 上直接读写 `_locale` ivar（规避 `self.locale` 导致的同队列 `dispatch_sync` 死锁），按 ivar 声明类的 ivar layout 安全管理 MRC/ARC 引用计数，防止识别器初始化时 `_locale == nil` 回退英文。
- `SFSpeechRecognizer` / `-recognitionTaskWithRequest:delegate:`：仅对中文来电筛选识别请求，将私有语音留言 `taskHint (1004)` 映射为 `SFSpeechRecognitionTaskHintDictation (1)`，规避中文端侧模型报 `Failed to find task for recognizer`。

---

## 4. 模块与数据边界

- `src/Common/LVMConstants.h`：集中声明统一日志子系统、系统框架路径、私有 ivar 名与 `taskHint` 常量。
- `src/Common/LVMLog.h`：统一 `os_log_t` 句柄（subsystem `com.starmoor.livevoicemailcn`，category `core`）。
- `src/Common/LVMGateHook.{h,m}`：线程安全的 `TUCallScreeningEnabledForCurrentLocale` 懒加载 Hook（dyld 回调内仅做纯 C 路径过滤与 `getprogname()` 日志，避免 ObjC 锁冲突）。
- `src/Common/LVMLocaleHelper.{h,m}`：读取 `AppleLanguages`（`CFPreferencesCopyValue`，只读）；提供零 XPC 的 `LVMPrimaryAppleLanguage()` 供 `%ctor` 使用，以及按端侧 ASR 资产可用性解析目标中文 `NSLocale` 的 `LVMPreferredChineseASRLocale()`（`YES` 进程级缓存，`NO` 60s TTL 过期重试）。
- `src/Common/LVMASRHelper.{h,m}`：`callscreening` 任务识别、`_locale` ivar 的 MRC/ARC 安全补丁与 `SFSpeechRecognitionRequest` `taskHint` 重映射逻辑。
- `src/Hooks/LVMGate.x` / `LVMCore.x` / `LVMASR.x`：各进程薄胶水 Hook 入口。
- 系统原生数据库与配置目录只读，卸载 `.deb` 后零残留。

---

## 5. 硬红线与暗坑

- **禁止在 `VCAudioCaptions -createRecognizer:` 中调用 `self.locale`**：该方法运行在 `_captionsQueue` 上，而 `self.locale` 内部对同一队列 `dispatch_sync`，会直接死锁。必须经 `LVMPatchVCAudioCaptionsLocaleIvar` 直接操作 `_locale` ivar。
- **MRC ivar 赋值顺序**：`VCAudioCaptions` 为 MRC 类并在 `dealloc` 中释放 `_locale`。修改 `_locale` 时必须**先 `CFRetain` 新值 → 写入 ivar → 再 `CFRelease` 旧值**，且按 ivar 声明类检查 `class_getIvarLayout` 以兼容子类或未来 ARC 化。
- **禁止在 `%ctor` 中触发 `SFSpeechRecognizer` / XPC**：`%ctor` 运行在 dyld 初始化阶段，启动日志只能调用 `LVMPrimaryAppleLanguage()`，不能调用 `LVMPreferredChineseASRLocale()`（繁中路径会 `dlopen(Speech)` 并触发跨进程 XPC）。
- **繁中语言标识匹配顺序**：iOS 港/澳繁中 `AppleLanguages` 为 `zh-Hant-HK` / `zh-Hant-MO`，必须先匹配 `-hk`/`-mo` 再匹配 `hant`/`-tw`。
- **`taskHint = 1004` 不可直通中文端侧模型**：中文端侧 Siri ASR 资产不含私有语音留言任务 `1004`，会触发 `Failed to find task for recognizer`，必须映射为 `Dictation (1)`。
- **`AVCCaptionsConfig` 作用域注意**：`LVMCore.x` 当前未按会话类型过滤 `AVCCaptionsConfig -setLocale:`；若中文系统下同时使用英文 FaceTime 实时字幕，需结合日志中的 `cfg` 描述进一步限定作用域。
- **dyld 回调限制**：`_dyld_register_func_for_add_image` 回调在 dyld 内部锁下执行，禁止在回调内调用 ObjC API（如 `NSProcessInfo`），且需先用 `dladdr` 过滤目标镜像路径。

---

## 6. AI 诊断与观测入口

所有关键状态变更（Hook 安装、进程加载、locale 改写、繁中回退 `zh_CN`、`taskHint` 重映射）均使用默认落盘级别 `os_log`；私有 ivar/符号缺失或框架不可用均使用 `os_log_error`，统一前缀 `[LVM]`，subsystem 为 `com.starmoor.livevoicemailcn`。

```bash
# 事后排查：查看最近 10 分钟所有持久化日志（Hook 是否加载、来电是否触发改写/回退/报错）
log show --last 10m --predicate 'subsystem == "com.starmoor.livevoicemailcn"'

# 实时观测来电测试（含 info 级跳过日志）
log stream --info --predicate 'subsystem == "com.starmoor.livevoicemailcn"'
```

---

## 7. 实施进度

- **Phase 0（已完成）**：真机提取分析 iOS 17.2 门禁、问候语 TTS 与 `VCAudioCaptions` -> `localspeechrecognition` 管线。
- **Phase 1（已完成）**：解锁原生「实时语音留言」开关与来电筛选入口，验证原生中文 Siri 问候语自动合成。
- **Phase 2（已完成）**：定位并修复 `VCAudioCaptions` `_locale` 竞态死锁与 `localspeechrecognition` `taskHint=1004` 模型任务缺失，打通中文端侧实时转写。
- **Phase 3（已完成）**：按进程拆离、移除未限定作用域的 `VCAudioCaptionsCoordinator` Hook、加固线程安全与 ivar 类型校验、清理调试日志，完成 roothide + rootless 双方案构建验证。
- **Phase 4（已完成）**：修复 `zh-Hant-HK`/`MO` 分支顺序与负缓存永久锁死、消除 `%ctor` XPC 与 dyld 回调 ObjC 锁隐患、下沉 `LVMASRHelper` / `LVMConstants` 并升级可观测日志与 `ARCHITECTURE.md`。
