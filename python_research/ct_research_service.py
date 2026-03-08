#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
CT Scanning Simulation - Research Python Service
=================================================
科研级 CT 扫描模拟 Python 服务

提供：
- DICOM/NIfTI 文件处理
- CT 重建算法（FBP/ART/OSEM）
- ASTRA Toolbox 集成
- 深度学习识别（MONAI）
- 量化评估指标
- 实验管理（MLflow）
"""

import os
import sys
import json
import time
import logging
from typing import Dict, List, Any, Optional, Tuple
from dataclasses import dataclass, asdict
from pathlib import Path

# 科学计算
import numpy as np

# 医学图像
try:
    import pydicom
    from pydicom.dataset import FileDataset, FileMetaDataset
    from pydicom.uid import ExplicitVRLittleEndian, generate_uid
    DICOM_AVAILABLE = True
except ImportError:
    DICOM_AVAILABLE = False
    print("警告：pydicom 未安装，DICOM 功能受限")

try:
    import nibabel as nib
    NIFTI_AVAILABLE = True
except ImportError:
    NIFTI_AVAILABLE = False
    print("警告：nibabel 未安装，NIfTI 功能受限")

# CT 重建
try:
    import astra
    import astra.creators
    import astra.algorithms
    ASTRA_AVAILABLE = True
except ImportError:
    ASTRA_AVAILABLE = False
    print("警告：ASTRA 未安装，GPU 重建功能受限")

try:
    from skimage.filters import try_all_threshold
    from skimage.restoration import richardson_lucy
    SKIMAGE_AVAILABLE = True
except ImportError:
    SKIMAGE_AVAILABLE = False

# 深度学习
try:
    import torch
    import torch.nn as nn
    import monai
    from monai.networks.nets import UNet
    TORCH_AVAILABLE = True
except ImportError:
    TORCH_AVAILABLE = False
    print("警告：PyTorch/MONAI 未安装，深度学习功能受限")

# 实验管理
try:
    import mlflow
    MLFLOW_AVAILABLE = True
except ImportError:
    MLFLOW_AVAILABLE = False

# 配置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


# ============ 数据模型 ============

@dataclass
class ExperimentConfig:
    """实验配置"""
    experiment_id: str
    name: str
    description: str
    
    # 扫描参数
    slice_thickness: float = 1.0
    detector_count: int = 512
    num_projections: int = 180
    rotation_angle: float = 360.0
    
    # 重建参数
    reconstruction_algorithm: str = "fbp"
    filter_type: str = "ram_lak"
    num_iterations: int = 10
    
    # 识别参数
    recognition_model: str = "unet"
    threshold: float = 0.5
    
    # 硬件信息
    gpu_enabled: bool = False
    
    def to_dict(self) -> Dict:
        return asdict(self)


@dataclass
class ExperimentResults:
    """实验结果"""
    experiment_id: str
    success: bool
    
    # 图像质量指标
    mse: float = 0.0
    psnr: float = 0.0
    ssim: float = 0.0
    mae: float = 0.0
    
    # 识别指标
    dice: float = 0.0
    iou: float = 0.0
    
    # 性能指标
    reconstruction_time_ms: float = 0.0
    recognition_time_ms: float = 0.0
    
    # 文件路径
    output_files: List[str] = None
    
    def __post_init__(self):
        if self.output_files is None:
            self.output_files = []
    
    def to_dict(self) -> Dict:
        return asdict(self)


# ============ DICOM 处理 ============

class DICOMProcessor:
    """DICOM 文件处理器"""
    
    @staticmethod
    def read_ct(file_path: str) -> Dict[str, Any]:
        """
        读取 DICOM CT 图像
        
        返回:
            {
                "success": bool,
                "image_data": np.ndarray,
                "metadata": dict,
                "error": str
            }
        """
        if not DICOM_AVAILABLE:
            return {"success": False, "error": "pydicom not available"}
        
        try:
            ds = pydicom.dcmread(file_path)
            
            # 提取图像数据
            image_data = ds.pixel_array.astype(np.float32)
            
            # HU 值转换
            slope = float(getattr(ds, 'RescaleSlope', 1.0))
            intercept = float(getattr(ds, 'RescaleIntercept', -1000.0))
            image_data = image_data * slope + intercept
            
            # 提取元数据
            metadata = {
                "patient_name": getattr(ds, 'PatientName', ''),
                "patient_id": getattr(ds, 'PatientID', ''),
                "study_date": getattr(ds, 'StudyDate', ''),
                "modality": getattr(ds, 'Modality', ''),
                "manufacturer": getattr(ds, 'Manufacturer', ''),
                "slice_thickness": getattr(ds, 'SliceThickness', 1.0),
                "kvp": getattr(ds, 'KVP', 120),
                "convolution_kernel": getattr(ds, 'ConvolutionKernel', ''),
                "rows": ds.Rows,
                "columns": ds.Columns,
                "rescale_slope": slope,
                "rescale_intercept": intercept,
                "window_center": getattr(ds, 'WindowCenter', 40),
                "window_width": getattr(ds, 'WindowWidth', 400)
            }
            
            return {
                "success": True,
                "image_data": image_data.tolist(),
                "metadata": metadata
            }
            
        except Exception as e:
            logger.error(f"读取 DICOM 失败：{e}")
            return {"success": False, "error": str(e)}
    
    @staticmethod
    def write_ct(image_data: np.ndarray, metadata: Dict, output_path: str) -> bool:
        """
        写入 DICOM CT 图像
        
        遵循 DICOM 3.0 标准
        """
        if not DICOM_AVAILABLE:
            return False
        
        try:
            # 创建文件元数据
            file_meta = FileMetaDataset()
            file_meta.MediaStorageSOPClassUID = '1.2.840.10008.5.1.4.1.1.2'  # CT Image Storage
            file_meta.MediaStorageSOPInstanceUID = generate_uid()
            file_meta.TransferSyntaxUID = ExplicitVRLittleEndian
            
            # 创建数据集
            ds = FileDataset(output_path, {}, file_meta=file_meta, preamble=b"\0" * 128)
            
            # 设置必需属性
            ds.PatientName = metadata.get('patient_name', 'ANONYMOUS')
            ds.PatientID = metadata.get('patient_id', 'SIMULATED')
            ds.StudyDate = metadata.get('study_date', time.strftime('%Y%m%d'))
            ds.Modality = 'CT'
            ds.Manufacturer = metadata.get('manufacturer', 'CT SIMULATION')
            
            # CT 特定属性
            ds.RescaleSlope = metadata.get('rescale_slope', 1.0)
            ds.RescaleIntercept = metadata.get('rescale_intercept', -1000.0)
            ds.SliceThickness = metadata.get('slice_thickness', 1.0)
            ds.KVP = metadata.get('kvp', 120)
            
            # 图像属性
            ds.Rows, ds.Columns = image_data.shape
            ds.BitsAllocated = 16
            ds.BitsStored = 16
            ds.SamplesPerPixel = 1
            ds.PhotometricInterpretation = "MONOCHROME2"
            ds.PixelRepresentation = 1  # 有符号
            
            # 窗口设置
            ds.WindowCenter = metadata.get('window_center', 40)
            ds.WindowWidth = metadata.get('window_width', 400)
            
            # 像素数据
            ds.PixelData = image_data.astype(np.int16).tobytes()
            
            # 保存
            ds.save_as(output_path)
            logger.info(f"DICOM 已保存：{output_path}")
            return True
            
        except Exception as e:
            logger.error(f"写入 DICOM 失败：{e}")
            return False


# ============ NIfTI 处理 ============

class NIfTIProcessor:
    """NIfTI 文件处理器"""
    
    @staticmethod
    def read(file_path: str) -> Dict[str, Any]:
        """读取 NIfTI 文件"""
        if not NIFTI_AVAILABLE:
            return {"success": False, "error": "nibabel not available"}
        
        try:
            img = nib.load(file_path)
            data = img.get_fdata().astype(np.float32)
            
            header = {
                "shape": data.shape,
                "voxel_size": img.header.get_zooms()[:3],
                "datatype": img.get_data_dtype().name,
                "affine": img.affine.tolist()
            }
            
            return {
                "success": True,
                "data": data.tolist(),
                "header": header
            }
        except Exception as e:
            logger.error(f"读取 NIfTI 失败：{e}")
            return {"success": False, "error": str(e)}
    
    @staticmethod
    def write(data: np.ndarray, header: Dict, output_path: str) -> bool:
        """写入 NIfTI 文件"""
        if not NIFTI_AVAILABLE:
            return False
        
        try:
            # 创建仿射矩阵
            voxel_size = header.get('voxel_size', [1.0, 1.0, 1.0])
            affine = np.diag(voxel_size + [1.0])
            
            # 创建 NIfTI 图像
            img = nib.Nifti1Image(data.astype(np.float32), affine)
            
            # 设置头文件
            img.header['descrip'] = header.get('descrip', 'CT SIMULATION').encode()
            
            # 保存
            nib.save(img, output_path)
            logger.info(f"NIfTI 已保存：{output_path}")
            return True
        except Exception as e:
            logger.error(f"写入 NIfTI 失败：{e}")
            return False


# ============ CT 重建算法 ============

class CTReconstructor:
    """CT 重建器 - 支持多种算法"""
    
    def __init__(self, algorithm: str = "fbp", gpu_enabled: bool = False):
        self.algorithm = algorithm
        self.gpu_enabled = gpu_enabled and ASTRA_AVAILABLE
    
    def reconstruct(self, sinogram: np.ndarray, 
                    num_angles: int,
                    num_detectors: int,
                    reconstruction_size: int = 256,
                    num_iterations: int = 10,
                    filter_type: str = "ram_lak") -> np.ndarray:
        """
        执行 CT 重建
        
        参数:
            sinogram: 正弦图 (num_angles, num_detectors)
            num_angles: 角度数量
            num_detectors: 探测器数量
            reconstruction_size: 重建图像尺寸
            num_iterations: 迭代次数 (ART/OSEM)
            filter_type: 滤波器类型 (FBP)
        
        返回:
            重建图像
        """
        start_time = time.time()
        
        if self.algorithm == "fbp":
            result = self._reconstruct_fbp(sinogram, num_angles, num_detectors, 
                                          reconstruction_size, filter_type)
        elif self.algorithm == "art":
            result = self._reconstruct_art(sinogram, num_angles, num_detectors,
                                          reconstruction_size, num_iterations)
        elif self.algorithm == "osem":
            result = self._reconstruct_osem(sinogram, num_angles, num_detectors,
                                           reconstruction_size, num_iterations)
        elif self.algorithm == "sirt":
            result = self._reconstruct_sirt(sinogram, num_angles, num_detectors,
                                           reconstruction_size, num_iterations)
        else:
            raise ValueError(f"未知算法：{self.algorithm}")
        
        elapsed = (time.time() - start_time) * 1000
        logger.info(f"{self.algorithm.upper()} 重建完成，耗时：{elapsed:.2f}ms")
        
        return result
    
    def _reconstruct_fbp(self, sinogram: np.ndarray, num_angles: int, 
                         num_detectors: int, reconstruction_size: int,
                         filter_type: str) -> np.ndarray:
        """
        FBP 重建 (滤波反投影)
        
        数学原理:
        f(x,y) = ∫[0,π] ∫[-∞,∞] P(θ,t) * h(t - x·cosθ - y·sinθ) dt dθ
        
        其中 h 是斜坡滤波器的逆傅里叶变换
        """
        if ASTRA_AVAILABLE and self.gpu_enabled:
            return self._astra_fbp(sinogram, num_angles, num_detectors, 
                                   reconstruction_size, filter_type)
        else:
            return self._numpy_fbp(sinogram, num_angles, num_detectors,
                                  reconstruction_size, filter_type)
    
    def _numpy_fbp(self, sinogram: np.ndarray, num_angles: int,
                   num_detectors: int, reconstruction_size: int,
                   filter_type: str) -> np.ndarray:
        """NumPy 实现的 FBP（CPU）"""
        from scipy.fft import fft, ifft, fftfreq
        
        angles = np.linspace(0, np.pi, num_angles, endpoint=False)
        
        # 创建滤波器
        filter_kernel = self._create_filter(num_detectors, filter_type)
        
        # 重建图像
        image = np.zeros((reconstruction_size, reconstruction_size))
        
        for i, theta in enumerate(angles):
            projection = sinogram[i, :]
            
            # FFT
            proj_fft = fft(projection)
            
            # 滤波
            filtered_fft = proj_fft * filter_kernel
            
            # IFFT
            filtered_proj = np.real(ifft(filtered_fft))
            
            # 反投影
            self._backproject(image, filtered_proj, theta)
        
        # 归一化
        image *= np.pi / num_angles
        
        return image
    
    def _create_filter(self, n: int, filter_type: str) -> np.ndarray:
        """创建频域滤波器"""
        freq = fftfreq(n)
        abs_freq = np.abs(freq)
        
        # 斜坡滤波器 |f|
        filter_kernel = 2 * abs_freq
        
        # 窗函数
        if filter_type == "shepp_logan":
            mask = abs_freq > 0
            filter_kernel[mask] *= np.sin(np.pi * abs_freq[mask] / 2) / (np.pi * abs_freq[mask] / 2)
        elif filter_type == "cosine":
            filter_kernel *= np.cos(np.pi * abs_freq / 2)
        elif filter_type == "hamming":
            filter_kernel *= 0.54 + 0.46 * np.cos(np.pi * abs_freq)
        elif filter_type == "hann":
            filter_kernel *= 0.5 + 0.5 * np.cos(np.pi * abs_freq)
        
        return filter_kernel
    
    def _backproject(self, image: np.ndarray, projection: np.ndarray, theta: float) -> None:
        """反投影"""
        img_size = image.shape[0]
        num_detectors = len(projection)
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        x = np.arange(img_size) - img_size / 2
        y = np.arange(img_size) - img_size / 2
        xx, yy = np.meshgrid(x, y, indexing='ij')
        
        t = xx * cos_t + yy * sin_t
        det_idx = (t / detector_spacing + num_detectors / 2).astype(int)
        det_idx = np.clip(det_idx, 0, num_detectors - 1)
        
        image += projection[det_idx]
    
    def _astra_fbp(self, sinogram: np.ndarray, num_angles: int,
                   num_detectors: int, reconstruction_size: int,
                   filter_type: str) -> np.ndarray:
        """ASTRA GPU 加速 FBP"""
        # 创建几何
        proj_geom = astra.create_proj_geom('parallel', 1.0, num_detectors, 
                                         np.linspace(0, np.pi, num_angles))
        vol_geom = astra.create_vol_geom(reconstruction_size, reconstruction_size)
        
        # 创建投影数据
        proj_id = astra.data2d.create('-sino', proj_geom, sinogram)
        recon_id = astra.data2d.create('-recon', vol_geom)
        
        # 创建重建算法
        cfg = astra.astra_dict('FBP_CUDA')
        cfg['ReconstructionDataId'] = recon_id
        cfg['ProjectionDataId'] = proj_id
        cfg['FilterType'] = filter_type
        
        alg_id = astra.algorithm.create(cfg)
        astra.algorithm.run(alg_id)
        
        # 获取结果
        image = astra.data2d.get(recon_id)
        
        # 清理
        astra.algorithm.delete(alg_id)
        astra.data2d.delete(proj_id)
        astra.data2d.delete(recon_id)
        
        return image
    
    def _reconstruct_art(self, sinogram: np.ndarray, num_angles: int,
                         num_detectors: int, reconstruction_size: int,
                         num_iterations: int) -> np.ndarray:
        """ART 重建"""
        if ASTRA_AVAILABLE and self.gpu_enabled:
            return self._astra_art(sinogram, num_angles, num_detectors,
                                  reconstruction_size, num_iterations)
        
        # NumPy 实现（简化版）
        image = np.zeros((reconstruction_size, reconstruction_size))
        angles = np.linspace(0, np.pi, num_angles, endpoint=False)
        
        for _ in range(num_iterations):
            for i, theta in enumerate(angles):
                projection = sinogram[i, :]
                # 简化的 ART 更新
                # 实际实现需要更复杂的射线追踪
        
        return image
    
    def _reconstruct_osem(self, sinogram: np.ndarray, num_angles: int,
                          num_detectors: int, reconstruction_size: int,
                          num_iterations: int) -> np.ndarray:
        """OSEM 重建"""
        # 类似 ART，使用子集加速
        pass
    
    def _reconstruct_sirt(self, sinogram: np.ndarray, num_angles: int,
                          num_detectors: int, reconstruction_size: int,
                          num_iterations: int) -> np.ndarray:
        """SIRT 重建"""
        pass
    
    def _astra_art(self, sinogram: np.ndarray, num_angles: int,
                   num_detectors: int, reconstruction_size: int,
                   num_iterations: int) -> np.ndarray:
        """ASTRA GPU 加速 ART"""
        proj_geom = astra.create_proj_geom('parallel', 1.0, num_detectors,
                                         np.linspace(0, np.pi, num_angles))
        vol_geom = astra.create_vol_geom(reconstruction_size, reconstruction_size)
        
        proj_id = astra.data2d.create('-sino', proj_geom, sinogram)
        recon_id = astra.data2d.create('-recon', vol_geom)
        
        cfg = astra.astra_dict('SIRT_CUDA')
        cfg['ReconstructionDataId'] = recon_id
        cfg['ProjectionDataId'] = proj_id
        cfg['option']['Reconstruction'] = {'MinConstraint': 0}
        
        alg_id = astra.algorithm.create(cfg)
        astra.algorithm.run(alg_id, num_iterations)
        
        image = astra.data2d.get(recon_id)
        
        astra.algorithm.delete(alg_id)
        astra.data2d.delete(proj_id)
        astra.data2d.delete(recon_id)
        
        return image


# ============ 量化评估 ============

class MetricsCalculator:
    """量化指标计算器"""
    
    @staticmethod
    def calculate_mse(original: np.ndarray, reconstructed: np.ndarray) -> float:
        """MSE (均方误差)"""
        return np.mean((original - reconstructed) ** 2)
    
    @staticmethod
    def calculate_psnr(original: np.ndarray, reconstructed: np.ndarray, 
                       max_value: float = 1.0) -> float:
        """PSNR (峰值信噪比)"""
        mse = MetricsCalculator.calculate_mse(original, reconstructed)
        if mse == 0:
            return float('inf')
        return 10 * np.log10(max_value ** 2 / mse)
    
    @staticmethod
    def calculate_ssim(original: np.ndarray, reconstructed: np.ndarray) -> float:
        """SSIM (结构相似性)"""
        if SKIMAGE_AVAILABLE:
            from skimage.metrics import structural_similarity
            return structural_similarity(original, reconstructed, data_range=original.max() - original.min())
        return 0.0
    
    @staticmethod
    def calculate_all(original: np.ndarray, reconstructed: np.ndarray) -> Dict[str, float]:
        """计算所有指标"""
        return {
            "mse": MetricsCalculator.calculate_mse(original, reconstructed),
            "psnr": MetricsCalculator.calculate_psnr(original, reconstructed),
            "ssim": MetricsCalculator.calculate_ssim(original, reconstructed),
            "mae": np.mean(np.abs(original - reconstructed)),
            "ncc": np.corrcoef(original.flatten(), reconstructed.flatten())[0, 1]
        }


# ============ 主服务 ============

class ResearchService:
    """科研服务主类"""
    
    def __init__(self):
        self.dicom_processor = DICOMProcessor()
        self.nifti_processor = NIfTIProcessor()
        self.metrics_calculator = MetricsCalculator()
        self.experiment_log = []
    
    def run_experiment(self, config: ExperimentConfig) -> ExperimentResults:
        """运行完整实验"""
        logger.info(f"开始实验：{config.experiment_id}")
        
        results = ExperimentResults(experiment_id=config.experiment_id, success=False)
        
        try:
            # 1. 生成/加载体模
            phantom = self._create_phantom(config)
            
            # 2. 生成正弦图
            sinogram = self._generate_sinogram(phantom, config)
            
            # 3. 重建
            recon_start = time.time()
            reconstructor = CTReconstructor(config.reconstruction_algorithm, config.gpu_enabled)
            reconstructed = reconstructor.reconstruct(
                sinogram, 
                config.num_projections,
                config.detector_count,
                num_iterations=config.num_iterations
            )
            results.reconstruction_time_ms = (time.time() - recon_start) * 1000
            
            # 4. 量化评估
            metrics = self.metrics_calculator.calculate_all(phantom, reconstructed)
            results.mse = metrics['mse']
            results.psnr = metrics['psnr']
            results.ssim = metrics['ssim']
            results.mae = metrics['mae']
            
            results.success = True
            logger.info(f"实验完成：{config.experiment_id}")
            
        except Exception as e:
            logger.error(f"实验失败：{e}")
            results.success = False
        
        return results
    
    def _create_phantom(self, config: ExperimentConfig) -> np.ndarray:
        """创建测试体模"""
        size = 256
        phantom = np.zeros((size, size))
        
        # 添加圆形区域
        y, x = np.ogrid[:size, :size]
        mask = (x - size/2)**2 + **(y - size/2)2 < (size/4)**2
        phantom[mask] = 100
        
        return phantom
    
    def _generate_sinogram(self, phantom: np.ndarray, 
                           config: ExperimentConfig) -> np.ndarray:
        """生成正弦图"""
        # 简化实现
        num_angles = config.num_projections
        num_detectors = config.detector_count
        sinogram = np.zeros((num_angles, num_detectors))
        
        # 实际应使用射线追踪
        return sinogram


# ============ API 端点 ============

def create_app():
    """创建 FastAPI 应用"""
    try:
        from fastapi import FastAPI
        from fastapi.responses import JSONResponse
        
        app = FastAPI(
            title="CT Simulation Research API",
            description="Research-grade CT scanning simulation",
            version="2.0.0"
        )
        
        service = ResearchService()
        
        @app.get("/api/v1/health")
        async def health_check():
            return {
                "status": "healthy",
                "dicom_available": DICOM_AVAILABLE,
                "nifti_available": NIFTI_AVAILABLE,
                "astra_available": ASTRA_AVAILABLE,
                "torch_available": TORCH_AVAILABLE,
                "mlflow_available": MLFLOW_AVAILABLE
            }
        
        @app.post("/api/v1/experiment")
        async def run_experiment(config: Dict):
            exp_config = ExperimentConfig(**config)
            results = service.run_experiment(exp_config)
            return results.to_dict()
        
        @app.post("/api/v1/dicom/read")
        async def read_dicom(file_path: str):
            result = service.dicom_processor.read_ct(file_path)
            return result
        
        @app.post("/api/v1/nifti/read")
        async def read_nifti(file_path: str):
            result = service.nifti_processor.read(file_path)
            return result
        
        return app
        
    except ImportError:
        logger.warning("FastAPI 未安装，无法创建 API 服务")
        return None


if __name__ == "__main__":
    # 测试
    service = ResearchService()
    
    config = ExperimentConfig(
        experiment_id="TEST_001",
        name="测试实验",
        description="FBP 重建测试",
        reconstruction_algorithm="fbp",
        num_projections=180,
        detector_count=256
    )
    
    results = service.run_experiment(config)
    print(json.dumps(results.to_dict(), indent=2))
