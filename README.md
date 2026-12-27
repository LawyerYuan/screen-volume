# 外屏音量 · Screen Volume

用 Mac 键盘调节外接显示器的音量。适合音响插在显示器耳机孔、声音能播放但 Mac 音量键失效的情况。不用改接线，不依赖显示器的 DDC 音量指令，也不用安装音频驱动。

[下载 macOS 应用](https://github.com/LawyerYuan/screen-volume/releases/download/v1.1.0/ScreenVolume-1.1.0-macOS-universal.zip) · [版本说明及校验文件](https://github.com/LawyerYuan/screen-volume/releases/latest) · [从源码构建](#从源码构建) · [English](#english)

## 快速开始

1. 使用 macOS 14.2 或更新版本。下载上面的 ZIP，解压后将「外屏音量.app」拖到应用程序目录，打开应用。应用同时包含 Apple 芯片和 Intel 版本，仅做本地临时签名，未经 Apple 公证。若系统阻止打开，可选择[从源码构建](#从源码构建)。
2. 在控制中心的声音输出中选中外接显示器。程序会自动跟随当前输出，不会替你切换设备。有多台显示器时，只调节被选作音频输出的那一台。
3. 按提示允许系统音频访问。点击菜单栏里带百分比的扬声器，可以看到输出设备名称、连接状态、音量滑块和静音按钮。菜单栏图标被遮挡时，再次打开应用即可调出面板。
4. 如需使用键盘顶排音量键，点击「启用键盘音量键」，由你决定是否授予辅助功能权限。macOS 27 中对应「隐私与安全」下的「设备控制和数据访问」。不授予这项权限也可以用下面的组合键。

| 操作 | 顶排音量键 | 备用全局快捷键 |
|---|---|---|
| 减小音量 | 🔉 | ⌃ Control + ⌥ Option + ⌘ Command + ↓ |
| 增大音量 | 🔊 | ⌃ Control + ⌥ Option + ⌘ Command + ↑ |
| 静音或恢复 | 🔇 | ⌃ Control + ⌥ Option + ⌘ Command + M |

每次调节 5 个百分点。使用标准功能键的键盘可能还要按住 Fn。若另一款工具也会接管音量键，请先关闭该工具的音量键功能。系统音量滑块可能仍然不可用，请看本应用的百分比。

**退出前请先暂停播放或调低音响旋钮。** 软件只会减小信号，100% 对应未经衰减的原始声音。应用退出、重连或系统音频服务重启时，原始音量可能立即恢复，包括原本用本工具静音的声音。

## 识别范围

| macOS 报告的音频输出 | 应用行为 |
|---|---|
| DisplayPort、HDMI | 自动识别，不限品牌和型号。USB-C、雷雳或扩展坞转接后，按系统实际报告的音频类型判断。 |
| 单独列为 USB 或 Thunderbolt 的音频 | 仅在名称能唯一匹配一块外接屏时启用。忽略大小写和分隔符，允许 Audio 或 USB Audio 后缀。名称过短、重名或无法匹配时保持待机。 |
| 内置扬声器、耳机、蓝牙、AirPlay、虚拟或聚合设备 | 非显示器输出保持待机，释放快捷键。 |
| macOS 已提供可写音量控制的设备 | 沿用系统音量键。 |

仅处理没有输入流、单个输出流的双声道 PCM 设备。多声道、编码直通、带输入流的同一音频设备不接管。无法靠接口区分的 HDMI 电视或功放也可能被识别为显示输出。独占输出及受保护的媒体可能不经过软件调节。面板会显示待机原因。切换输出或唤醒后若未恢复，可在面板点「重连」。

应用按 Core Audio 设备 UID 分别记住音量和静音状态。同名设备只要 UID 不同就各自保存。更换接口或扩展坞可能改变 UID。新设备默认 60%。从 1.0 升级后，第一台成功连接的兼容设备沿用旧版音量和静音设置。

已用 Apple 芯片 Mac、macOS 27、DisplayPort 48 kHz 双声道外屏检查识别。不同接口、同名显示器和设备切换另有模拟测试，未在所有硬件上实测。

## 权限和隐私

应用使用 Core Audio 专用音频 Tap，在本机对目标设备的播放信号调节增益，再送回同一设备。它排除自身进程，使用私有聚合设备，不改变系统默认输出。增益采用平方曲线，音量在一个缓冲区内平滑过渡。

- 系统音频权限用于实时处理播放声音。若曾拒绝，可在「隐私与安全」中检查系统音频录制授权，再点重连。无需麦克风权限。
- 辅助功能权限仅用于接管顶排音量键。事件回调只订阅系统定义事件，筛选音量和静音按键，不记录文本输入。
- 应用不联网，不保存或发送音频。设备标识、音量、静音和首次显示状态保存在本机偏好设置。诊断日志只包含运行状态和错误信息。
- 删除时，退出应用并将它移到废纸篓。可在系统设置中关闭此前授予的权限。

## 从源码构建

需要包含 Core Audio Taps 的 Xcode 命令行工具。若未安装，先运行 `xcode-select --install` 并等待安装完成。

```sh
git clone https://github.com/LawyerYuan/screen-volume.git
cd screen-volume
./build.sh --install
open "$HOME/Applications/外屏音量.app"
```

也可[下载源码 ZIP](https://github.com/LawyerYuan/screen-volume/archive/refs/heads/main.zip)，解压后在终端进入工程目录，执行最后两行。更新前先暂停播放、退出旧版。若已克隆，在项目目录执行 `git pull --ff-only` 后重新构建。临时签名发生变化时可能需要重新授权。

| 命令 | 用途 |
|---|---|
| `./build.sh` | 运行三组测试，构建本机架构的应用，不安装。 |
| `_build/InspectOutput` | 只读检查当前输出，显示连接类型、采样率或待机原因，不播放声音。 |
| `python3 Tests/probe.py` | 可选。确认应用正在运行且当前输出兼容后，播放约 0.39 秒、峰值约 -50 dBFS 的轻声测试音。临时 WAV 自动清理。 |
| `./build.sh --package` | 需要 Python 3 和可构建两种架构的 SDK。生成通用版 ZIP 与 SHA-256 校验文件。 |

## English

Screen Volume is a macOS menu bar utility for external displays without native volume control. It follows the selected stereo HDMI or DisplayPort audio output, including USB-C connections reported as DisplayPort. Separate USB or Thunderbolt audio endpoints need a unique external display name match. It does not change your default device.

[Download for Apple silicon and Intel](https://github.com/LawyerYuan/screen-volume/releases/download/v1.1.0/ScreenVolume-1.1.0-macOS-universal.zip) · macOS 14.2 or later. The app is ad-hoc signed and not notarized. You can also build from source with the commands above.

Select the display in Sound settings and allow system audio access. Use Control + Option + Command with ↑, ↓ or M, or grant Accessibility access for the top-row volume keys. No microphone, audio recording files, network access or extra drivers are required. Pause playback before quitting or reconnecting because the original volume may return immediately.
