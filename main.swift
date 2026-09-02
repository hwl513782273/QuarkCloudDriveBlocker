import SwiftUI
import AppKit
import Foundation

// MARK: - 常量
let kUpdaterBase = NSHomeDirectory() + "/Library/Application Support/Caches/quark-cloud-drive-updater"
let kPendingDir = kUpdaterBase + "/pending"
let kBlockComment = "# === 夸克网盘屏蔽器 ==="

// MARK: - App 入口
@main
struct QuarkBlockerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = QuarkBlockerModel()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .onAppear { model.refreshStatus() }
        }
    }
}

// 锁定窗口：固定尺寸 + 自适应缩放
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let DESIGN_W: CGFloat = 560
    static let DESIGN_H: CGFloat = 520
    static var adaptiveScale: CGFloat {
        guard let screen = NSScreen.main else { return 1 }
        let vf = screen.visibleFrame
        return min(1.0, (vf.height * 0.85) / DESIGN_H, (vf.width * 0.90) / DESIGN_W)
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let win = NSApp.windows.first else { return }
        let s = Self.adaptiveScale
        let w = Self.DESIGN_W * s
        let h = Self.DESIGN_H * s
        win.styleMask.remove(.resizable)
        win.setContentSize(NSSize(width: w, height: h))
        win.contentMinSize = NSSize(width: w, height: h)
        win.contentMaxSize = NSSize(width: w, height: h)
        win.center()
    }
}

// MARK: - 数据模型
final class QuarkBlockerModel: ObservableObject {
    @Published var blocked = false
    @Published var statusText = "检测中…"
    @Published var message = ""
    @Published var busy = false
    @Published var detailInfo = ""
    @Published var pendingFileCount = 0
    @Published var pendingDirExists = false

    private let fm = FileManager.default

    // 刷新当前屏蔽状态（检查 pending/ 目录权限）
    func refreshStatus() {
        ensurePendingDir()
        let mode = shell("/bin/sh", ["-c", "stat -f %Lp '\(kPendingDir)' 2>/dev/null"])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // stat -f %Lp 返回的是八进制权限字符串（如 "555"），必须用 radix:8 解析
        // 若 owner/group/other 的写位全为 0 → 视为已屏蔽
        let modeInt = Int(mode, radix: 8) ?? 0
        blocked = (modeInt & 0o222) == 0  // 所有写位都为 0

        // 检查 pending 目录内容
        pendingDirExists = fm.fileExists(atPath: kPendingDir)
        if pendingDirExists, let items = try? fm.contentsOfDirectory(atPath: kPendingDir) {
            pendingFileCount = items.filter { !$0.hasPrefix(".") }.count
        } else {
            pendingFileCount = 0
        }

        if blocked {
            statusText = "已启用屏蔽 · pending/ 目录不可写 · 夸克网盘更新将被拦截"
        } else {
            statusText = "未启用屏蔽 · 夸克网盘仍可自动下载并安装更新"
        }
    }

    // 启用屏蔽：去掉 pending/ 的写权限
    func enableBlocking() {
        busy = true; defer { busy = false }
        ensurePendingDir()

        // 先保存原始权限（仅首次）
        if UserDefaults.standard.string(forKey: "qbOrigMode") == nil {
            let mode = shell("/bin/sh", ["-c", "stat -f %Lp '\(kPendingDir)' 2>/dev/null"])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !mode.isEmpty { UserDefaults.standard.set(mode, forKey: "qbOrigMode") }
        }

        // 先清理已有的 pending 文件
        let cleaned = trashPendingContents()

        // 去掉所有写权限（owner/group/other 都不可写）
        _ = shell("/bin/chmod", ["a-w", kPendingDir])
        refreshStatus()
        let cleanMsg = cleaned > 0 ? "\n已清理 \(cleaned) 个待更新文件。" : ""
        if blocked {
            message = "✅ 已启用屏蔽：pending/ 目录已设为只读（a-w）。\(cleanMsg)打开夸克网盘 → 设置 → 检查更新，应显示「请稍后重试！」。"
        } else {
            message = "⚠️ 已执行 chmod a-w，但权限读取显示 pending/ 仍可写（可能被其他进程重置，或目录被占用）。请重试；或手动在终端执行：chmod a-w '\(kPendingDir)'"
        }
    }

    // 禁用屏蔽：恢复写权限
    func disableBlocking() {
        busy = true; defer { busy = false }
        let origMode = UserDefaults.standard.string(forKey: "qbOrigMode") ?? "755"
        _ = shell("/bin/chmod", [origMode, kPendingDir])
        refreshStatus()
        message = "已禁用屏蔽：pending/ 目录已恢复写权限（\(origMode)）。夸克网盘将可正常自动更新。"
    }

