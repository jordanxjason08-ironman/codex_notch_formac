# Codex Notch

<p align="center">
  <img src="Resources/AppIcon-Source.png" width="144" alt="Codex Notch icon">
</p>

一个贴合 MacBook 实体刘海的轻量 Codex 任务面板。

[下载最新版 DMG](https://github.com/jordanxjason08-ironman/codex_notch_formac/releases/latest)

## 功能

- 只在点击实体刘海时展开，不使用悬停触发。
- 纯黑面板先横向延展，再向下展开。
- 优先显示等待确认、运行中和最近的 Codex 任务。
- 点击任务后通过 `codex://threads/<id>` 打开 Codex 对应任务。
- 收起态完全透明，保留系统原生刘海与弧线。
- 每两秒只读刷新一次，不修改 Codex 任务数据。

## 系统要求

- macOS 14 或更高版本
- 带实体刘海的 Apple Silicon MacBook
- 已安装并使用过 Codex 桌面版

## 安装

1. 从 [Releases](https://github.com/jordanxjason08-ironman/codex_notch_formac/releases) 下载 DMG。
2. 打开 DMG，把 `Codex Notch.app` 拖进 `Applications`。
3. 在“应用程序”中打开 Codex Notch，然后点击实体刘海。

当前测试版使用 ad-hoc 本地签名，尚未使用 Developer ID 签名和 Apple 公证。首次打开如果被 Gatekeeper 拦截，请先尝试打开一次，然后到“系统设置 → 隐私与安全性”选择“仍要打开”。

## 使用

- 点击刘海：展开或收起。
- 点击任务：在 Codex 中打开对应任务。
- 点击面板外部：收起。
- 右键点击刘海：立即刷新或退出。

## 隐私

应用只读访问本机 `~/.codex/state_5.sqlite` 和对应的 rollout 事件文件，用于获取任务标题、项目目录和运行状态。应用没有网络上传逻辑。

## 本地开发

```bash
./script/build_and_run.sh
swift test
```

生成 Release APP 和 DMG：

```bash
./script/package_release.sh
```

输出目录只保留 `dist/Codex Notch.app` 和当前版本的 DMG。当前版本输出为 `dist/Codex-Notch-0.2.0.dmg`。如果本机有 Developer ID Application 证书，可通过 `CODEX_NOTCH_SIGN_IDENTITY` 指定证书名称后重新打包；正式外部分发还需要 Apple 公证。
