# CT 扫描模拟系统 - 快速参考

## 命令速查

### 启动服务
```bash
# Linux/macOS
./start.sh

# Windows
start.bat

# 手动启动
cd python_algorithms
python algorithm_service.py --port 8000
```

### 运行测试
```bash
# Python 算法测试
cd python_algorithms
python tests/test_algorithms.py

# Godot 场景测试
# 在 Godot 中打开 test_scene.tscn 并运行
```

## API 端点

| 端点 | 方法 | 说明 |
|------|------|------|
| `/api/v1/health` | GET | 健康检查 |
| `/api/v1/reconstruct` | POST | CT 重建 |
| `/api/v1/recognize` | POST | 物体识别 |
| `/api/v1/evaluate` | POST | 算法评估 |
| `/api/v1/sinogram` | POST | 生成正弦图 |

## GDScript API

### 全局状态
```gdscript
# 获取/设置状态
GlobalState.get_design_state("objects")
GlobalState.set_scan_parameter("slice_thickness", 1.0)
GlobalState.get_reconstruction_parameter("algorithm")

# HU 值转换
var gray = GlobalState.hu_to_grayscale(100.0)  # HU → 灰度
var hu = GlobalState.grayscale_to_hu(128)      # 灰度 → HU
```

### 设计模块
```gdscript
# 创建几何体
design_module.add_box(Vector3(10, 10, 10))
design_module.add_sphere(5.0, Vector3.ZERO)
design_module.add_cylinder(5.0, 10.0)

# 材质设置
design_module.set_current_material("bone_dense")
design_module.set_object_hu(obj, 1000.0)

# 布尔运算
design_module.boolean_union(obj_a, obj_b)
design_module.boolean_difference(obj_a, obj_b)
```

### 扫描模块
```gdscript
# 参数设置
scan_module.set_slice_thickness(1.0)
scan_module.set_detector_count(512)
scan_module.set_scan_range(-50.0, 50.0)

# 执行扫描
scan_module.start_scan(volume_data)

# 获取结果
var sinogram = scan_module.get_sinogram()
var slices = scan_module.get_slice_images()
```

### 重建模块
```gdscript
# 算法设置
reconstruction_module.set_algorithm(ReconstructionModule.FBP)
reconstruction_module.set_filter_type(ReconstructionModule.RAM_LAK)
reconstruction_module.set_num_iterations(10)

# 执行重建
reconstruction_module.start_reconstruction(sinogram)

# 获取结果
var slices = reconstruction_module.get_reconstructed_slices()
var volume = reconstruction_module.get_volume_data()
```

### 识别模块
```gdscript
# 模型设置
recognition_module.current_model_type = RecognitionModule.ModelType.THRESHOLD

# 执行识别
recognition_module.run_recognition(image_data)

# 评估
var metrics = recognition_module.evaluate(prediction, ground_truth)
# metrics.dice, metrics.iou, metrics.accuracy
```

## Python API

### 重建算法
```python
from algorithm_service import FBPReconstructor, ARTReconstructor

# FBP
reconstructor = FBPReconstructor(filter_type="ram_lak")
image = reconstructor.reconstruct(sinogram)

# ART
reconstructor = ARTReconstructor(num_iterations=10, relaxation=0.1)
image = reconstructor.reconstruct(sinogram)
```

### 分割算法
```python
from algorithm_service import Segmenter, MetricsCalculator

# 阈值分割
mask = Segmenter.threshold(image, method="otsu")

# 区域生长
mask = Segmenter.region_growing(image, seed=(64, 64), threshold=50)

# 评估指标
dice = MetricsCalculator.dice(prediction, ground_truth)
iou = MetricsCalculator.iou(prediction, ground_truth)
```

## HU 值参考表

| 物质 | HU 值 |
|------|-------|
| 空气 | -1000 |
| 肺组织 | -700 |
| 脂肪 | -100 |
| 水 | 0 |
| 血液 | 40 |
| 肌肉 | 50 |
| 肝脏 | 60 |
| 松质骨 | 300 |
| 密质骨 | 1000 |
| 金属 | 3000 |

## 滤波器特性

| 滤波器 | 特性 | 适用场景 |
|--------|------|----------|
| Ram-Lak | 标准斜坡，高频增强 | 高对比度结构 |
| Shepp-Logan | sinc 加权，抑制噪声 | 一般用途 |
| Cosine | 余弦加权 | 软组织 |
| Hamming | 汉明窗 | 低噪声需求 |
| Hann | 汉宁窗 | 平滑重建 |

## 常见问题解决

### 重建图像有条纹
- 增加投影数量（角度数）
- 使用 Shepp-Logan 或 Hamming 滤波器

### 识别准确率低
- 调整阈值或使用自适应阈值
- 尝试区域生长或深度学习模型

### 服务连接失败
```bash
# 检查服务状态
curl http://localhost:8000/api/v1/health

# 重启服务
pkill -f algorithm_service
python algorithm_service.py
```

## 文件路径

```
ct_simulation/
├── godot/
│   ├── project.godot          # Godot 项目配置
│   ├── scripts/core/          # 核心脚本
│   └── scripts/modules/       # 功能模块
├── python_algorithms/
│   ├── algorithm_service.py   # 主服务
│   ├── requirements.txt       # 依赖
│   └── tests/                 # 测试
└── docs/
    └── README.md              # 完整文档
```
