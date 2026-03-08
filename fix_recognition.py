#!/usr/bin/env python3
# 修复 recognition_module.gd 中的 results 引用
with open('/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/recognition/recognition_module.gd', 'r') as f:
    content = f.read()

# 恢复 results 变量名（去掉下划线前缀）
content = content.replace('var _results = {"detections": [], "masks": []}', 'var results = {"detections": [], "masks": []}')

with open('/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/recognition/recognition_module.gd', 'w') as f:
    f.write(content)
print('修复 recognition_module.gd')
