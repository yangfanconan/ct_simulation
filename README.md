# CT Scanning Simulation & Algorithm Verification System

<div align="center">

[![Platform](https://img.shields.io/badge/platform-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)
[![License](https://img.shields.io/badge/license-MIT-yellow)](LICENSE)

**A comprehensive platform for CT scanning simulation, reconstruction algorithms, and object recognition verification**

[中文](#中文说明) | [English](#english-documentation) | [Español](#documentación-en-español) | [日本語](#日本語ドキュメント)

</div>

---

## 🎯 Overview

This system provides a complete workflow for CT (Computed Tomography) scanning simulation and algorithm verification:

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Design    │ →  │    Scan     │ →  │ Reconstruct │ →  │  Recognize  │ →  │   Export    │
│   3D Objects│    │  Sinogram   │    │   FBP/ART   │    │  U-Net/YOLO │    │  PNG/Report │
└─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
```

### ✨ Key Features

| Module | Features |
|--------|----------|
| **📐 Design** | Create 3D phantoms (box, sphere, cylinder), Configure CT values (HU), Position adjustment |
| **📷 Scan** | Slice thickness, Detector count, Projection angles, Real ray-tracing simulation |
| **🔄 Reconstruct** | FBP, ART, OSEM, SIRT algorithms, Multiple filters (Ram-Lak, Shepp-Logan, etc.) |
| **🎯 Recognize** | Threshold segmentation, Region growing, U-Net, YOLO integration |
| **💾 Export** | PNG images, Numpy arrays, JSON data, Evaluation reports |

---

## 🚀 Quick Start

### Prerequisites

- **Godot Engine**: 4.2 or later
- **Python**: 3.8 or later (for algorithm service)
- **OS**: Windows 10+ / Linux / macOS

### Installation

#### 1. Clone the Repository

```bash
git clone https://github.com/yourusername/ct-simulation.git
cd ct-simulation
```

#### 2. Install Python Dependencies (Optional)

```bash
cd python_algorithms
pip install -r requirements.txt
```

#### 3. Open in Godot

1. Launch Godot Engine 4.x
2. Click "Import" → Select `godot/project.godot`
3. Click "Import & Edit"
4. Press F5 to run

### Usage Example

```
1. Design Mode → Add sphere (bone, 1000 HU) at position (15, 0, 0)
2. Scan Mode → Set slice thickness 1.0mm, 256 detectors, 90 projections → Start Scan
3. Reconstruction → Select FBP + Ram-Lak filter → Start Reconstruction
4. Recognition → Select Threshold → Start Recognition (red overlay shows result)
5. Export → Export PNG images and report
```

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Godot 4.x Frontend                        │
│  ┌─────────┬─────────┬─────────┬─────────┬─────────────┐   │
│  │ Design  │  Scan   │ Reconst │ Recognize│   Export    │   │
│  └─────────┴─────────┴─────────┴─────────┴─────────────┘   │
│                          ↓ HTTP API                         │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                   Python Algorithm Service                   │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ FBP │ ART │ OSEM │ Segmentation │ Evaluation Metrics│   │
│  └─────────────────────────────────────────────────────┘   │
│              NumPy / SciPy / scikit-image                   │
└─────────────────────────────────────────────────────────────┘
```

### Project Structure

```
ct-simulation/
├── godot/                      # Godot project
│   ├── project.godot
│   ├── scenes/
│   │   └── main/
│   │       ├── main.tscn
│   │       └── test_ui.tscn
│   ├── scripts/
│   │   ├── core/
│   │   │   ├── global_state.gd
│   │   │   ├── algorithm_service.gd
│   │   │   ├── logger.gd
│   │   │   └── resource_manager.gd
│   │   ├── modules/
│   │   │   ├── design/
│   │   │   ├── scan/
│   │   │   ├── reconstruction/
│   │   │   ├── recognition/
│   │   │   └── verification/
│   │   └── ui/
│   │       └── main_controller.gd
│   └── resources/
├── python_algorithms/          # Python algorithms
│   ├── algorithm_service.py
│   ├── requirements.txt
│   └── tests/
│       └── test_algorithms.py
├── docs/
├── README.md
└── LICENSE
```

---

## 🔬 Algorithms

### Reconstruction Algorithms

| Algorithm | Description | Use Case |
|-----------|-------------|----------|
| **FBP** | Filtered Back Projection based on Fourier Slice Theorem | Standard CT, fast reconstruction |
| **ART** | Algebraic Reconstruction Technique, iterative solving | Sparse projections |
| **OSEM** | Ordered Subset Expectation Maximization | Low-dose CT, PET |
| **SIRT** | Simultaneous Iterative Reconstruction Technique | Noise reduction |

### Recognition Algorithms

| Algorithm | Type | Description |
|-----------|------|-------------|
| **Threshold** | Segmentation | Otsu automatic thresholding |
| **Region Growing** | Segmentation | Seed-based region expansion |
| **U-Net** | Deep Learning | Medical image segmentation |
| **YOLO** | Object Detection | Real-time detection |

### Evaluation Metrics

- **Dice Coefficient**: 2|A∩B| / (|A|+|B|)
- **IoU (Intersection over Union)**: |A∩B| / |A∪B|
- **Accuracy**: (TP+TN) / (TP+TN+FP+FN)
- **Precision**: TP / (TP+FP)
- **Recall**: TP / (TP+FN)

---

## 📊 API Reference

### Python Service API

#### POST /api/v1/reconstruct

```json
{
    "algorithm": "fbp",
    "projection_data": [[...]],
    "parameters": {"filter_type": "ram_lak"},
    "request_id": "req_001"
}
```

#### POST /api/v1/recognize

```json
{
    "model_type": "threshold",
    "image_data": [[...]],
    "request_id": "req_002"
}
```

#### POST /api/v1/evaluate

```json
{
    "prediction": [[...]],
    "ground_truth": [[...]],
    "metrics": ["dice", "iou"]
}
```

---

## 🧪 Testing

### Run Python Tests

```bash
cd python_algorithms
python3 tests/test_algorithms.py
```

Expected output:
```
============================================================
All tests passed! ✓
============================================================
```

### Run Godot Tests

1. Open Godot Engine
2. Import the project
3. Open `res://scenes/main/test_ui.tscn`
4. Press F5 to run

---

## 📖 Documentation

- [Full Documentation](docs/README.md)
- [Quick Reference](docs/QUICK_REFERENCE.md)
- [API Documentation](http://localhost:8001/docs) (when service is running)

---

## 🤝 Contributing

We welcome contributions! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

- [Godot Engine](https://godotengine.org/) - Game engine and visualization
- [NumPy](https://numpy.org/) - Numerical computing
- [SciPy](https://scipy.org/) - Scientific computing
- [scikit-image](https://scikit-image.org/) - Image processing

---

## 📬 Contact

- **Issues**: [GitHub Issues](https://github.com/yourusername/ct-simulation/issues)
- **Email**: your.email@example.com

---

## ⭐ Star History

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=yourusername/ct-simulation&type=Date)](https://star-history.com/#yourusername/ct-simulation&Date)

</div>

---

---

# 中文说明

<div align="center">

**CT 扫描模拟与算法验证系统**

[![平台](https://img.shields.io/badge/平台-Godot%204.x-blue)](https://godotengine.org/)
[![Python](https://img.shields.io/badge/python-3.8+-green)](https://www.python.org/)

</div>

## 🎯 项目简介

本系统提供完整的 CT 扫描模拟和算法验证工作流程：

- **3D 模拟物设计**：创建长方体、球体、圆柱体等，配置 CT 值（HU 值）
- **CT 扫描模拟**：设置层厚、探测器数量、投影角度，真实射线追踪
- **CT 重建算法**：FBP、ART、OSEM、SIRT 多种算法
- **物体识别**：阈值分割、区域生长、U-Net、YOLO 集成
- **文件导出**：PNG 图像、Numpy 数组、JSON 数据、评估报告

## 🚀 快速开始

### 安装

```bash
# 1. 克隆仓库
git clone https://github.com/yourusername/ct-simulation.git
cd ct-simulation

# 2. 安装 Python 依赖（可选）
cd python_algorithms
pip install -r requirements.txt

# 3. 在 Godot 中打开
# 启动 Godot Engine 4.x → 导入 → 选择 godot/project.godot
```

### 使用示例

```
1. 设计模式 → 添加球体（骨骼，1000 HU）于位置 (15, 0, 0)
2. 扫描模式 → 设置层厚 1.0mm，256 探测器，90 投影 → 开始扫描
3. 重建模式 → 选择 FBP + Ram-Lak 滤波器 → 开始重建
4. 识别模式 → 选择阈值分割 → 开始识别（红色高亮显示）
5. 导出模式 → 导出 PNG 图像和报告
```

## 📊 核心功能

| 模块 | 功能 |
|------|------|
| 📐 设计 | 几何体创建、HU 值配置、位置调整 |
| 📷 扫描 | 层厚、探测器、投影数、射线追踪 |
| 🔄 重建 | FBP/ART/OSEM/SIRT、多种滤波器 |
| 🎯 识别 | 阈值分割、区域生长、深度学习 |
| 💾 导出 | PNG、Numpy、JSON、报告 |

## 📖 文档

- [完整文档](docs/README.md)
- [快速参考](docs/QUICK_REFERENCE.md)

## 📄 许可证

MIT License

---

---

# Documentación en Español

<div align="center">

**Sistema de Simulación de Escaneo CT y Verificación de Algoritmos**

</div>

## 🎯 Descripción General

Este sistema proporciona un flujo de trabajo completo para la simulación de escaneo CT y verificación de algoritmos:

- **Diseño 3D**: Crear objetos geométricos, configurar valores CT (HU)
- **Escaneo CT**: Generar sinograma con trazado de rayos real
- **Reconstrucción**: Algoritmos FBP, ART, OSEM, SIRT
- **Reconocimiento**: Segmentación, U-Net, YOLO
- **Exportación**: Imágenes PNG, datos JSON, informes

## 🚀 Inicio Rápido

```bash
# 1. Clonar repositorio
git clone https://github.com/yourusername/ct-simulation.git

# 2. Instalar dependencias de Python
cd ct-simulation/python_algorithms
pip install -r requirements.txt

# 3. Abrir en Godot Engine 4.x
```

## 📊 Características Principales

| Módulo | Funciones |
|--------|----------|
| 📐 Diseño | Objetos 3D, valores HU, posición |
| 📷 Escaneo | Parámetros, sinograma, proyecciones |
| 🔄 Reconstrucción | FBP/ART/OSEM, filtros |
| 🎯 Reconocimiento | Segmentación, métricas |
| 💾 Exportación | PNG, JSON, informes |

## 📄 Licencia

MIT License

---

---

# 日本語ドキュメント

<div align="center">

**CT スキャンシミュレーション＆アルゴリズム検証システム**

</div>

## 🎯 概要

このシステムは、CT スキャンのシミュレーションとアルゴリズム検証のための完全なワークフローを提供します：

- **3D 設計**: 幾何学的オブジェクトの作成、CT 値（HU）の設定
- **CT スキャン**: 実際の光線追跡によるシノグラム生成
- **再構成**: FBP、ART、OSEM、SIRT アルゴリズム
- **認識**: 閾値処理、領域成長、U-Net、YOLO
- **エクスポート**: PNG 画像、JSON データ、評価レポート

## 🚀 クイックスタート

```bash
# 1. リポジトリをクローン
git clone https://github.com/yourusername/ct-simulation.git

# 2. Python 依存関係をインストール
cd ct-simulation/python_algorithms
pip install -r requirements.txt

# 3. Godot Engine 4.x で開く
```

## 📊 主な機能

| モジュール | 機能 |
|-----------|------|
| 📐 設計 | 3D オブジェクト、HU 値、位置調整 |
| 📷 スキャン | 層厚、検出器、投影、光線追跡 |
| 🔄 再構成 | FBP/ART/OSEM、フィルタ |
| 🎯 認識 | セグメンテーション、指標 |
| 💾 エクスポート | PNG、JSON、レポート |

## 📄 ライセンス

MIT License
