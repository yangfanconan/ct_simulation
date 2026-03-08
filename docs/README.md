# CT 扫描模拟与算法验证系统

## 项目概述

本系统是一套完整的 CT 扫描模拟与算法验证平台，核心功能包括：

- **3D 模拟物设计**：创建和编辑用于 CT 扫描的 3D 模型
- **CT 扫描模拟**：模拟 X 射线扫描过程，生成投影数据（正弦图）
- **CT 重建算法**：实现 FBP、ART、OSEM 等经典重建算法
- **物体识别测试**：集成分割和识别算法，提供评估指标
- **自动化验证**：一键式测试流程和结果对比

## 技术架构

```
┌─────────────────────────────────────────────────────────────┐
│                      Godot 4.x 前端                          │
│  ┌─────────────┬─────────────┬─────────────┬─────────────┐  │
│  │  设计模块   │  扫描模块   │  重建模块   │  识别模块   │  │
│  │  Design     │  Scan       │  Recon      │  Recognize  │  │
│  └─────────────┴─────────────┴─────────────┴─────────────┘  │
│                          ↓ HTTP API                         │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                    Python 算法服务                           │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  FBP / ART / OSEM 重建算法 │ 分割算法 │ 评估指标   │    │
│  └─────────────────────────────────────────────────────┘    │
│                    NumPy / SciPy / scikit-image              │
└─────────────────────────────────────────────────────────────┘
```

## 目录结构

```
ct_simulation/
├── godot/                          # Godot 工程目录
│   ├── project.godot               # 项目配置
│   ├── scenes/                     # 场景文件
│   │   └── main/                   # 主场景
│   ├── scripts/                    # GDScript 脚本
│   │   ├── core/                   # 核心模块
│   │   │   ├── global_state.gd     # 全局状态管理
│   │   │   ├── algorithm_service.gd# 算法服务调用
│   │   │   ├── logger.gd           # 日志记录
│   │   │   └── resource_manager.gd # 资源管理
│   │   └── modules/                # 功能模块
│   │       ├── design/             # 设计模块
│   │       ├── scan/               # 扫描模块
│   │       ├── reconstruction/     # 重建模块
│   │       ├── recognition/        # 识别模块
│   │       └── verification/       # 验证模块
│   └── resources/                  # 资源文件
│
├── python_algorithms/              # Python 算法服务
│   ├── algorithm_service.py        # 主服务程序
│   ├── requirements.txt            # 依赖列表
│   ├── core/                       # 核心算法
│   └── tests/                      # 测试用例
│
└── docs/                           # 文档目录
    └── README.md                   # 本文档
```

## 快速开始

### 1. 环境要求

- **Godot**: 4.2 或更高版本
- **Python**: 3.8 或更高版本
- **操作系统**: Windows 10+ / Linux (Ubuntu 20.04+) / macOS

### 2. 安装步骤

#### 2.1 安装 Python 依赖

```bash
cd python_algorithms
pip install -r requirements.txt
```

最小依赖（仅基础功能）:
```bash
pip install numpy scipy scikit-image
```

完整依赖（包含 API 服务）:
```bash
pip install numpy scipy scikit-image fastapi uvicorn pydantic
```

#### 2.2 导入 Godot 项目

1. 打开 Godot Engine
2. 点击"导入" → 选择 `godot/project.godot`
3. 点击"导入并编辑"

### 3. 运行服务

#### 启动 Python 算法服务

```bash
cd python_algorithms
python algorithm_service.py --host 0.0.0.0 --port 8000
```

#### 运行 Godot 项目

1. 在 Godot 编辑器中按 F5 运行
2. 或导出为独立应用

## 使用指南

### 完整工作流程示例

以下示例演示"设计立方体 + 球体 → 扫描 → FBP 重建 → 识别球体"的完整流程：

#### 步骤 1: 设计 3D 模型

1. 切换到"设计"标签页
2. 选择几何体类型：长方体
3. 设置材质：Water (0 HU)
4. 设置尺寸：40 × 40 × 40
5. 点击"添加几何体"
6. 选择几何体类型：球体
7. 设置材质：Bone (1000 HU)
8. 设置半径：10
9. 调整位置：(15, 0, 0)
10. 点击"添加几何体"

#### 步骤 2: CT 扫描

1. 切换到"扫描"标签页
2. 设置层厚：1.0 mm
3. 设置探测器数量：512
4. 点击"开始扫描"
5. 等待扫描完成，查看生成的正弦图

#### 步骤 3: 图像重建

1. 切换到"重建"标签页
2. 选择算法：FBP (滤波反投影)
3. 选择滤波器：Ram-Lak
4. 点击"开始重建"
5. 查看重建后的切片图像

#### 步骤 4: 物体识别

