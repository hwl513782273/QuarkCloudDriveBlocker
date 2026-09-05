#!/usr/bin/env python3
import os, json, urllib.request, urllib.parse

TOKEN = os.environ.get("GH_TOKEN")
REPO = "hwl513782273/QuarkCloudDriveBlocker"
HERE = "/Users/banqiu/WorkBuddy/DMG/QuarkBlocker"
DMG = "12-QuarkCloudDriveBlocker-1.0-beta-universal.dmg"
REL_ID = 381219796

dmg_path = os.path.join(HERE, DMG)
with open(dmg_path, "rb") as f:
    data = f.read()

url = f"https://uploads.github.com/repos/{REPO}/releases/{REL_ID}/assets?name={urllib.parse.quote(DMG)}"
req = urllib.request.Request(url, data=data, method="POST")
req.add_header("Authorization", f"Bearer {TOKEN}")
req.add_header("Content-Type", "application/octet-stream")
req.add_header("Accept", "application/vnd.github+json")
with urllib.request.urlopen(req, timeout=120) as r:
    a = json.loads(r.read().decode("utf-8"))
    print("asset uploaded:", a.get("name"), a.get("size"), "bytes")
    print("download_url:", a.get("browser_download_url"))
print("DONE")
