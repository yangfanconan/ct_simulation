#!/usr/bin/env python3
"""测试 UI 添加几何体功能"""

import subprocess
import time

# 运行 Godot 场景并捕获日志
result = subprocess.run([
    'godot',
    '--path', '/Users/yangfan/我为人人/ct_simulation/godot',
    '--scene', 'res://scenes/main/test_ui.tscn',
    '--headless',
    '--quit'
], capture_output=True, text=True, timeout=30)

print("=== Godot 输出 ===")
print(result.stdout)

if result.stderr:
    print("=== 错误日志 ===")
    print(result.stderr)

# 检查是否有预期的日志输出
if "[LOG] 切换到 设计 模式" in result.stdout:
    print("\n✅ UI 场景启动正常")
else:
    print("\n❌ UI 场景启动失败")

if "ERROR" in result.stderr:
    print("⚠️ 发现错误")
else:
    print("✅ 无错误")
