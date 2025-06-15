# Live Voicemail for Chinese — Architecture & Kickoff Spec

## 1. 项目信息

- **展示名**：Live Voicemail for Chinese
- **包标识**：`com.starmoor.livevoicemailcn`
- **代码前缀**：`LVM`
- **目标环境**：iPhone 15 Pro / iOS 17.2 / roothide Dopamine 3（源码按 `roothide-dev` 规范保持 rootless 兼容）
- **V1 范围**：零配置无感启用——不改系统语言与地区，直接解锁原生「实时语音留言」开关、打通中文端侧实时转写与可用中文问候语、保证录音留存与中途接听。

---

## 2. 进程与产物边界

遵循「不同进程拆独立 dylib + 精准 Filter」原则，将 UI 进程门禁放行与后台通话守护进程逻辑隔离：

| Dylib | Filter 目标 | 职责 |
| --- | --- | --- |
| `LVMGate.dylib` | `Bundles`: `com.apple.Preferences`、`com.apple.InCallService`、`com.apple.mobilephone` | 懒加载 Hook `TelephonyUtilities` 语言/地区门禁，露出设置开关、来电实时转写卡片与电话 App 留言入口 |
| `LVMCore.dylib` | `Executables`: `callservicesd` | 放行 `callservicesd` 门禁，驱动原生 `SiriTTSService` 合成中文问候语与 `AVCCaptionsConfig` 端侧中文转写，并记录观测日志 |

---

## 3. Hook 清单

> 每次增删改 Hook 时必须同步更新本节。

### `LVMGate.dylib` (`com.apple.Preferences`, `com.apple.InCallService`, `com.apple.mobilephone`)
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，通过 `_dyld_register_func_for_add_image` 懒加载 `MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。

### `LVMCore.dylib` (`callservicesd`)
- `TelephonyUtilities.framework` / `TUCallScreeningEnabledForCurrentLocale`（C 函数，`MSHookFunction`）：放行当前语言/地区检查，返回 `YES`。
- `AVCCaptionsConfig` / `-setLocale:`：观测日志（Phase 1/2 调试用）。
- `AVCAnsweringMachineConfiguration` / `-setAnnouncementAsset:`：观测日志（Phase 1/2 调试用）。

---

## 4. 实施里程碑

- **Phase 0：真机逆向与可行性实证**
  - 通过 `../../tools/phone-ssh.py` 连接 iPhone 15 Pro（若走 USB 需先拉起 `iproxy 2222 22 --udid 00008130-001934D80C38001C`）。
  - 提取并分析 iOS 17.2 的 `TelephonyUtilities`、`callservicesd`、`PhoneSettings`、`InCallService`、`MobilePhone` 与语音识别管线相关符号。
  - 实测确认三件事：
    1. 开关与功能门禁的全部检查点。
    2. iOS 17.2 端侧中文语音识别模型资产是否已就绪，以及 Live Voicemail ASR locale 注入点。
    3. 默认问候语音频/TTS 的加载路径与中文 fallback 方案。
- **Phase 1：最小 PoC**
  - 中文 + 中国大陆地区下露出「设置 -> 电话 -> 实时语音留言」开关，实测来电触发本地代接与屏幕实时转写卡片。
- **Phase 2：中文转写与问候语闭环**
  - 打通中文实时转写、录音落盘、历史查看与中途接听；解决默认英文或资源缺失导致的播报失败。
- **Phase 3：工程化收尾**
  - 进程隔离拆分、清理日志、补齐本文件 Hook 清单、多语言与真机回归测试。