    // 清理 pending/ 内的所有文件（移入废纸篓，可恢复）
    func cleanPending() {
        busy = true; defer { busy = false }
        // 如果当前是屏蔽状态，先临时解锁
        let wasBlocked = blocked
        if wasBlocked {
            let origMode = UserDefaults.standard.string(forKey: "qbOrigMode") ?? "755"
            _ = shell("/bin/chmod", [origMode, kPendingDir])
        }
        let n = trashPendingContents()
        // 重新加锁
        if wasBlocked {
            _ = shell("/bin/chmod", ["a-w", kPendingDir])
        }
        refreshStatus()
        message = "已清理 pending/ 目录：\(n) 个文件移入废纸篓（可恢复）。\(wasBlocked ? "屏蔽状态已重新生效。" : "")"
    }

    // 在 Finder 中打开 quark-cloud-drive-updater 目录
    func openInFinder() {
        ensurePendingDir()
        _ = shell("/usr/bin/open", [kUpdaterBase])

        // 收集详细信息
        let sizeStr: String = {
            if let attrs = try? fm.attributesOfItem(atPath: kPendingDir),
               let s = attrs[.size] as? UInt64 {
                return ByteCountFormatter.string(fromByteCount: Int64(s), countStyle: .file)
            }
            return "—"
        }()

        let mode = shell("/bin/sh", ["-c", "stat -f '%Sp (%Lp)' '\(kPendingDir)' 2>/dev/null"])
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var fileList: [String] = []
        if let items = try? fm.contentsOfDirectory(atPath: kPendingDir) {
            for item in items where !item.hasPrefix(".") {
                let fullPath = kPendingDir + "/" + item
                let fSize: String = {
                    if let attrs = try? fm.attributesOfItem(atPath: fullPath),
                       let s = attrs[.size] as? UInt64 {
                        return ByteCountFormatter.string(fromByteCount: Int64(s), countStyle: .file)
                    }
                    return "?"
                }()
                fileList.append("  • \(item)  (\(fSize))")
            }
        }

        detailInfo = """
            更新缓存目录：\(kUpdaterBase)

            pending/ 目录：
              - 存在：\(pendingDirExists ? "是" : "否")
              - 权限：\(mode.isEmpty ? "未知" : mode)
              - 大小：\(sizeStr)
              - 文件数：\(pendingFileCount)

            \(fileList.isEmpty ? "  （空 — 屏蔽已生效时不应有新文件）" : "文件列表：\n" + fileList.joined(separator: "\n"))

            屏蔽状态：\(blocked ? "已启用（pending/ 只读）" : "未启用（pending/ 可写）")

            验证方法：打开夸克网盘 → 设置 → 检查更新 → 应显示「请稍后重试！」
            """
        message = "已在 Finder 中打开夸克网盘更新缓存目录。"
    }

    // MARK: - 私有方法

    // 确保 pending 目录存在
    private func ensurePendingDir() {
        if !fm.fileExists(atPath: kPendingDir) {
            try? fm.createDirectory(atPath: kPendingDir, withIntermediateDirectories: true)
        }
    }

    // 将 pending/ 内容移入废纸篓，返回数量
    private func trashPendingContents() -> Int {
        guard fm.fileExists(atPath: kPendingDir) else { return 0 }
        guard let items = try? fm.contentsOfDirectory(atPath: kPendingDir) else { return 0 }
        var n = 0
        for item in items where !item.hasPrefix(".") {
            let p = kPendingDir + "/" + item
            do { try fm.trashItem(at: URL(fileURLWithPath: p), resultingItemURL: nil); n += 1 } catch {}
        }
        return n
    }

    // 执行 shell 命令
    private func shell(_ path: String, _ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return "" }
        p.waitUntilExit()
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }
}

// MARK: - 主界面
struct ContentView: View {
    @EnvironmentObject var model: QuarkBlockerModel
    @State private var showAbout = false
    private let DESIGN_W: CGFloat = AppDelegate.DESIGN_W
    private let DESIGN_H: CGFloat = AppDelegate.DESIGN_H
    private var scale: CGFloat { AppDelegate.adaptiveScale }

