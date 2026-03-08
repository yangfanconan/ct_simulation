#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
CT 扫描模拟与算法验证系统 - Python 算法服务
==========================================

提供 CT 重建算法 (FBP/ART/OSEM) 和物体识别算法的 HTTP API 接口

依赖安装:
    pip install -r requirements.txt

运行服务:
    python algorithm_service.py

API 文档:
    GET  /api/v1/health          - 健康检查
    POST /api/v1/reconstruct     - CT 重建
    POST /api/v1/recognize       - 物体识别
    POST /api/v1/evaluate        - 算法评估
    POST /api/v1/sinogram        - 生成正弦图
"""

import os
import sys
import json
import time
import logging
import numpy as np
from typing import Dict, List, Any, Optional, Tuple
from dataclasses import dataclass, asdict
from enum import Enum

# FastAPI 相关
try:
    from fastapi import FastAPI, HTTPException, BackgroundTasks
    from fastapi.responses import JSONResponse
    from pydantic import BaseModel, Field
    import uvicorn
    FASTAPI_AVAILABLE = True
except ImportError:
    FASTAPI_AVAILABLE = False
    print("警告：FastAPI 未安装，将使用简易 HTTP 服务器")

# 科学计算相关
try:
    from scipy import ndimage
    from scipy.fft import fft, ifft, fftfreq
    from skimage import measure, filters, morphology
    SCIPY_AVAILABLE = True
except ImportError:
    SCIPY_AVAILABLE = False
    print("警告：SciPy/Scikit-image 未安装，部分功能受限")

# 配置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


# ============ 数据模型 ============

class ReconstructionAlgorithm(str, Enum):
    """重建算法枚举"""
    FBP = "fbp"
    ART = "art"
    OSEM = "osem"
    SIRT = "sirt"


class FilterType(str, Enum):
    """滤波器类型枚举"""
    RAM_LAK = "ram_lak"
    SHEPP_LOGAN = "shepp_logan"
    COSINE = "cosine"
    HAMMING = "hamming"
    HANN = "hann"


class ReconstructRequest(BaseModel):
    """重建请求模型"""
    algorithm: str = Field(default="fbp", description="重建算法")
    projection_data: List[List[float]] = Field(..., description="投影数据 (正弦图)")
    parameters: Dict[str, Any] = Field(default_factory=dict, description="算法参数")
    request_id: Optional[str] = Field(default=None, description="请求 ID")


class ReconstructResponse(BaseModel):
    """重建响应模型"""
    request_id: str
    success: bool
    algorithm: str
    slices: List[List[List[float]]]
    volume: Optional[List[List[List[float]]]] = None
    duration_ms: float
    message: str


class RecognizeRequest(BaseModel):
    """识别请求模型"""
    model_type: str = Field(default="threshold", description="模型类型")
    image_data: List[List[float]] = Field(..., description="图像数据")
    model_path: Optional[str] = Field(default=None, description="模型路径")
    request_id: Optional[str] = Field(default=None, description="请求 ID")


class RecognizeResponse(BaseModel):
    """识别响应模型"""
    request_id: str
    success: bool
    model_type: str
    detections: List[Dict[str, Any]]
    mask: List[List[int]]
    duration_ms: float
    message: str


class EvaluateRequest(BaseModel):
    """评估请求模型"""
    prediction: List[List[float]] = Field(..., description="预测结果")
    ground_truth: List[List[float]] = Field(..., description="真实标注")
    metrics: List[str] = Field(default=["dice", "iou"], description="评估指标")
    request_id: Optional[str] = Field(default=None, description="请求 ID")


class EvaluateResponse(BaseModel):
    """评估响应模型"""
    request_id: str
    success: bool
    metrics: Dict[str, float]
    duration_ms: float
    message: str


# ============ 核心算法实现 ============

class FBPReconstructor:
    """
    滤波反投影 (Filtered Back Projection) 重建器
    
    数学原理:
    --------
    FBP 基于傅里叶切片定理 (Fourier Slice Theorem):
    - 投影的 1D 傅里叶变换等于原图像 2D 傅里叶变换的一个径向切片
    
    算法步骤:
    1. 对每个角度的投影进行 1D FFT
    2. 应用斜坡滤波器 |ω| (可选加窗函数)
    3. 进行 1D IFFT 得到滤波后的投影
    4. 反投影：将滤波后的投影沿原射线路径累加
    
    公式:
    -----
    f(x,y) = ∫[0,π] ∫[-∞,∞] P(θ,t) * h(t - x·cosθ - y·sinθ) dt dθ
    
    其中:
    - P(θ,t) 是角度θ下的投影
    - h 是斜坡滤波器的逆傅里叶变换
    - 积分路径 t = x·cosθ + y·sinθ
    """
    
    def __init__(self, filter_type: str = "ram_lak"):
        self.filter_type = filter_type
    
    def reconstruct(self, sinogram: np.ndarray, 
                    num_angles: Optional[int] = None) -> np.ndarray:
        """
        执行 FBP 重建
        
        参数:
            sinogram: 正弦图数据，形状为 (num_angles, num_detectors)
            num_angles: 角度数量 (可选)
        
        返回:
            重建的图像数组
        """
        if sinogram.ndim != 2:
            raise ValueError("正弦图必须是 2D 数组")
        
        num_angles, num_detectors = sinogram.shape
        
        # 重建图像尺寸
        img_size = num_detectors
        
        # 1. 创建滤波器
        filter_kernel = self._create_filter(num_detectors)
        
        # 2. 初始化重建图像
        image = np.zeros((img_size, img_size), dtype=np.float64)
        
        # 3. 对每个角度进行滤波和反投影
        angles = np.linspace(0, np.pi, num_angles, endpoint=False)
        
        for i, theta in enumerate(angles):
            projection = sinogram[i, :]
            
            # 3.1 FFT
            proj_fft = fft(projection)
            
            # 3.2 应用滤波器
            filtered_fft = proj_fft * filter_kernel
            
            # 3.3 IFFT
            filtered_proj = np.real(ifft(filtered_fft))
            
            # 3.4 反投影
            self._backproject(image, filtered_proj, theta)
        
        # 4. 归一化
        image *= np.pi / num_angles
        
        return image
    
    def _create_filter(self, n: int) -> np.ndarray:
        """
        创建频域滤波器
        
        滤波器类型决定了重建图像的频率响应特性:
        - Ram-Lak: 标准斜坡滤波器 |f|，高频增强但噪声敏感
        - Shepp-Logan: 斜坡滤波器 × sinc 函数，抑制高频噪声
        - Cosine: 斜坡滤波器 × cos 函数
        - Hamming/Hann: 斜坡滤波器 × 汉明/汉宁窗
        """
        freq = fftfreq(n)
        abs_freq = np.abs(freq)
        
        # 斜坡滤波器 |f|
        filter_kernel = 2 * abs_freq
        
        # 应用窗函数
        if self.filter_type == "shepp_logan":
            # Shepp-Logan 窗：sinc(f/2)
            mask = abs_freq > 0
            filter_kernel[mask] *= np.sin(np.pi * abs_freq[mask] / 2) / (np.pi * abs_freq[mask] / 2)
            filter_kernel[~mask] = 2 / np.pi  # 极限值
        elif self.filter_type == "cosine":
            filter_kernel *= np.cos(np.pi * abs_freq / 2)
        elif self.filter_type == "hamming":
            filter_kernel *= 0.54 + 0.46 * np.cos(np.pi * abs_freq)
        elif self.filter_type == "hann":
            filter_kernel *= 0.5 + 0.5 * np.cos(np.pi * abs_freq)
        
        return filter_kernel
    
    def _backproject(self, image: np.ndarray, projection: np.ndarray, theta: float) -> None:
        """
        反投影：将滤波后的投影累加到图像空间
        
        对于图像中的每个点 (x,y)，计算其在探测器上的位置 t，
        然后将该位置的投影值累加到图像中
        """
        img_size = image.shape[0]
        num_detectors = len(projection)
        
        # 探测器间距
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        # 创建坐标网格
        x = np.arange(img_size) - img_size / 2
        y = np.arange(img_size) - img_size / 2
        xx, yy = np.meshgrid(x, y, indexing='ij')
        
        # 计算每个点在探测器上的位置
        t = xx * cos_t + yy * sin_t
        
        # 转换为探测器索引
        det_idx = (t / detector_spacing + num_detectors / 2).astype(int)
        
        # 边界处理
        det_idx = np.clip(det_idx, 0, num_detectors - 1)
        
        # 累加投影值
        image += projection[det_idx]


class ARTReconstructor:
    """
    代数重建技术 (Algebraic Reconstruction Technique)
    
    数学原理:
    --------
    将 CT 重建问题转化为线性方程组: Ax = b
    
    其中:
    - A 是系统矩阵 (投影矩阵)，A_ij 表示第 j 个像素对第 i 个探测器读数的贡献
    - x 是待重建的图像 (向量形式)
    - b 是投影数据
    
    ART 通过迭代方式逐个方程求解:
    x^(k+1) = x^(k) + λ * (b_i - a_i·x^(k)) / ||a_i||² * a_i
    
    其中:
    - λ 是松弛因子 (0 < λ < 2)，控制收敛速度
    - a_i 是系统矩阵的第 i 行
    - b_i 是第 i 个测量值
    
    特点:
    - 适合稀疏投影数据
    - 可以加入约束 (如非负性)
    - 收敛速度较慢
    """
    
    def __init__(self, num_iterations: int = 10, relaxation: float = 0.1):
        self.num_iterations = num_iterations
        self.relaxation = relaxation
    
    def reconstruct(self, sinogram: np.ndarray) -> np.ndarray:
        """执行 ART 重建"""
        num_angles, num_detectors = sinogram.shape
        img_size = num_detectors
        
        # 初始化为零
        image = np.zeros((img_size, img_size), dtype=np.float64)
        
        # 展平正弦图
        projections = sinogram.flatten()
        
        # 计算所有 (角度，探测器) 组合
        angles = np.linspace(0, np.pi, num_angles, endpoint=False)
        
        for iteration in range(self.num_iterations):
            # 遍历所有投影
            for angle_idx, theta in enumerate(angles):
                for det_idx in range(num_detectors):
                    proj_idx = angle_idx * num_detectors + det_idx
                    measured = projections[proj_idx]
                    
                    # 计算当前估计的投影
                    estimated = self._forward_project(image, theta, det_idx, num_detectors)
                    
                    # 计算误差
                    error = measured - estimated
                    
                    # 更新图像
                    if abs(error) > 1e-6:
                        self._update_image(image, theta, det_idx, error, num_detectors)
            
            # 非负约束
            image = np.maximum(image, 0)
        
        return image
    
    def _forward_project(self, image: np.ndarray, theta: float, 
                         det_idx: int, num_detectors: int) -> float:
        """前向投影：计算当前图像在指定角度的投影值"""
        img_size = image.shape[0]
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        t = (det_idx - num_detectors / 2) * detector_spacing
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        # 射线追踪
        num_samples = img_size * 2
        sample_spacing = np.sqrt(2) * img_size / num_samples
        
        total = 0.0
        for s in range(num_samples):
            x = t * cos_t - (s - num_samples/2) * sample_spacing * sin_t
            y = t * sin_t + (s - num_samples/2) * sample_spacing * cos_t
            
            # 双线性插值
            value = self._bilinear_interpolate(image, x, y)
            total += value
        
        return total * sample_spacing
    
    def _update_image(self, image: np.ndarray, theta: float,
                      det_idx: int, delta: float, num_detectors: int) -> None:
        """沿射线更新图像"""
        img_size = image.shape[0]
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        t = (det_idx - num_detectors / 2) * detector_spacing
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        num_samples = img_size * 2
        sample_spacing = np.sqrt(2) * img_size / num_samples
        
        for s in range(num_samples):
            x = t * cos_t - (s - num_samples/2) * sample_spacing * sin_t
            y = t * sin_t + (s - num_samples/2) * sample_spacing * cos_t
            
            ix = int(x + img_size / 2)
            iy = int(y + img_size / 2)
            
            if 0 <= ix < img_size and 0 <= iy < img_size:
                image[ix, iy] += delta / num_samples * self.relaxation
    
    def _bilinear_interpolate(self, image: np.ndarray, x: float, y: float) -> float:
        """双线性插值"""
        img_size = image.shape[0]
        cx = x + img_size / 2
        cy = y + img_size / 2
        
        x0, y0 = int(np.floor(cx)), int(np.floor(cy))
        x1, y1 = x0 + 1, y0 + 1
        
        if x0 < 0 or x1 >= img_size or y0 < 0 or y1 >= img_size:
            return 0.0
        
        wx, wy = cx - x0, cy - y0
        
        v00 = image[x0, y0] if 0 <= x0 < img_size and 0 <= y0 < img_size else 0
        v01 = image[x0, y1] if 0 <= x0 < img_size and 0 <= y1 < img_size else 0
        v10 = image[x1, y0] if 0 <= x1 < img_size and 0 <= y0 < img_size else 0
        v11 = image[x1, y1] if 0 <= x1 < img_size and 0 <= y1 < img_size else 0
        
        v0 = v00 * (1 - wx) + v10 * wx
        v1 = v01 * (1 - wx) + v11 * wx
        
        return v0 * (1 - wy) + v1 * wy


class OSEMReconstructor:
    """
    有序子集期望最大化 (Ordered Subset Expectation Maximization)
    
    数学原理:
    --------
    OSEM 是 MLEM (Maximum Likelihood Expectation Maximization) 的加速版本
    
    MLEM 更新公式:
    x_j^(k+1) = x_j^(k) / Σ_i a_ij * Σ_i a_ij * (b_i / Σ_l a_il * x_l^(k))
    
    OSEM 将投影数据分成多个子集，每个子集进行一次 MLEM 更新:
    - 加速收敛 (比 MLEM 快 N 倍，N 为子集数)
    - 保持 MLEM 的统计特性
    
    特点:
    - 适合低剂量 CT (泊松噪声模型)
    - 可以建模系统物理特性
    - 计算量较大
    """
    
    def __init__(self, num_iterations: int = 10, num_subsets: int = 4):
        self.num_iterations = num_iterations
        self.num_subsets = num_subsets
    
    def reconstruct(self, sinogram: np.ndarray) -> np.ndarray:
        """执行 OSEM 重建"""
        num_angles, num_detectors = sinogram.shape
        img_size = num_detectors
        
        # 初始化为小的正值
        image = np.ones((img_size, img_size), dtype=np.float64) * 0.001
        
        # 子集大小
        subset_size = max(1, num_angles // self.num_subsets)
        
        for iteration in range(self.num_iterations):
            # 遍历所有子集
            for subset_idx in range(self.num_subsets):
                start_angle = subset_idx * subset_size
                end_angle = min(start_angle + subset_size, num_angles)
                
                # MLEM 更新
                self._mlem_update(image, sinogram, start_angle, end_angle, num_detectors)
            
            # 非负约束
            image = np.maximum(image, 0)
        
        return image
    
    def _mlem_update(self, image: np.ndarray, sinogram: np.ndarray,
                     start_angle: int, end_angle: int, num_detectors: int) -> None:
        """MLEM 更新"""
        num_angles = end_angle - start_angle
        if num_angles <= 0:
            return
        
        img_size = image.shape[0]
        angles = np.linspace(0, np.pi, sinogram.shape[0], endpoint=False)
        
        # 计算灵敏度图
        sensitivity = np.zeros_like(image)
        for angle_idx in range(start_angle, end_angle):
            theta = angles[angle_idx]
            for det_idx in range(num_detectors):
                self._add_ray_weights(sensitivity, theta, det_idx, num_detectors)
        
        # 更新图像
        new_image = np.zeros_like(image)
        
        for angle_idx in range(start_angle, end_angle):
            theta = angles[angle_idx]
            projection = sinogram[angle_idx, :]
            
            for det_idx in range(num_detectors):
                if projection[det_idx] <= 0:
                    continue
                
                # 估计投影
                estimated = self._forward_project(image, theta, det_idx, num_detectors)
                
                if estimated > 0:
                    ratio = projection[det_idx] / estimated
                    self._add_weighted_backprojection(new_image, theta, det_idx, ratio, num_detectors)
        
        # 应用更新
        sensitivity = np.maximum(sensitivity, 1e-10)
        image *= new_image / sensitivity / num_angles
    
    def _add_ray_weights(self, image: np.ndarray, theta: float,
                         det_idx: int, num_detectors: int) -> None:
        """添加射线权重到灵敏度图"""
        img_size = image.shape[0]
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        t = (det_idx - num_detectors / 2) * detector_spacing
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        num_samples = img_size * 2
        sample_spacing = np.sqrt(2) * img_size / num_samples
        
        for s in range(num_samples):
            x = t * cos_t - (s - num_samples/2) * sample_spacing * sin_t
            y = t * sin_t + (s - num_samples/2) * sample_spacing * cos_t
            
            ix = int(x + img_size / 2)
            iy = int(y + img_size / 2)
            
            if 0 <= ix < img_size and 0 <= iy < img_size:
                image[ix, iy] += 1
    
    def _add_weighted_backprojection(self, image: np.ndarray, theta: float,
                                      det_idx: int, weight: float, num_detectors: int) -> None:
        """加权反投影"""
        img_size = image.shape[0]
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        t = (det_idx - num_detectors / 2) * detector_spacing
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        num_samples = img_size * 2
        
        for s in range(num_samples):
            x = t * cos_t - (s - num_samples/2) * np.sqrt(2) * img_size / num_samples * sin_t
            y = t * sin_t + (s - num_samples/2) * np.sqrt(2) * img_size / num_samples * cos_t
            
            ix = int(x + img_size / 2)
            iy = int(y + img_size / 2)
            
            if 0 <= ix < img_size and 0 <= iy < img_size:
                image[ix, iy] += weight / num_samples
    
    def _forward_project(self, image: np.ndarray, theta: float,
                         det_idx: int, num_detectors: int) -> float:
        """前向投影"""
        # 简化实现，与 ART 相同
        img_size = image.shape[0]
        detector_spacing = 2 * np.sqrt(2) * img_size / num_detectors
        
        t = (det_idx - num_detectors / 2) * detector_spacing
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        num_samples = img_size * 2
        sample_spacing = np.sqrt(2) * img_size / num_samples
        
        total = 0.0
        for s in range(num_samples):
            x = t * cos_t - (s - num_samples/2) * sample_spacing * sin_t
            y = t * sin_t + (s - num_samples/2) * sample_spacing * cos_t
            
            ix, iy = int(x + img_size/2), int(y + img_size/2)
            if 0 <= ix < img_size and 0 <= iy < img_size:
                total += image[ix, iy]
        
        return total * sample_spacing


# ============ 识别算法 ============

class Segmenter:
    """图像分割器"""
    
    @staticmethod
    def threshold(image: np.ndarray, method: str = "otsu") -> np.ndarray:
        """
        阈值分割
        
        参数:
            image: 输入图像
            method: 阈值方法 ("otsu", "fixed")
        
        返回:
            二值掩码
        """
        if SCIPY_AVAILABLE:
            if method == "otsu":
                threshold = filters.threshold_otsu(image)
                return (image > threshold).astype(int)
        else:
            # 简化 Otsu 实现
            threshold = Segmenter._simple_otsu(image)
            return (image > threshold).astype(int)
    
    @staticmethod
    def _simple_otsu(image: np.ndarray) -> float:
        """简化版 Otsu 阈值计算"""
        hist, bins = np.histogram(image.flatten(), bins=256)
        hist = hist.astype(float)
        
        total = np.sum(hist)
        sum_total = np.sum(np.arange(256) * hist)
        
        sum_b = 0
        w_b = 0
        max_variance = 0
        threshold = 0
        
        for i in range(256):
            w_b += hist[i]
            if w_b == 0:
                continue
            
            w_f = total - w_b
            if w_f == 0:
                break
            
            sum_b += i * hist[i]
            m_b = sum_b / w_b
            m_f = (sum_total - sum_b) / w_f
            
            variance = w_b * w_f * (m_b - m_f) ** 2
            
            if variance > max_variance:
                max_variance = variance
                threshold = i
        
        return threshold
    
    @staticmethod
    def region_growing(image: np.ndarray, seed: Tuple[int, int], 
                       threshold: float = 50.0) -> np.ndarray:
        """
        区域生长分割
        
        参数:
            image: 输入图像
            seed: 种子点坐标
            threshold: 生长阈值
        
        返回:
            分割掩码
        """
        mask = np.zeros_like(image, dtype=int)
        seed_val = image[seed]
        
        # 使用队列进行生长
        queue = [seed]
        visited = set()
        
        while queue:
            x, y = queue.pop(0)
            
            if (x, y) in visited:
                continue
            if x < 0 or x >= image.shape[0] or y < 0 or y >= image.shape[1]:
                continue
            if abs(float(image[x, y]) - seed_val) > threshold:
                continue
            
            visited.add((x, y))
            mask[x, y] = 1
            
            # 4 邻域
            queue.extend([(x+1, y), (x-1, y), (x, y+1), (x, y-1)])
        
        return mask
    
    @staticmethod
    def watershed(image: np.ndarray) -> np.ndarray:
        """分水岭分割"""
        if SCIPY_AVAILABLE:
            from skimage.segmentation import watershed
            from scipy import ndimage
            
            # 计算梯度
            gradient = filters.sobel(image)
            
            # 标记
            markers = ndimage.label(image > filters.threshold_otsu(image))[0]
            
            # 分水岭
            labels = watershed(gradient, markers=markers)
            
            return (labels > 0).astype(int)
        else:
            # 回退到阈值分割
            return Segmenter.threshold(image)


# ============ 评估指标 ============

class MetricsCalculator:
    """评估指标计算器"""
    
    @staticmethod
    def dice(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算 Dice 系数 (Sørensen-Dice 系数)
        
        Dice = 2 * |A ∩ B| / (|A| + |B|)
        
        范围：[0, 1]，1 表示完全重叠
        """
        intersection = np.sum(prediction * ground_truth)
        sum_pred = np.sum(prediction)
        sum_gt = np.sum(ground_truth)
        
        if sum_pred + sum_gt == 0:
            return 1.0
        
        return 2.0 * intersection / (sum_pred + sum_gt)
    
    @staticmethod
    def iou(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算 IoU (交并比，Jaccard 指数)
        
        IoU = |A ∩ B| / |A ∪ B|
        
        范围：[0, 1]，1 表示完全重叠
        """
        intersection = np.sum(prediction * ground_truth)
        union = np.sum(np.maximum(prediction, ground_truth))
        
        if union == 0:
            return 1.0
        
        return float(intersection) / union
    
    @staticmethod
    def accuracy(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算准确率
        
        Accuracy = (TP + TN) / (TP + TN + FP + FN)
        """
        return float(np.mean(prediction == ground_truth))
    
    @staticmethod
    def precision(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算精确率
        
        Precision = TP / (TP + FP)
        """
        tp = np.sum((prediction == 1) & (ground_truth == 1))
        fp = np.sum((prediction == 1) & (ground_truth == 0))
        
        if tp + fp == 0:
            return 0.0
        
        return float(tp) / (tp + fp)
    
    @staticmethod
    def recall(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算召回率 (灵敏度)
        
        Recall = TP / (TP + FN)
        """
        tp = np.sum((prediction == 1) & (ground_truth == 1))
        fn = np.sum((prediction == 0) & (ground_truth == 1))
        
        if tp + fn == 0:
            return 0.0
        
        return float(tp) / (tp + fn)
    
    @staticmethod
    def hausdorff_distance(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
        """
        计算 Hausdorff 距离
        
        衡量两个集合边界的最大距离
        """
        if SCIPY_AVAILABLE:
            from scipy.spatial.distance import directed_hausdorff
            
            # 提取边界点
            pred_coords = np.argwhere(prediction > 0)
            gt_coords = np.argwhere(ground_truth > 0)
            
            if len(pred_coords) == 0 or len(gt_coords) == 0:
                return float('inf')
            
            d1 = directed_hausdorff(pred_coords, gt_coords)[0]
            d2 = directed_hausdorff(gt_coords, pred_coords)[0]
            
            return max(d1, d2)
        else:
            return 0.0
    
    @staticmethod
    def calculate_all(prediction: np.ndarray, ground_truth: np.ndarray,
                      metrics: List[str] = None) -> Dict[str, float]:
        """计算所有指定指标"""
        if metrics is None:
            metrics = ["dice", "iou", "accuracy", "precision", "recall"]
        
        results = {}
        
        for metric in metrics:
            if metric == "dice":
                results["dice"] = MetricsCalculator.dice(prediction, ground_truth)
            elif metric == "iou":
                results["iou"] = MetricsCalculator.iou(prediction, ground_truth)
            elif metric == "accuracy":
                results["accuracy"] = MetricsCalculator.accuracy(prediction, ground_truth)
            elif metric == "precision":
                results["precision"] = MetricsCalculator.precision(prediction, ground_truth)
            elif metric == "recall":
                results["recall"] = MetricsCalculator.recall(prediction, ground_truth)
            elif metric == "f1":
                p = MetricsCalculator.precision(prediction, ground_truth)
                r = MetricsCalculator.recall(prediction, ground_truth)
                results["f1"] = 2 * p * r / (p + r) if (p + r) > 0 else 0.0
            elif metric == "hausdorff":
                results["hausdorff"] = MetricsCalculator.hausdorff_distance(prediction, ground_truth)
        
        return results


# ============ API 服务 ============

class AlgorithmService:
    """算法服务类"""
    
    def __init__(self):
        self.reconstructors = {
            "fbp": FBPReconstructor,
            "art": ARTReconstructor,
            "osem": OSEMReconstructor,
        }
        self.segmenter = Segmenter()
    
    def reconstruct(self, algorithm: str, sinogram: List[List[float]], 
                    parameters: Dict[str, Any]) -> Dict[str, Any]:
        """执行重建"""
        start_time = time.time()
        
        # 转换为 numpy 数组
        sinogram_np = np.array(sinogram, dtype=np.float64)
        
        # 获取重建器
        reconstructor_class = self.reconstructors.get(algorithm, FBPReconstructor)
        
        # 解析参数
        filter_type = parameters.get("filter_type", "ram_lak")
        num_iterations = parameters.get("iterations", 10)
        relaxation = parameters.get("relaxation", 0.1)
        
        # 创建重建器
        if algorithm == "fbp":
            reconstructor = reconstructor_class(filter_type)
            slices = [reconstructor.reconstruct(sinogram_np)]
        elif algorithm == "art":
            reconstructor = reconstructor_class(num_iterations, relaxation)
            slices = [reconstructor.reconstruct(sinogram_np)]
        elif algorithm == "osem":
            num_subsets = parameters.get("subsets", 4)
            reconstructor = reconstructor_class(num_iterations, num_subsets)
            slices = [reconstructor.reconstruct(sinogram_np)]
        else:
            # 默认 FBP
            reconstructor = FBPReconstructor(filter_type)
            slices = [reconstructor.reconstruct(sinogram_np)]
        
        duration_ms = (time.time() - start_time) * 1000
        
        return {
            "success": True,
            "algorithm": algorithm,
            "slices": [s.tolist() for s in slices],
            "volume": None,
            "duration_ms": duration_ms,
            "message": f"重建完成，算法：{algorithm}"
        }
    
    def recognize(self, model_type: str, image_data: List[List[float]],
                  model_path: Optional[str] = None) -> Dict[str, Any]:
        """执行识别"""
        start_time = time.time()
        
        # 转换为 numpy 数组
        image_np = np.array(image_data, dtype=np.float64)
        
        # 执行分割
        if model_type in ["threshold", "otsu"]:
            mask = self.segmenter.threshold(image_np)
        elif model_type == "region_growing":
            seed = (image_np.shape[0] // 2, image_np.shape[1] // 2)
            mask = self.segmenter.region_growing(image_np, seed)
        else:
            # 默认阈值分割
            mask = self.segmenter.threshold(image_np)
        
        # 提取检测结果
        detections = []
        if SCIPY_AVAILABLE:
            labels = measure.label(mask)
            for region in measure.regionprops(labels):
                detections.append({
                    "centroid": region.centroid,
                    "area": region.area,
                    "bbox": region.bbox
                })
        
        duration_ms = (time.time() - start_time) * 1000
        
        return {
            "success": True,
            "model_type": model_type,
            "detections": detections,
            "mask": mask.tolist(),
            "duration_ms": duration_ms,
            "message": f"识别完成，模型：{model_type}"
        }
    
    def evaluate(self, prediction: List[List[float]], ground_truth: List[List[float]],
                 metrics: List[str] = None) -> Dict[str, Any]:
        """执行评估"""
        start_time = time.time()
        
        # 转换为 numpy 数组
        pred_np = np.array(prediction, dtype=np.float64)
        gt_np = np.array(ground_truth, dtype=np.float64)
        
        # 二值化
        pred_np = (pred_np > 0.5).astype(int)
        gt_np = (gt_np > 0.5).astype(int)
        
        # 计算指标
        results = MetricsCalculator.calculate_all(pred_np, gt_np, metrics)
        
        duration_ms = (time.time() - start_time) * 1000
        
        return {
            "success": True,
            "metrics": results,
            "duration_ms": duration_ms,
            "message": f"评估完成，指标：{list(results.keys())}"
        }


# ============ FastAPI 应用 ============

def create_app() -> FastAPI:
    """创建 FastAPI 应用"""
    app = FastAPI(
        title="CT 扫描模拟与算法验证系统",
        description="提供 CT 重建算法和物体识别算法的 HTTP API 接口",
        version="1.0.0"
    )
    
    service = AlgorithmService()
    
    @app.get("/api/v1/health")
    async def health_check():
        """健康检查"""
        return {
            "status": "healthy",
            "timestamp": time.time(),
            "scipy_available": SCIPY_AVAILABLE,
            "fastapi_available": FASTAPI_AVAILABLE
        }
    
    @app.post("/api/v1/reconstruct", response_model=ReconstructResponse)
    async def reconstruct(request: ReconstructRequest):
        """CT 重建"""
        try:
            result = service.reconstruct(
                request.algorithm,
                request.projection_data,
                request.parameters
            )
            
            return ReconstructResponse(
                request_id=request.request_id or str(time.time()),
                **result
            )
        except Exception as e:
            logger.error(f"重建失败：{e}")
            raise HTTPException(status_code=500, detail=str(e))
    
    @app.post("/api/v1/recognize", response_model=RecognizeResponse)
    async def recognize(request: RecognizeRequest):
        """物体识别"""
        try:
            result = service.recognize(
                request.model_type,
                request.image_data,
                request.model_path
            )
            
            return RecognizeResponse(
                request_id=request.request_id or str(time.time()),
                **result
            )
        except Exception as e:
            logger.error(f"识别失败：{e}")
            raise HTTPException(status_code=500, detail=str(e))
    
    @app.post("/api/v1/evaluate", response_model=EvaluateResponse)
    async def evaluate(request: EvaluateRequest):
        """算法评估"""
        try:
            result = service.evaluate(
                request.prediction,
                request.ground_truth,
                request.metrics
            )
            
            return EvaluateResponse(
                request_id=request.request_id or str(time.time()),
                **result
            )
        except Exception as e:
            logger.error(f"评估失败：{e}")
            raise HTTPException(status_code=500, detail=str(e))
    
    @app.post("/api/v1/sinogram")
    async def generate_sinogram(volume_data: List[List[List[float]]], 
                                scan_params: Dict[str, Any]):
        """生成正弦图"""
        # TODO: 实现正弦图生成
        return {"message": "功能开发中"}
    
    return app


# ============ 简易 HTTP 服务器 (无 FastAPI 时) ============

def run_simple_server(host: str = "localhost", port: int = 8000):
    """运行简易 HTTP 服务器"""
    import http.server
    import socketserver
    from urllib.parse import urlparse, parse_qs
    
    service = AlgorithmService()
    
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            parsed = urlparse(self.path)
            
            if parsed.path == "/api/v1/health":
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                response = json.dumps({
                    "status": "healthy",
                    "timestamp": time.time()
                })
                self.wfile.write(response.encode())
            else:
                self.send_response(404)
                self.end_headers()
        
        def do_POST(self):
            parsed = urlparse(self.path)
            content_length = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(content_length).decode()
            
            try:
                data = json.loads(body)
            except json.JSONDecodeError:
                self.send_response(400)
                self.end_headers()
                return
            
            if parsed.path == "/api/v1/reconstruct":
                result = service.reconstruct(
                    data.get("algorithm", "fbp"),
                    data.get("projection_data", []),
                    data.get("parameters", {})
                )
                self._send_json_response(result)
            
            elif parsed.path == "/api/v1/recognize":
                result = service.recognize(
                    data.get("model_type", "threshold"),
                    data.get("image_data", []),
                    data.get("model_path")
                )
                self._send_json_response(result)
            
            elif parsed.path == "/api/v1/evaluate":
                result = service.evaluate(
                    data.get("prediction", []),
                    data.get("ground_truth", []),
                    data.get("metrics")
                )
                self._send_json_response(result)
            
            else:
                self.send_response(404)
                self.end_headers()
        
        def _send_json_response(self, data: Dict):
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(data).encode())
        
        def log_message(self, format, *args):
            logger.info(f"{self.address_string()} - {format % args}")
    
    with socketserver.TCPServer((host, port), Handler) as httpd:
        logger.info(f"简易服务器运行在 http://{host}:{port}")
        httpd.serve_forever()


# ============ 主函数 ============

def main():
    """主函数"""
    import argparse
    
    parser = argparse.ArgumentParser(description="CT 算法服务")
    parser.add_argument("--host", default="localhost", help="主机地址")
    parser.add_argument("--port", type=int, default=8000, help="端口号")
    parser.add_argument("--simple", action="store_true", help="使用简易服务器")
    
    args = parser.parse_args()
    
    if FASTAPI_AVAILABLE and not args.simple:
        app = create_app()
        logger.info(f"FastAPI 服务器运行在 http://{args.host}:{args.port}")
        uvicorn.run(app, host=args.host, port=args.port)
    else:
        if not FASTAPI_AVAILABLE:
            logger.info("FastAPI 未安装，使用简易服务器")
        run_simple_server(args.host, args.port)


if __name__ == "__main__":
    main()
