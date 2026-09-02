#!/usr/bin/env python3
"""生成夸克网盘屏蔽器图标 — 夸克品牌蓝/青色调 + 盾牌屏蔽元素"""
from PIL import Image, ImageDraw, ImageFont
import os, subprocess, shutil

OUT_DIR = "/Users/banqiu/WorkBuddy/DMG/QuarkBlocker"
S = 1024  # 基准尺寸

# ====== 1. 绘制底图 ======
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

# 夸克网盘品牌渐变背景（深蓝 → 青色）
for y in range(S):
    ratio = y / S
    r = int(20 + ratio * 10)       # 20→30
    g = int(80 + ratio * 120)      # 80→200
    b = int(180 + ratio * 55)      # 180→235
    draw.line([(0, y), (S, y)], fill=(r, g, b, 255))

# 圆角矩形背景卡片（微妙的内缩圆角矩形，模拟 App 图标风格）
margin = 60
inner_size = S - 2 * margin
radius = int(inner_size * 0.22)

# 绘制圆角矩形背景（半透明白色叠加）
overlay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ov_draw = ImageDraw.Draw(overlay)
ov_draw.rounded_rectangle(
    [margin, margin, S - margin - 1, S - margin - 1],
    radius=radius,
    fill=(255, 255, 255, 30),
    outline=(255, 255, 255, 80), width=3
)
img = Image.alpha_composite(img, overlay)

# ====== 2. 绘制盾牌（屏蔽核心符号） ======
draw = ImageDraw.Draw(img)
cx, cy = S // 2, S // 2 - 30
shield_size = 280

# 盾牌形状（用多边形近似）
shield_points = [
    (cx, cy - shield_size),                    # 顶点
    (cx + shield_size * 0.85, cy - shield_size * 0.5),   # 右上
    (cx + shield_size * 0.75, cy + shield_size * 0.5),    # 右下
    (cx, cy + shield_size * 1.0),              # 底尖
    (cx - shield_size * 0.75, cy + shield_size * 0.5),    # 左下
    (cx - shield_size * 0.85, cy - shield_size * 0.5),    # 左上
]
draw.polygon(shield_points, fill=(255, 255, 255, 220), outline=(255, 255, 255, 255), width=4)

# 盾牌内部：锁的符号（表示"锁定/屏蔽"）
lock_w, lock_h = 200, 160
lx = cx - lock_w // 2
ly = cy - lock_h // 2 + 20

# 锁身（圆角矩形）
lock_body_r = 24
draw.rounded_rectangle(
    [lx, ly + 50, lx + lock_w, ly + lock_h],
    radius=lock_body_r,
    fill=(30, 100, 200, 255),
    outline=(20, 80, 180, 255), width=3
)

# 锁环（半圆弧）
lock_arc_bbox = [lx + 25, ly - 20, lx + lock_w - 25, ly + 70]
draw.arc(lock_arc_bbox, start=0, end=180, fill=(30, 100, 200, 255), width=16)

# 锁中心 keyhole
kh_cx = cx
kh_cy = ly + 105
draw.ellipse([kh_cx - 18, kh_cy - 22, kh_cx + 18, kh_cy + 22], fill=(255, 255, 255, 255))
draw.rounded_rectangle(
    [kh_cx - 8, kh_cy + 14, kh_cx + 8, kh_cy + 40],
    radius=4,
    fill=(255, 255, 255, 255)
)

# ====== 3. 底部文字标签 "Q" ======
try:
    # 尝试使用系统字体
    font_large = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 140)
    font_small = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 48)
except:
    font_large = ImageFont.load_default()
    font_small = ImageFont.load_default()

# 绘制 "Q" 字母代表 Quark
q_text = "Q"
q_bbox = draw.textbbox((0, 0), q_text, font=font_large)
q_w = q_bbox[2] - q_bbox[0]
q_h = q_bbox[3] - q_bbox[1]
q_x = cx - q_w // 2
q_y = S - 140 - q_h // 2
draw.text((q_x, q_y), q_text, fill=(255, 255, 255, 230), font=font_large)

# ====== 4. 圆角蒙版（macOS squircle 风格） ======
mask = Image.new("L", (S, S), 0)
mask_draw = ImageDraw.Draw(mask)
# 圆角矩形蒙版：中心不透明(255)，四角透明(0)
mask_draw.rounded_rectangle(
    [0, 0, S - 1, S - 1],
    radius=int(S * 0.225),
    fill=255
)
img.putalpha(mask)

# ====== 5. 保存 PNG（预览用） ======
png_path = os.path.join(OUT_DIR, "AppIcon.png")
img.save(png_path, "PNG")
print(f"PNG saved: {png_path} ({os.path.getsize(png_path)} bytes)")

# ====== 6. 生成 iconset 并转 icns ======
iconset_path = os.path.join(OUT_DIR, "AppIcon.iconset")
if os.path.exists(iconset_path):
    shutil.rmtree(iconset_path)
os.makedirs(iconset_path)

sizes = {
    "icon_16x16.png": 16,
    "icon_16x16@2x.png": 32,
    "icon_32x32.png": 32,
    "icon_32x32@2x.png": 64,
    "icon_128x128.png": 128,
    "icon_128x128@2x.png": 256,
    "icon_256x256.png": 256,
    "icon_256x256@2x.png": 512,
    "icon_512x512.png": 512,
    "icon_512x512@2x.png": 1024,
}

for name, size in sizes.items():
    resized = img.resize((size, size), Image.LANCZOS)
    resized.save(os.path.join(iconset_path, name), "PNG")

icns_path = os.path.join(OUT_DIR, "AppIcon.icns")
if os.path.exists(icns_path):
    os.remove(icns_path)
result = subprocess.run(
    ["iconutil", "-c", "icns", iconset_path, "-o", icns_path],
    capture_output=True, text=True
)
if result.returncode == 0:
    print(f"ICNS saved: {icns_path} ({os.path.getsize(icns_path)} bytes)")
else:
    print(f"iconutil error: {result.stderr}")

print("Done!")
