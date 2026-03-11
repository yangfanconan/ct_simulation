# CT Scanning Simulation & Algorithm Verification System

<div align="center">

[![Platform](https://img.shields.io/badge/platform-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)
[![License](https://img.shields.io/badge/license-MIT-yellow)](LICENSE)
[![Branch](https://img.shields.io/badge/branch-research-orange)](https://github.com/yangfanconan/ct_simulation/tree/research)

**A Comprehensive Platform for CT Scanning Simulation and Algorithm Verification**

[📄 中文说明](#中文说明) | [🔬 Research Edition](#research-edition)

</div>

---

## 🎯 Overview

This project provides a complete workflow for CT (Computed Tomography) scanning simulation and algorithm verification, including:

- **3D Phantom Design**: Create geometric phantoms with customizable HU values
- **CT Scan Simulation**: Generate sinograms with realistic ray-tracing
- **Reconstruction Algorithms**: FBP, ART, OSEM implementation
- **Object Recognition**: Threshold segmentation and evaluation metrics
- **Visualization**: Interactive Godot 4.x interface

---

## 🌿 Branches

| Branch | Description | Status |
|--------|-------------|--------|
| **main** | Base Edition - Basic CT simulation and visualization | ✅ Stable |
| **research** | Research Edition - DICOM/NIfTI, ASTRA, MONAI integration | 🚀 Active |

### Quick Navigation

- **👉 [Main Branch](https://github.com/yangfanconan/ct_simulation/tree/main)**: Basic version for learning and demonstration
- **👉 [Research Branch](https://github.com/yangfanconan/ct_simulation/tree/research)**: Research-grade version with advanced features

---

## 🚀 Quick Start (Main Branch)

### Prerequisites

- **Godot Engine**: 4.2 or later
- **Python**: 3.8+ (optional, for algorithm service)

### Installation

```bash
# 1. Clone repository
git clone https://github.com/yangfanconan/ct_simulation.git
cd ct_simulation

# 2. Open in Godot
# Launch Godot Engine 4.x → Import → Select godot/project.godot
```

### Usage

1. **Design Mode**: Add geometric shapes (box, sphere, cylinder)
2. **Scan Mode**: Configure scan parameters and start scanning
3. **Reconstruction Mode**: Select algorithm (FBP/ART) and reconstruct
4. **Recognition Mode**: Run segmentation and view metrics

---

## 🔬 Research Edition

The **research** branch includes advanced features for scientific research:

### Features

| Module | Research Features |
|--------|------------------|
| **📐 Design** | STL/PLY import, Physical properties, HU gradient mapping |
| **📷 Scan** | DICOM RT/NIfTI I/O, Noise/artifact simulation, Scanner templates |
| **🔄 Reconstruction** | FBP/ART/OSEM/SIRT, ASTRA GPU acceleration, Quantitative metrics |
| **🎯 Recognition** | MONAI/PyTorch, Multi-metric evaluation, ONNX export |
| **📊 Experiments** | Unique ID, Batch experiments, JSON/CSV export |

### Installation (Research)

```bash
# 1. Checkout research branch
git clone -b research https://github.com/yangfanconan/ct_simulation.git
cd ct_simulation

# 2. Install Python dependencies
cd python_research
pip install -r requirements.txt

# 3. Install ASTRA (GPU acceleration, optional)
conda install -c astra-toolbox astra-toolbox
```

### Documentation (Research)

- [Research Manual](docs/manual/科研使用手册.md) - Full usage guide
- [API Reference](docs/API.md) - GDScript/Python API

---

## 📊 Metrics

### Image Quality Metrics

| Metric | Formula | Range |
|--------|---------|-------|
| **MSE** | (1/n) Σ(orig-recon)² | [0, ∞) ↓ |
| **PSNR** | 10·log₁₀(MAX²/MSE) | [0, ∞) ↑ |
| **SSIM** | (2μₓμᵧ+C₁)(2σₓᵧ+C₂) / ... | [0, 1] ↑ |

### Recognition Metrics

| Metric | Formula | Range |
|--------|---------|-------|
| **Dice** | 2|A∩B| / (|A|+|B|) | [0, 1] ↑ |
| **IoU** | |A∩B| / |A∪B| | [0, 1] ↑ |

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Godot 4.x Frontend                        │
│  ┌─────────┬─────────┬─────────┬─────────┬─────────────┐   │
│  │ Design  │  Scan   │ Reconst │ Recognize│ Experiments │   │
│  └─────────┴─────────┴─────────┴─────────┴─────────────┘   │
│                          ↓ HTTP/RPC                         │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│              Python Research Service                         │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ DICOM │ NIfTI │ ASTRA │ MONAI │ MLflow │ Metrics   │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Project Structure

```
ct_simulation/
├── godot/                          # Godot project (Main branch)
│   ├── project.godot
│   ├── scenes/
│   ├── scripts/
│   │   ├── core/
│   │   ├── modules/
│   │   └── ui/
│   └── resources/
│
├── python_algorithms/              # Python service (Main branch)
│   ├── algorithm_service.py
│   └── requirements.txt
│
├── godot/                          # Godot project (Research branch)
│   ├── project.godot
│   └── scripts/core/
│       ├── experiment_manager.gd
│       ├── dicom_service.gd
│       ├── nifti_service.gd
│       └── metrics_calculator.gd
│
├── python_research/                # Python research service (Research branch)
│   ├── ct_research_service.py
│   └── requirements.txt
│
└── docs/
    └── manual/
        └── 科研使用手册.md
```

---

## 🤝 Contributing

We welcome contributions! Please see our guidelines:

### How to Contribute

1. **Fork** the repository
2. **Create a branch** from `main` or `research`
3. **Make your changes**
4. **Test** thoroughly
5. **Submit a Pull Request**

### Areas for Contribution

- [ ] New reconstruction algorithms
- [ ] Noise/artifact models
- [ ] Deep learning models (MONAI)
- [ ] DICOM/NIfTI compatibility improvements
- [ ] Documentation and examples

---

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

### Main Branch

- [Godot Engine](https://godotengine.org/) - Game engine and visualization
- [NumPy](https://numpy.org/) - Numerical computing
- [SciPy](https://scipy.org/) - Scientific computing

### Research Branch

- [ASTRA Toolbox](https://www.astra-toolbox.com/) - GPU-accelerated CT reconstruction
- [MONAI](https://monai.io/) - Medical image deep learning
- [pydicom](https://pydicom.github.io/) - DICOM file handling
- [NiBabel](https://nipy.org/nibabel/) - NIfTI file handling
- [MLflow](https://mlflow.org/) - Experiment tracking

---

## 📬 Contact

- **Issues**: [GitHub Issues](https://github.com/yangfanconan/ct_simulation/issues)
- **Email**: your.email@example.com
- **Discussions**: [GitHub Discussions](https://github.com/yangfanconan/ct_simulation/discussions)

---

## 🔗 Related Projects

- [ASTRA Toolbox](https://github.com/astra-toolbox/astra-toolbox)
- [MONAI](https://github.com/Project-MONAI/MONAI)
- [3D Slicer](https://github.com/Slicer/Slicer)
- [pydicom](https://github.com/pydicom/pydicom)

---

---

# 中文说明

<div align="center">

**CT 扫描模拟与算法验证系统**

[![平台](https://img.shields.io/badge/平台-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)

</div>

## 🎯 项目简介

本系统提供完整的 CT 扫描模拟和算法验证工作流程，包括：

- **3D 模拟物设计**：创建几何体模，自定义 HU 值
- **CT 扫描模拟**：真实射线追踪生成正弦图
- **重建算法**：FBP、ART、OSEM 实现
- **物体识别**：阈值分割和评估指标
- **可视化**：Godot 4.x 交互式界面

## 🌿 分支说明

| 分支 | 说明 | 状态 |
|------|------|------|
| **main** | 基础版 - 基础 CT 模拟和可视化 | ✅ 稳定 |
| **research** | 科研版 - DICOM/NIfTI、ASTRA、MONAI 集成 | 🚀 开发中 |

### 快速导航

- **👉 [Main 分支](https://github.com/yangfanconan/ct_simulation/tree/main)**: 学习和演示用基础版本
- **👉 [Research 分支](https://github.com/yangfanconan/ct_simulation/tree/research)**: 科研级高级功能版本

## 🚀 快速开始（基础版）

```bash
# 1. 克隆仓库
git clone https://github.com/yangfanconan/ct_simulation.git
cd ct_simulation

# 2. 在 Godot 中打开
# 启动 Godot Engine 4.x → 导入 → 选择 godot/project.godot
```

## 🔬 科研版

**research** 分支包含面向科研的高级功能：

### 核心功能

| 模块 | 科研特性 |
|------|---------|
| 📐 设计 | STL/PLY 导入、物理属性、HU 梯度 |
| 📷 扫描 | DICOM/NIfTI、噪声伪影、设备模板 |
| 🔄 重建 | FBP/ART/OSEM、ASTRA GPU、量化指标 |
| 🎯 识别 | MONAI 兼容、多指标、ONNX 导出 |
| 📊 实验 | 唯一 ID、批量实验、日志导出 |

### 安装（科研版）

```bash
# 1. 克隆 research 分支
git clone -b research https://github.com/yangfanconan/ct_simulation.git
cd ct_simulation

# 2. 安装 Python 依赖
cd python_research
pip install -r requirements.txt

# 3. 安装 ASTRA（GPU 加速，可选）
conda install -c astra-toolbox astra-toolbox
```

### 文档（科研版）

- [科研使用手册](docs/manual/科研使用手册.md) - 完整使用指南
- [API 参考](docs/API.md) - GDScript/Python API

## 📊 评估指标

### 图像质量

| 指标 | 公式 | 范围 |
|------|------|------|
| MSE | (1/n) Σ(orig-recon)² | [0, ∞) ↓ |
| PSNR | 10·log₁₀(MAX²/MSE) | [0, ∞) ↑ |
| SSIM | 结构相似性 | [0, 1] ↑ |

### 识别性能

| 指标 | 公式 | 范围 |
|------|------|------|
| Dice | 2\|A∩B\| / (\|A\|+\|B\|) | [0, 1] ↑ |
| IoU | \|A∩B\| / \|A∪B\| | [0, 1] ↑ |

## 📁 项目结构

```
ct_simulation/
├── godot/                          # Godot 项目
├── python_algorithms/              # Python 算法（基础版）
├── python_research/                # Python 科研服务（科研版）
└── docs/
    └── manual/
        └── 科研使用手册.md
```

## 📄 许可证

MIT License

## 🙏 致谢

### 基础版

- Godot Engine - 游戏引擎和可视化
- NumPy - 数值计算
- SciPy - 科学计算

### 科研版

- ASTRA Toolbox - GPU 加速 CT 重建
- MONAI - 医学图像深度学习
- pydicom - DICOM 文件处理
- NiBabel - NIfTI 文件处理

## 📬 联系方式

- **Issues**: [GitHub Issues](https://github.com/yangfanconan/ct_simulation/issues)
- **邮箱**: your.email@example.com
