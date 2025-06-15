# Live Voicemail for Chinese — Architecture & Kickoff Spec

## 1. 项目信息

- **展示名**：Live Voicemail for Chinese
- **包标识**：`com.starmoor.livevoicemailcn`
- **代码前缀**：`LVM`
- **目标环境**：iPhone 15 Pro / iOS 17.2 / roothide Dopamine 3（源码按 `roothide-dev` 规范保持 rootless 兼容）
- **V1 范围**：零配置无感启用——不改系统语言与地区，直接解锁原生「实时语音留言」开关、打通中文端侧实时转写与可用中文问候语、保证录音留存与中途接听。

---

## 2. 进程与产物边界

> 待 Phase 0 真机逆向后确定精确的 dylib 拆分与 Filter 目标，遵循「不同进程拆独立 dylib + 精准 Filter」原则。

| Dylib | Filter 目标 | 职责 |
| --- | --- | --- |
| 待定 | 待定（预计涉及 `callservicesd` / `Preferences` / `MobilePhone` / `InCallService`） | 待 Phase 0 实证后落盘 |

---

## 3. Hook 清单

> 每次增删改 Hook 时必须同步更新本节。

（Phase 0 尚未开始，暂无 Hook）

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