    var body: some View {
        VStack(spacing: 16) {
            // 标题栏
            HStack {
                if let img = NSImage(named: "AppIcon") {
                    Image(nsImage: img).resizable().frame(width: 48, height: 48)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("夸克网盘屏蔽器").font(.title2.bold())
                    Text("阻止夸克网盘自动升级到 4.X 版本").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("关于") { showAbout = true }
            }
            Divider()

            // 状态卡片
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(model.blocked ? Color.green : Color.red)
                        .frame(width: 10, height: 10)
                    Text("屏蔽状态：").font(.headline)
                    Text(model.blocked ? "已启用" : "未启用")
                        .font(.headline.bold())
                        .foregroundStyle(model.blocked ? .green : .red)
                }
                Text(model.statusText)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 12) {
                    Label("pending/ 文件：\(model.pendingFileCount)", systemImage: "doc")
                        .font(.caption).foregroundStyle(.secondary)
                    Label("目录存在：\(model.pendingDirExists ? "是" : "否")", systemImage: "folder")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.10)))

            // 原理说明
            VStack(alignment: .leading, spacing: 5) {
                Text("屏蔽原理").font(.subheadline.bold())
                Text("夸克网盘的自动更新器会将更新包写入：\n~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/\n\n去掉该目录的写权限后，更新器无法写入 → 检查更新报「请稍后重试！」→ 更新被拦截。\n旧版 3.2.1 仅占 400M，新版 4.X 占 1.6G。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.blue.opacity(0.06)))

            // 操作按钮区
            HStack(alignment: .top, spacing: 14) {
                // 左列：核心操作
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "shield.fill").font(.title3).foregroundStyle(.blue)
                        Text("屏蔽控制").font(.headline)
                    }
                    Button(action: { model.enableBlocking() }) {
                        Label("启用屏蔽", systemImage: "lock.fill")
                    }
                    .controlSize(.large)
                    .disabled(model.blocked || model.busy)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button(action: { model.disableBlocking() }) {
                        Label("禁用屏蔽", systemImage: "lock.open.fill")
                    }
                    .controlSize(.large)
                    .disabled(!model.blocked || model.busy)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("启用后 pending/ 目录变为只读（a-w），更新器无法写入更新包。")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.08)))

                // 右列：辅助操作
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "wrench.and.screwdriver.fill").font(.title3).foregroundStyle(.orange)
                        Text("工具").font(.headline)
                    }
                    Button(action: { model.cleanPending() }) {
                        Label("清理待更新文件", systemImage: "trash")
                    }
                    .controlSize(.large)
                    .disabled(model.busy)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button(action: { model.openInFinder() }) {
                        Label("打开缓存目录", systemImage: "folder")
                    }
                    .controlSize(.large)
                    .disabled(model.busy)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button(action: { model.refreshStatus() }) {
                        Label("刷新状态", systemImage: "arrow.clockwise")
                    }
                    .controlSize(.large)
                    .disabled(model.busy)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("清理将文件移入废纸篓（可恢复），不影响屏蔽状态。")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.08)))
            }

            // 消息区
            if !model.message.isEmpty {
                Text(model.message)
                    .font(.callout).foregroundStyle(.blue)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                    .lineLimit(4)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.blue.opacity(0.08)))
            }

            // 详情区
            if !model.detailInfo.isEmpty {
                Text(model.detailInfo)
                    .font(.system(.callout, design: .monospaced))
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)
                    .lineLimit(6)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.08)))
                    .textSelection(.enabled)
            }

            Spacer(minLength: 0)

            Text("Copyright © 2026 banqiu. Released under the MIT License.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(22)
        .frame(width: DESIGN_W, height: DESIGN_H)
        .scaleEffect(scale)
        .frame(width: DESIGN_W * scale, height: DESIGN_H * scale)
        .sheet(isPresented: $showAbout) { AboutView() }
    }
}

// MARK: - 关于界面
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 14) {
            if let img = NSImage(named: "AppIcon") {
                Image(nsImage: img).resizable().frame(width: 72, height: 72)
            }
            Text("夸克网盘屏蔽器").font(.title3.bold())
            Text("版本 1.0-beta").font(.caption).foregroundStyle(.secondary)
            Text("通过锁定夸克网盘更新缓存的 pending/ 目录权限，\n阻止自动升级到 4.X 版本。\n不修改夸克网盘应用本体，可随时还原。")
                .font(.callout).multilineTextAlignment(.center).frame(maxWidth: 340)
            Divider()
            Text("屏蔽路径：\n~/Library/Application Support/Caches/\nquark-cloud-drive-updater/pending/")
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Divider()
            Text("Copyright © 2026 banqiu. Released under the MIT License.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction)
        }
        .padding(28)
        .frame(width: 400, height: 380)
    }
}