1. 切换到"识别"标签页
2. 选择模型：阈值分割
3. 点击"开始识别"
4. 查看识别结果和分割掩码

#### 步骤 5: 一键验证

1. 切换到"验证"标签页
2. 勾选"自动保存"、"算法对比"、"生成报告"
3. 点击"一键运行完整流程"
4. 查看生成的评估报告

## API 参考

### 重建算法 API

#### POST /api/v1/reconstruct

执行 CT 重建

**请求体:**
```json
{
    "algorithm": "fbp",
    "projection_data": [[...], [...]],  // 正弦图数据
    "parameters": {
        "filter_type": "ram_lak",
        "iterations": 10
    },
    "request_id": "req_001"
}
```

**响应:**
```json
{
    "request_id": "req_001",
    "success": true,
    "algorithm": "fbp",
    "slices": [[[...]]],
    "duration_ms": 125.5,
    "message": "重建完成，算法：fbp"
}
```

### 识别算法 API

#### POST /api/v1/recognize

执行物体识别

**请求体:**
```json
{
    "model_type": "threshold",
    "image_data": [[...]],
    "request_id": "req_002"
}
```

### 评估指标 API

#### POST /api/v1/evaluate

计算评估指标

**请求体:**
```json
{
    "prediction": [[...]],
    "ground_truth": [[...]],
    "metrics": ["dice", "iou", "accuracy"]
}
```

**响应:**
```json
{
    "request_id": "req_003",
    "success": true,
    "metrics": {
        "dice": 0.8542,
        "iou": 0.7456,
        "accuracy": 0.9823
    },
    "duration_ms": 5.2
}
```

## 算法原理说明

### FBP (滤波反投影)

**数学原理:**

FBP 基于傅里叶切片定理：投影的 1D 傅里叶变换等于原图像 2D 傅里叶变换的一个径向切片。

**公式:**
```
f(x,y) = ∫[0,π] ∫[-∞,∞] P(θ,t) * h(t - x·cosθ - y·sinθ) dt dθ
```

**步骤:**
1. 对每个角度的投影进行 1D FFT
2. 应用斜坡滤波器 |ω|
3. 进行 1D IFFT 得到滤波后的投影
4. 反投影：将滤波后的投影沿原路径累加

### ART (代数重建技术)

**数学原理:**

将重建问题转化为线性方程组 Ax = b，通过迭代方式求解。

**迭代公式:**
```
x^(k+1) = x^(k) + λ * (b_i - a_i·x^(k)) / ||a_i||² * a_i
```

### OSEM (有序子集期望最大化)

**数学原理:**

OSEM 是 MLEM 的加速版本，将投影数据分成多个子集进行更新。

**更新公式:**
```
x_j^(k,m+1) = x_j^(k,m) / Σ_{i∈Sm} a_ij * Σ_{i∈Sm} a_ij * (b_i / Σ_l a_il * x_l^(k,m))
```

## 评估指标

| 指标 | 公式 | 说明 |
|------|------|------|
| Dice 系数 | 2\|A∩B\| / (\|A\|+\|B\|) | 重叠度度量，[0,1] |
| IoU | \|A∩B\| / \|A∪B\| | 交并比，[0,1] |
| 准确率 | (TP+TN) / (TP+TN+FP+FN) | 分类正确率 |
| 精确率 | TP / (TP+FP) | 预测为正的准确性 |
| 召回率 | TP / (TP+FN) | 实际正例的检出率 |

## 扩展开发

### 添加自定义重建算法

1. 在 `python_algorithms/core/reconstruction/` 创建新算法类
2. 实现 `reconstruct(sinogram)` 方法
3. 在 `algorithm_service.py` 中注册新算法

```python
class CustomReconstructor:
    def reconstruct(self, sinogram: np.ndarray) -> np.ndarray:
        # 实现你的算法
        return image
```

### 添加自定义识别模型

1. 支持 ONNX 格式模型
2. 在 `recognize()` 方法中添加模型加载逻辑
3. 实现前向推理

### 添加自定义评估指标

在 `MetricsCalculator` 类中添加新方法：

```python
@staticmethod
def custom_metric(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
    # 实现你的指标
    return score
```

## 常见问题

### Q: 重建图像质量不佳？

A: 尝试以下调整：
- 增加投影数量（角度数）
- 更换滤波器（Shepp-Logan 噪声更少）
- 使用迭代算法（ART/OSEM）

### Q: Python 服务无法连接？

A: 检查：
- 服务是否运行：`python algorithm_service.py`
- 端口是否被占用
- 防火墙设置

### Q: 如何导出重建结果？

A: 在验证模块中勾选"生成报告"，系统会自动导出 HTML/JSON 格式的报告。

## 许可证

本项目采用 MIT 许可证。

## 联系方式

如有问题或建议，请提交 Issue 或 Pull Request。
