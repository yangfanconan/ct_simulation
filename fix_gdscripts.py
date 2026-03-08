#!/usr/bin/env python3
import os
import re

files_to_fix = [
    '/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/design/design_module.gd',
    '/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/scan/scan_module.gd',
    '/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/reconstruction/reconstruction_module.gd',
    '/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/recognition/recognition_module.gd',
    '/Users/yangfan/我为人人/ct_simulation/godot/scripts/modules/verification/verification_module.gd',
]

for filepath in files_to_fix:
    with open(filepath, 'r') as f:
        content = f.read()
    
    # 将 Logger.xxx() 替换为 print() 临时修复
    content = re.sub(r'Logger\.info\(([^)]+)\)', r'print("INFO:", \1)', content)
    content = re.sub(r'Logger\.debug\(([^)]+)\)', r'print("DEBUG:", \1)', content)
    content = re.sub(r'Logger\.warning\(([^)]+)\)', r'print("WARNING:", \1)', content)
    content = re.sub(r'Logger\.error\(([^)]+)\)', r'print("ERROR:", \1)', content)
    content = re.sub(r'Logger\.log_[a-z_]+\([^)]*\)', r'pass  # logged', content)
    
    with open(filepath, 'w') as f:
        f.write(content)
    
    print(f"Fixed: {os.path.basename(filepath)}")

print("All files fixed!")
