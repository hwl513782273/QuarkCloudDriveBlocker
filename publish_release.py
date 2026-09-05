#!/usr/bin/env python3
import os, sys, json, urllib.request, urllib.error

TOKEN = os.environ.get("GH_TOKEN")
REPO = "hwl513782273/QuarkCloudDriveBlocker"
API = f"https://api.github.com/repos/{REPO}"
HERE = "/Users/banqiu/WorkBuddy/DMG/QuarkBlocker"
DMG = "12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg"

BODY = """# 夸克网盘屏蔽器 (QuarkCloudDriveBlocker) v1.0-beta

一键阻止夸克网盘自动升级到 4.X 版本。macOS 原生 SwiftUI App，通过锁定更新缓存目录权限实现屏蔽。

## 工作原理
夸克网盘在 `~/Library/Application Support/Caches/quark-cloud-drive-updater/pending/` 目录下写入待更新文件。本工具将该目录权限设为只读（`chmod a-w`），更新器无法写入更新包，检查更新时报「请稍后重试！」即屏蔽成功。

## 功能
- 一键启用 / 禁用屏蔽
- 清理待更新文件（移入废纸篓，可恢复）
- 实时状态卡片
- Finder 打开缓存目录

## 使用
1. 下载 DMG，拖入 `/Applications`
2. 运行 → 点「启用屏蔽」
3. 夸克网盘 → 设置 → 检查更新 → 显示「请稍后重试！」即生效

## 支持版本
macOS 12+ (Universal: Apple Silicon / Intel)

## License
MIT — Copyright © 2026 banqiu
"""

def api(method, url, data=None):
    req = urllib.request.Request(url, method=method)
    req.add_header("Authorization", f"Bearer {TOKEN}")
    req.add_header("Accept", "application/vnd.github+json")
    if data is not None:
        req.add_header("Content-Type", "application/json")
        payload = json.dumps(data).encode("utf-8")
    else:
        payload = None
    with urllib.request.urlopen(req, data=payload, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))

# 1. 创建 release
rel = api("POST", f"{API}/releases", {
    "tag_name": "v1.0-beta",
    "target_commitish": "main",
    "name": "夸克网盘屏蔽器 v1.0-beta",
    "body": BODY,
    "draft": False,
    "prerelease": True,
})
rel_id = rel["id"]
print("release id:", rel_id)
print("html_url:", rel["html_url"])

# 2. 上传 DMG 资产
upload_url = rel["upload_url"].split("{")[0]
dmg_path = os.path.join(HERE, DMG)
with open(dmg_path, "rb") as f:
    asset = f.read()
req = urllib.request.Request(
    f"{upload_url}?name={urllib.parse.quote(DMG)}&label={urllib.parse.quote(DMG)}",
    data=asset,
    method="POST",
)
req.add_header("Authorization", f"Bearer {TOKEN}")
req.add_header("Content-Type", "application/octet-stream")
req.add_header("Accept", "application/vnd.github+json")
with urllib.request.urlopen(req, timeout=120) as r:
    a = json.loads(r.read().decode("utf-8"))
    print("asset uploaded:", a.get("name"), a.get("size"), "bytes")
    print("asset url:", a.get("browser_download_url"))

print("DONE")
