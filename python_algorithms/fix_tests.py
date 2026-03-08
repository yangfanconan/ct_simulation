#!/usr/bin/env python3
import re

with open('/Users/yangfan/我为人人/ct_simulation/python_algorithms/tests/test_algorithms.py', 'r') as f:
    content = f.read()

# 修复语法错误
content = content.replace('**(y - 64)2', '(y - 64)**2')
content = content.replace('**(i-64)2', '(i-64)**2')
content = content.replace('**(j-64)2', '(j-64)**2')
content = content.replace('**(i-60)2', '(i-60)**2')
content = content.replace('**(j-60)2', '(j-60)**2')

with open('/Users/yangfan/我为人人/ct_simulation/python_algorithms/tests/test_algorithms.py', 'w') as f:
    f.write(content)

print("修复完成")
