# Live Voicemail for Chinese

[English](#english)

在中文系统下使用 iOS 17，原生「实时语音留言」不仅在设置中完全隐藏，即便解锁入口，来电转写也会回退为英文或一直卡在等待状态。

**Live Voicemail for Chinese** 让你在不更改系统语言与地区的前提下，直接启用原生实时语音留言，并打通离线中文实时转写与中文问候语。

## 功能特性

- **不改语言与地区，直接解锁原生入口**：解除 iOS 17 仅限美加英语的地区限制，直接在「设置 → 电话 → 实时语音留言」开启开关，来电时可直接点击语音留言代接。
- **离线中文实时转写**：修复中文系统下识别语言回退英文与端侧语音模型无法启动的问题，支持简体中文离线实时流式转写与自动标点；繁体中文环境优先使用对应繁体语音资产，未下载时自动回退简体中文。
- **完整保留原生通话体验**：复用系统自带的中文问候语与 Siri 语音，支持语音留言录制、在电话 App 中查看录音与文字记录，以及查看转写内容时随时点击接听。
- **进程隔离与零残留**：按系统进程拆分为独立组件，不影响 FaceTime 实时字幕，不修改系统数据库，卸载后完全恢复原状。

## 兼容环境

- **系统版本**：iOS 17
- **越狱环境**：roothide / rootless

## 安装与使用

- **Sileo / Zebra 软件源**：添加 `https://repo.rusti.cc/ios/`，按越狱类型安装 `Live Voicemail for Chinese (roothide)` 或 `Live Voicemail for Chinese (rootless)`。
- **GitHub Release**：前往 [Releases](https://github.com/starmoor/LiveVoicemailCN/releases) 下载对应架构的 `.deb` 手动安装。
- 安装后重启设备或重新加载通话与音频服务，前往 **设置 → 电话 → 实时语音留言** 开启开关即可，无需额外配置。
- 需自行编译请参考文末 [构建 / Build](#构建--build)。

---

# English

On iOS 17 with Chinese system settings, native Live Voicemail is hidden from Settings—and even if the toggle is unlocked, live transcription either falls back to English or stays stuck waiting indefinitely.

**Live Voicemail for Chinese** enables native Live Voicemail without changing your system language or region, bringing working on-device Chinese real-time transcription and native Chinese greeting playback.

## Features

- **Native Toggle Without Changing Language or Region**: Lifts the iOS 17 US/Canada English locale restriction so the native toggle appears in **Settings → Phone → Live Voicemail** and works directly from the incoming call screen.
- **On-Device Chinese Live Transcription**: Fixes locale fallback and on-device speech model task errors under Chinese locales, enabling offline streaming Chinese transcription with punctuation. Traditional Chinese setups use matching on-device assets when available and fall back to Simplified Chinese otherwise.
- **Seamless Native Experience**: Uses the built-in Chinese greeting and Siri voice, preserves voicemail audio and transcripts in the Phone app, and lets you pick up the call mid-message at any time.
- **Isolated & Clean Uninstall**: Split into dedicated per-process components that leave FaceTime Live Captions untouched and keep system databases read-only, leaving zero residue after removal.

## Compatibility

- **iOS**: iOS 17
- **Jailbreak**: roothide / rootless

## Installation & Usage

- **Sileo / Zebra Repo**: Add `https://repo.rusti.cc/ios/` and install `Live Voicemail for Chinese (roothide)` or `Live Voicemail for Chinese (rootless)`.
- **GitHub Release**: Download the matching `.deb` package from [Releases](https://github.com/starmoor/LiveVoicemailCN/releases) and install manually.
- After installation, reboot or restart the telephony and audio daemons, then enable **Settings → Phone → Live Voicemail**. No extra configuration is required.
- To compile from source, see [构建 / Build](#构建--build).

---

## 构建 / Build

Switch between `roothide` and `rootless` with `make clean` before rebuilding.

```bash
# roothide (arm64e)
make clean
THEOS=~/theos-roothide make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide

# rootless (arm64 / arm64e)
make clean
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

Architecture & hook inventory: [ARCHITECTURE.md](ARCHITECTURE.md)
