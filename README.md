# 夸克网盘屏蔽器 / Quark Cloud Drive Blocker

> 一款 macOS 原生的夸克网盘更新屏蔽工具，离线可用，一键锁定更新缓存目录，阻止夸克网盘自动升级到 4.X 大版本（4.X 体积约 1.6G，旧版 3.X 仅约 400M）。/ A native macOS tool to block Quark Cloud Drive's auto-update to the 4.X series. Locks the update cache directory so the updater cannot write new packages.

> **作者 Author：banqiu**
> **许可证 License：MIT**（详见 LICENSE）。可自由使用、修改与再分发，须保留版权与许可声明。

<p align="center"><img src="AppIcon_1024.png" width="96" height="96" alt="QuarkCloudDriveBlocker"></p>

[下载最新版 / Download](https://github.com/hwl513782273/QuarkCloudDriveBlocker/releases/latest) · [问题反馈 / Issues](https://github.com/hwl513782273/QuarkCloudDriveBlocker/issues)

---

## 中文

### 背景
夸克网盘的自动更新器会把待安装的新版本写入本地的 `pending/` 缓存目录。新版 4.X 体积庞大（约 1.6G），且强制推送、无法在设置里彻底关闭自动更新。本工具通过**移除该目录的写权限**，让更新器无法写入更新包，从而在「检查更新」时直接报错，达到屏蔽升级的目的——旧版 3.X 可继续正常使用。

### 屏蔽原理
夸克网盘的自动更新缓存路径为：
```
~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/
```
去掉 `pending/` 目录的写权限（`chmod a-w`）后，更新器无法将更新包写入该目录，打开夸克网盘 → 设置 → 检查更新，会显示「请稍后重试！」，即表示更新已被拦截。

### 主要功能
- 一键启用屏蔽：移除 `pending/` 目录写权限（chmod a-w），并清理已下载的待更新文件，从源头阻断升级。
- 一键禁用屏蔽：恢复 `pending/` 目录写权限，夸克网盘恢复正常自动更新。
- 清理待更新文件：将 `pending/` 内已落地的更新包移入废纸篓（可恢复），不影响当前屏蔽状态。
- 实时状态卡片：显示 `pending/` 目录权限（只读 / 可写）、文件数，一眼看清屏蔽是否生效。
- 打开缓存目录：在 Finder 中打开更新缓存目录，并列出其中文件明细。
- 原生 SwiftUI 单文件 App，拖入「应用程序」即用，**无依赖脚本、无后台常驻进程**。

### 快速开始
1. 在 Releases 下载对应系统的 DMG（见下方「macOS 版本选择」）。
2. 打开 DMG，把 `夸克网盘屏蔽器.app` 拖入「应用程序」。
3. 首次打开：右键 → 打开（或终端执行 `xattr -dr com.apple.quarantine /Applications/夸克网盘屏蔽器.app`）。
4. 点击「启用屏蔽」。
5. 打开夸克网盘 → 设置 → 检查更新 → 应显示「请稍后重试！」即为成功。

从源码构建（需 macOS 12+ 与 Swift 工具链）：
```bash
# 双架构 Universal 构建
swiftc -O -parse-as-library \
  -framework SwiftUI -framework AppKit -framework Cocoa -framework Combine \
  main.swift -o 夸克网盘屏蔽器.app/Contents/MacOS/夸克网盘屏蔽器
codesign --force --deep --sign - 夸克网盘屏蔽器.app
```

打包 DMG：
```bash
hdiutil create -volname "夸克网盘屏蔽器" -srcfolder 夸克网盘屏蔽器.app -ov -format UDZO "12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg"
```

### macOS 版本选择
- **Apple Silicon（M1 及更新）— 推荐**：下载 `12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg`（同时包含 arm64 + x86_64，macOS 12.0+ 通用）。
- **Intel Mac**：同样下载上面的 universal 版（含 x86_64，经 Rosetta 2 运行）；如在纯 Intel 上要更小体积可后续提供纯 x86_64 档。

> 当前仅提供 universal 一档 DMG，均为 ad-hoc 签名、**未公证（notarized）**，首次打开请右键「打开」放行 Gatekeeper；在 Apple Silicon 上 Intel 版需通过 Rosetta 2 运行。

> 仓库「发行版 / Releases」的命名格式为：`支持最低版本-QuarkCloudDriveBlocker-版本-架构`（如 `12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg`）。

### 支持的屏蔽项

| 类别 | 项目 | 说明 |
|---|---|---|
| 屏蔽目标 | pending/ 目录权限 | 锁定后更新器无法写入更新包 |
| 状态 | 屏蔽状态 | 实时显示只读 / 可写 |
| 清理 | 待更新文件 | 已落地更新包移入废纸篓（可恢复） |
| 路径 | 缓存目录 | `~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/` |

### 差异化亮点
- 🔒 **单模式精准屏蔽**：只锁一个目录权限，不修改夸克网盘本体、不碰系统 hosts，副作用最小。
- 🧹 **可恢复清理**：待更新文件移入废纸篓，误删可找回；禁用屏蔽后更新照常进行。
- 🔌 **纯本地、零上传**：所有操作在你的 Mac 上完成，不联网、不收集任何数据。
- 📦 **原生单文件 App，零依赖**：拖入「应用程序」即用，没有 install 脚本、没有常驻后台进程、不污染系统。
- 🪟 **状态透明可审计**：每次启停屏蔽都即时反馈目录权限变化，屏蔽是否生效一眼可见。

### 已知限制
- 若夸克网盘后续更新机制变更（例如改用新的缓存目录名或新增别的下载入口），需适配新路径；届时请反馈 Issue。
- 应用未公证（notarized），请仅从你信任的来源获取，并在首次打开时右键放行。

---

## English

### Background
Quark Cloud Drive's auto-updater writes the pending new version into a local `pending/` cache directory. The 4.X series is bulky (~1.6G) and is force-pushed with no way to fully disable auto-update in settings. This tool **removes write permission** from that directory so the updater cannot write the package; "Check for Updates" then fails — the old 3.X build keeps working.

### How it works
The auto-update cache path is:
```
~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/
```
After removing write permission (`chmod a-w`) from `pending/`, the updater cannot write the update package. Open Quark → Settings → Check for Updates → it shows "请稍后重试！" (please try again later), meaning the update is blocked.

### Highlights
- One-click enable: remove write permission from `pending/` (chmod a-w) and clean already-downloaded packages — blocks the upgrade at the source.
- One-click disable: restore write permission; Quark resumes normal auto-update.
- Clean pending files: move landed update packages to Trash (recoverable), without affecting the current block state.
- Live status card: shows `pending/` permission (read-only / writable) and file count at a glance.
- Open cache folder: reveal the update cache directory in Finder with file details.
- Native SwiftUI single-file app — drag into Applications and it just works; **no helper scripts, no background daemons**.

### Quick start
1. Download the DMG for your system from Releases (see "Choose a macOS build" below).
2. Open the DMG and drag `夸克网盘屏蔽器.app` into Applications.
3. First launch: right-click → Open (or run `xattr -dr com.apple.quarantine /Applications/夸克网盘屏蔽器.app` in Terminal).
4. Click "启用屏蔽 / Enable Block".
5. Open Quark → Settings → Check for Updates → "请稍后重试！" means success.

Build from source (requires macOS 12+ and the Swift toolchain):
```bash
swiftc -O -parse-as-library \
  -framework SwiftUI -framework AppKit -framework Cocoa -framework Combine \
  main.swift -o 夸克网盘屏蔽器.app/Contents/MacOS/夸克网盘屏蔽器
codesign --force --deep --sign - 夸克网盘屏蔽器.app
```

Build the DMG:
```bash
hdiutil create -volname "夸克网盘屏蔽器" -srcfolder 夸克网盘屏蔽器.app -ov -format UDZO "12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg"
```

### Choose a macOS build
- **Apple Silicon (M1 or newer) — recommended**: use `12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg` (contains both arm64 + x86_64, universal, macOS 12.0+).
- **Intel Mac**: same universal build above (includes x86_64, runs via Rosetta 2); a pure x86_64 build can be provided on request.

> Currently only the universal DMG is provided. All builds are ad-hoc signed and **not notarized**; right-click "Open" on first launch to bypass Gatekeeper.

> Release asset naming: `min-version-QuarkCloudDriveBlocker-version-arch` (e.g. `12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg`).

### Supported block targets

| Category | Item | Description |
|---|---|---|
| Target | pending/ permission | Locked → updater cannot write packages |
| Status | Block state | Live read-only / writable indicator |
| Cleanup | Pending files | Landed packages moved to Trash (recoverable) |
| Path | Cache dir | `~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/` |

### Why this tool
- 🔒 **Precise single-mode block**: only locks one directory's permission — no app modification, no hosts tampering, minimal side effects.
- 🧹 **Recoverable cleanup**: pending packages go to Trash; disable block and updates resume normally.
- 🔌 **Fully local, zero upload**: everything runs on your Mac, offline, no data collection.
- 📦 **Native single-file app, zero dependencies**: drag into Applications and it just works; no install scripts, no daemons.
- 🪟 **Transparent status**: every enable/disable immediately reflects the directory permission change.

### Known limitations
- If Quark changes its update mechanism (e.g. a new cache dir name), the path needs adapting — please file an Issue.
- The app is not notarized; only obtain it from a trusted source and right-click to open on first launch.

---

## 隐私与安全 / Privacy and security
- 纯本地运行，不上传任何数据；所有屏蔽操作均在你的 Mac 上完成。
- 屏蔽仅修改 `pending/` 目录权限（chmod），不修改夸克网盘应用本体、不写入系统 hosts。
- 应用未公证（notarized），请仅从你信任的来源获取，并在首次打开时右键放行。

---

## 许可证 / License
**MIT License** — 版权归 **banqiu** 所有（2026）。
- 允许个人与商业免费使用、修改、再分发，须保留版权与许可声明。
- 完整条款见 [LICENSE](LICENSE)。

---

## 支持 / Support
夸克网盘屏蔽器是一款免费开源工具，基于 MIT 许可发布。如果你觉得好用，欢迎在 GitHub 上点个 Star，或反馈问题 / 提交 PR —— 纯自愿。 This tool is free and open-source under the MIT License. If it helps you, a GitHub Star or an issue/PR is warmly welcome.
