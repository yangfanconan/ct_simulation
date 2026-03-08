# CT Scanning Simulation & Algorithm Verification System (Research Edition)

<div align="center">

[![Platform](https://img.shields.io/badge/platform-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)
[![License](https://img.shields.io/badge/license-MIT-yellow)](LICENSE)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.xxxxx.svg)](https://doi.org/10.5281/zenodo.xxxxx)

**Research-grade CT Scanning Simulation and Algorithm Verification Platform**

[English](#english-documentation) | [中文](#中文文档)

</div>

---

## 🎯 Overview

A comprehensive platform for CT (Computed Tomography) scanning simulation, reconstruction algorithm development, and object recognition verification, designed for scientific research with:

- **Standardization**: DICOM 3.0, NIfTI-1 compliance
- **Reproducibility**: Experiment management with unique IDs
- **Quantification**: MSE, PSNR, SSIM, Dice, IoU metrics
- **GPU Acceleration**: ASTRA Toolbox integration
- **Deep Learning**: MONAI/PyTorch integration

### ✨ Key Features

| Module | Research Features |
|--------|------------------|
| **📐 3D Phantom Design** | STL/PLY import, Physical properties (density, Z), HU gradient mapping |
| **📷 CT Scan Simulation** | DICOM RT/NIfTI I/O, Noise/artifact simulation, Scanner templates (Siemens/GE/Philips) |
| **🔄 Reconstruction** | FBP/ART/OSEM/SIRT, ASTRA GPU acceleration, Modular pipeline, Quantitative metrics |
| **🎯 Recognition** | MONAI/PyTorch, Multi-metric evaluation, ONNX export, Single-sample debugging |
| **📊 Experiment Mgmt** | Unique ID, Batch experiments, JSON/CSV export, Result comparison |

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
│         NumPy / SciPy / PyTorch / scikit-image              │
└─────────────────────────────────────────────────────────────┘
```

---

## 🚀 Quick Start

### Prerequisites

- **Godot**: 4.2+
- **Python**: 3.8+
- **GPU** (optional): NVIDIA CUDA 11.0+ for ASTRA

### Installation

```bash
# 1. Clone repository
git clone https://github.com/yangfanconan/ct_simulation_research.git
cd ct_simulation_research

# 2. Install Python dependencies
cd python_research
pip install -r requirements.txt

# 3. Install ASTRA (GPU acceleration, optional)
conda install -c astra-toolbox astra-toolbox

# 4. Open in Godot
# Launch Godot Engine 4.x → Import → Select godot/project.godot
```

### Usage Example

```gdscript
# 1. Create experiment
var exp_id = ExperimentManager.create_experiment("FBP_vs_ART", "Reconstruction comparison")

# 2. Set parameters
ExperimentManager.set_scan_parameters({
    "slice_thickness": 1.0,
    "detector_count": 512,
    "num_projections": 180
})

# 3. Run reconstruction
var results = run_reconstruction()

# 4. Record metrics
ExperimentManager.record_results({
    "mse": 0.0012,
    "psnr": 35.2,
    "ssim": 0.95
})

# 5. Export
ExperimentManager.export_results_to_json()
```

---

## 📊 Metrics

### Image Quality

| Metric | Formula | Range |
|--------|---------|-------|
| **MSE** | (1/n) Σ(orig-recon)² | [0, ∞) ↓ |
| **PSNR** | 10·log₁₀(MAX²/MSE) | [0, ∞) ↑ |
| **SSIM** | (2μₓμᵧ+C₁)(2σₓᵧ+C₂) / ... | [0, 1] ↑ |

### Recognition Performance

| Metric | Formula | Range |
|--------|---------|-------|
| **Dice** | 2|A∩B| / (|A|+|B|) | [0, 1] ↑ |
| **IoU** | |A∩B| / |A∪B| | [0, 1] ↑ |
| **Sensitivity** | TP / (TP+FN) | [0, 1] ↑ |

---

## 🔬 Typical Experiments

### Experiment 1: Metal Artifact Reduction

```gdscript
# Create phantom with metal implant
var metal = design_module.add_sphere(5.0, Vector3(20, 0, 0))
design_module.set_object_hu(metal, 3000)  # 3000 HU

# Simulate beam hardening
ExperimentManager.set_scan_parameters({
    "simulate_beam_hardening": true
})

# Compare algorithms
var algorithms = ["fbp", "art", "osem"]
for algo in algorithms:
    # Run and compare
```

### Experiment 2: Segmentation Validation

```python
# MONAI integration
from monai.networks.nets import UNet
model = UNet(spatial_dims=2, in_channels=1, out_channels=2)

# Evaluate
from ct_research_service import MetricsCalculator
metrics = MetricsCalculator.calculate_all(prediction, ground_truth)
```

---

## 📖 Documentation

- [Research Manual](docs/manual/科研使用手册.md) - Full usage guide
- [API Reference](docs/API.md) - GDScript/Python API
- [Examples](docs/examples/) - Sample experiments

---

## 🤝 Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

### Areas for Contribution

- [ ] New reconstruction algorithms
- [ ] Noise/artifact models
- [ ] Deep learning models
- [ ] DICOM/NIfTI compatibility
- [ ] Documentation

---

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

- [Godot Engine](https://godotengine.org/)
- [ASTRA Toolbox](https://www.astra-toolbox.com/)
- [MONAI](https://monai.io/)
- [pydicom](https://pydicom.github.io/)
- [NiBabel](https://nipy.org/nibabel/)

---

## 📬 Contact

- **Issues**: [GitHub Issues](https://github.com/yangfanconan/ct_simulation_research/issues)
- **Email**: your.email@example.com

---

---

# 中文文档

<div align="center">

**CT 扫描模拟与算法验证系统（科研版）**

[![平台](https://img.shields.io/badge/平台-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)

</div>

## 🎯 项目简介

面向科研的 CT 扫描模拟与算法验证平台，具备：

- **标准化**: DICOM 3.0、NIfTI-1 兼容
- **可复现**: 实验管理 + 唯一 ID
- **量化评估**: MSE/PSNR/SSIM/Dice/IoU
- **GPU 加速**: ASTRA Toolbox 集成
- **深度学习**: MONAI/PyTorch 集成

## 🚀 快速开始

```bash
# 1. 克隆仓库
git clone https://github.com/yangfanconan/ct_simulation_research.git

# 2. 安装依赖
cd ct_simulation_research/python_research
pip install -r requirements.txt

# 3. 在 Godot 中打开
```

## 📊 核心功能

| 模块 | 科研特性 |
|------|---------|
| 📐 设计 | STL/PLY 导入、物理属性、HU 梯度 |
| 📷 扫描 | DICOM/NIfTI、噪声伪影、设备模板 |
| 🔄 重建 | FBP/ART/OSEM、ASTRA GPU、量化指标 |
| 🎯 识别 | MONAI 兼容、多指标、ONNX 导出 |
| 📊 实验 | 唯一 ID、批量实验、日志导出 |

## 📖 文档

- [科研使用手册](docs/manual/科研使用手册.md)
- [API 参考](docs/API.md)
- [示例](docs/examples/)

## 📄 许可证

MIT License
