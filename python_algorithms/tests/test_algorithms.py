#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
CT 算法模块测试
"""

import numpy as np
import sys
import os

# 添加父目录到路径
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from algorithm_service import (
    FBPReconstructor, ARTReconstructor, OSEMReconstructor,
    Segmenter, MetricsCalculator, AlgorithmService
)


def create_test_sinogram(num_angles: int = 180, num_detectors: int = 256) -> np.ndarray:
    """创建测试正弦图 (Shepp-Logan 体模的简化版)"""
    sinogram = np.zeros((num_angles, num_detectors))
    
    angles = np.linspace(0, np.pi, num_angles, endpoint=False)
    
    for i, theta in enumerate(angles):
        # 模拟简单椭圆的投影
        t = np.linspace(-np.sqrt(2), np.sqrt(2), num_detectors)
        
        # 椭圆投影
        a, b = 0.5, 0.3  # 椭圆半轴
        cos_t = np.cos(theta)
        sin_t = np.sin(theta)
        
        # 简化投影模型
        for j, detector_t in enumerate(t):
            # 计算射线与椭圆的交点
            val = 0.0
            for _ in range(100):  # 射线追踪采样
                s = (_ - 50) * 0.02
                x = detector_t * cos_t - s * sin_t
                y = detector_t * sin_t + s * cos_t

                if (x/a)**2 + (y/b)**2 <= 1:
                    val += 0.1

            sinogram[i, j] = val
    
    return sinogram


def test_fbp():
    """测试 FBP 重建"""
    print("=" * 50)
    print("测试 FBP 重建算法")
    print("=" * 50)
    
    sinogram = create_test_sinogram()
    print(f"输入正弦图形状：{sinogram.shape}")
    
    reconstructor = FBPReconstructor(filter_type="ram_lak")
    image = reconstructor.reconstruct(sinogram)
    
    print(f"输出图像形状：{image.shape}")
    print(f"图像值范围：[{image.min():.4f}, {image.max():.4f}]")
    print(f"图像均值：{image.mean():.4f}")
    print("FBP 测试通过 ✓\n")
    
    return image


def test_art():
    """测试 ART 重建"""
    print("=" * 50)
    print("测试 ART 重建算法")
    print("=" * 50)
    
    sinogram = create_test_sinogram(num_angles=30, num_detectors=64)
    print(f"输入正弦图形状：{sinogram.shape}")
    
    reconstructor = ARTReconstructor(num_iterations=5, relaxation=0.1)
    image = reconstructor.reconstruct(sinogram)
    
    print(f"输出图像形状：{image.shape}")
    print(f"图像值范围：[{image.min():.4f}, {image.max():.4f}]")
    print("ART 测试通过 ✓\n")
    
    return image


def test_osem():
    """测试 OSEM 重建"""
    print("=" * 50)
    print("测试 OSEM 重建算法")
    print("=" * 50)
    
    sinogram = create_test_sinogram(num_angles=60, num_detectors=64)
    print(f"输入正弦图形状：{sinogram.shape}")
    
    reconstructor = OSEMReconstructor(num_iterations=3, num_subsets=4)
    image = reconstructor.reconstruct(sinogram)
    
    print(f"输出图像形状：{image.shape}")
    print(f"图像值范围：[{image.min():.4f}, {image.max():.4f}]")
    print("OSEM 测试通过 ✓\n")
    
    return image


def test_segmentation():
    """测试分割算法"""
    print("=" * 50)
    print("测试图像分割算法")
    print("=" * 50)
    
    # 创建测试图像
    image = np.zeros((128, 128))

    # 添加圆形区域
    y, x = np.ogrid[:128, :128]
    mask = (x - 64)**2 + (y - 64)**2 <= 30**2
    image[mask] = 1.0
    
    # 添加噪声
    image += np.random.normal(0, 0.1, image.shape)
    image = np.clip(image, 0, 1)
    
    # 阈值分割
    seg_mask = Segmenter.threshold(image, method="otsu")
    dice = MetricsCalculator.dice(seg_mask, mask.astype(int))
    
    print(f"阈值分割 Dice 系数：{dice:.4f}")
    
    # 区域生长
    seed = (64, 64)
    region_mask = Segmenter.region_growing(image, seed, threshold=0.3)
    dice_region = MetricsCalculator.dice(region_mask, mask.astype(int))
    
    print(f"区域生长 Dice 系数：{dice_region:.4f}")
    print("分割测试通过 ✓\n")


def test_metrics():
    """测试评估指标"""
    print("=" * 50)
    print("测试评估指标计算")
    print("=" * 50)
    
    # 创建测试数据
    pred = np.zeros((100, 100))
    gt = np.zeros((100, 100))
    
    # 部分重叠的区域
    pred[40:60, 40:60] = 1
    gt[50:70, 50:70] = 1
    
    metrics = MetricsCalculator.calculate_all(pred, gt)
    
    print(f"Dice 系数：{metrics['dice']:.4f}")
    print(f"IoU: {metrics['iou']:.4f}")
    print(f"准确率：{metrics['accuracy']:.4f}")
    print(f"精确率：{metrics['precision']:.4f}")
    print(f"召回率：{metrics['recall']:.4f}")
    print("指标测试通过 ✓\n")


def test_full_service():
    """测试完整服务"""
    print("=" * 50)
    print("测试完整算法服务")
    print("=" * 50)
    
    service = AlgorithmService()
    
    # 测试重建
    sinogram = create_test_sinogram(num_angles=90, num_detectors=128).tolist()
    
    result = service.reconstruct("fbp", sinogram, {"filter_type": "ram_lak"})
    print(f"重建结果：{result['message']}")
    print(f"重建耗时：{result['duration_ms']:.2f}ms")
    
    # 测试识别
    image = [[1.0 if (i-64)**2 + (j-64)**2 < 400 else 0.0 for j in range(128)] for i in range(128)]
    
    result = service.recognize("threshold", image)
    print(f"识别结果：{result['message']}")
    print(f"检测数量：{len(result['detections'])}")
    
    # 测试评估
    prediction = [[1.0 if (i-64)**2 + (j-64)**2 < 400 else 0.0 for j in range(128)] for i in range(128)]
    ground_truth = [[1.0 if (i-60)**2 + (j-60)**2 < 361 else 0.0 for j in range(128)] for i in range(128)]
    
    result = service.evaluate(prediction, ground_truth)
    print(f"评估结果：{result['metrics']}")
    
    print("完整服务测试通过 ✓\n")


def main():
    """运行所有测试"""
    print("\n" + "=" * 60)
    print("CT 扫描模拟与算法验证系统 - 算法模块测试")
    print("=" * 60 + "\n")
    
    try:
        test_fbp()
        test_art()
        test_osem()
        test_segmentation()
        test_metrics()
        test_full_service()
        
        print("=" * 60)
        print("所有测试通过！✓")
        print("=" * 60)
        
    except Exception as e:
        print(f"测试失败：{e}")
        import traceback
        traceback.print_exc()
        return 1
    
    return 0


if __name__ == "__main__":
    sys.exit(main())
