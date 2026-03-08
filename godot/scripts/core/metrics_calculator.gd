extends Node
## 量化指标计算器 - 科研级图像质量评估
## Metrics Calculator - Research-grade image quality assessment
##
## 支持的指标：
## - MSE (Mean Squared Error)
## - PSNR (Peak Signal-to-Noise Ratio)
## - SSIM (Structural Similarity Index)
## - MAE (Mean Absolute Error)
## - NCC (Normalized Cross Correlation)
##
## 数学原理：
## MSE = (1/n) * Σ(original[i] - reconstructed[i])²
## PSNR = 10 * log10(MAX² / MSE)
## SSIM = [(2μₓμᵧ + C₁)(2σₓᵧ + C₂)] / [(μₓ² + μᵧ² + C₁)(σₓ² + σᵧ² + C₂)]
##
## 复杂度分析：
## - MSE/MAE: O(n)
## - PSNR: O(n)
## - SSIM: O(n*w²) w 为窗口大小

class_name MetricsCalculatorService

# ============ 信号定义 ============
signal metrics_calculated(metrics: Dictionary)

# ============ 指标计算 ============
## 计算 MSE (均方误差)
## 公式：MSE = (1/n) * Σ(original - reconstructed)²
func calculate_mse(original: Array, reconstructed: Array) -> float:
	if original.size() != reconstructed.size():
		push_error("Array size mismatch")
		return -1.0
	
	var sum_sq_error = 0.0
	var n = 0
	
	for i in range(original.size()):
		for j in range(original[i].size()):
			var diff = original[i][j] - reconstructed[i][j]
			sum_sq_error += diff * diff
			n += 1
	
	if n == 0:
		return 0.0
	
	return sum_sq_error / n

## 计算 PSNR (峰值信噪比)
## 公式：PSNR = 10 * log10(MAX² / MSE)
## MAX 为信号最大可能值
func calculate_psnr(original: Array, reconstructed: Array, max_value: float = 1.0) -> float:
	var mse = calculate_mse(original, reconstructed)
	
	if mse == 0:
		return INF  # 完全相同
	
	if mse < 0:
		return -1.0  # 错误
	
	var psnr = 10 * log(max_value * max_value / mse) / log(10)
	return psnr

## 计算 SSIM (结构相似性指数)
## 使用滑动窗口方法
## 公式：SSIM = [(2μₓμᵧ + C₁)(2σₓᵧ + C₂)] / [(μₓ² + μᵧ² + C₁)(σₓ² + σᵧ² + C₂)]
func calculate_ssim(original: Array, reconstructed: Array, 
                    window_size: int = 11, 
                    k1: float = 0.01, 
                    k2: float = 0.03) -> float:
	if original.size() != reconstructed.size():
		return -1.0
	
	var size = original.size()
	if size == 0:
		return 1.0
	
	# 找到动态范围
	var min_val = INF
	var max_val = -INF
	for i in range(size):
		for j in range(original[i].size()):
			min_val = min(min_val, original[i][j], reconstructed[i][j])
			max_val = max(max_val, original[i][j], reconstructed[i][j])
	
	var L = max_val - min_val  # 动态范围
	var C1 = pow(k1 * L, 2)
	var C2 = pow(k2 * L, 2)
	
	var ssim_sum = 0.0
	var count = 0
	
	# 滑动窗口
	var half_window = window_size / 2
	
	for y in range(half_window, size - half_window):
		for x in range(half_window, size - half_window):
			var window_orig = _extract_window(original, x, y, window_size)
			var window_recon = _extract_window(reconstructed, x, y, window_size)
			
			var ssim_val = _calculate_ssim_window(window_orig, window_recon, C1, C2)
			ssim_sum += ssim_val
			count += 1
	
	if count == 0:
		return 1.0
	
	return ssim_sum / count

## 计算 MAE (平均绝对误差)
## 公式：MAE = (1/n) * Σ|original - reconstructed|
func calculate_mae(original: Array, reconstructed: Array) -> float:
	if original.size() != reconstructed.size():
		return -1.0
	
	var sum_abs_error = 0.0
	var n = 0
	
	for i in range(original.size()):
		for j in range(original[i].size()):
			var diff = abs(original[i][j] - reconstructed[i][j])
			sum_abs_error += diff
			n += 1
	
	if n == 0:
		return 0.0
	
	return sum_abs_error / n

## 计算 NCC (归一化互相关)
## 公式：NCC = Σ[(orig - μₒ)(recon - μᵣ)] / √[Σ(orig - μₒ)² × Σ(recon - μᵣ)²]
func calculate_ncc(original: Array, reconstructed: Array) -> float:
	if original.size() != reconstructed.size():
		return -1.0
	
	# 计算均值
	var mean_orig = _calculate_mean(original)
	var mean_recon = _calculate_mean(reconstructed)
	
	var numerator = 0.0
	var sum_sq_orig = 0.0
	var sum_sq_recon = 0.0
	
	for i in range(original.size()):
		for j in range(original[i].size()):
			var diff_orig = original[i][j] - mean_orig
			var diff_recon = reconstructed[i][j] - mean_recon
			
			numerator += diff_orig * diff_recon
			sum_sq_orig += diff_orig * diff_orig
			sum_sq_recon += diff_recon * diff_recon
	
	var denominator = sqrt(sum_sq_orig * sum_sq_recon)
	
	if denominator == 0:
		return 0.0
	
	return numerator / denominator

## 计算所有指标
func calculate_all_metrics(original: Array, reconstructed: Array) -> Dictionary:
	var metrics = {
		"mse": calculate_mse(original, reconstructed),
		"psnr": calculate_psnr(original, reconstructed),
		"ssim": calculate_ssim(original, reconstructed),
		"mae": calculate_mae(original, reconstructed),
		"ncc": calculate_ncc(original, reconstructed)
	}
	
	metrics_calculated.emit(metrics)
	return metrics

# ============ 识别评估指标 ============
## 计算 Dice 系数
## 公式：Dice = 2|A ∩ B| / (|A| + |B|)
func calculate_dice(prediction: Array, ground_truth: Array) -> float:
	var intersection = 0
	var sum_pred = 0
	var sum_gt = 0
	
	for i in range(prediction.size()):
		for j in range(prediction[i].size()):
			var p = 1.0 if prediction[i][j] > 0.5 else 0.0
			var g = 1.0 if ground_truth[i][j] > 0.5 else 0.0
			
			intersection += p * g
			sum_pred += p
			sum_gt += g
	
	if sum_pred + sum_gt == 0:
		return 1.0
	
	return 2.0 * intersection / (sum_pred + sum_gt)

## 计算 IoU (交并比)
## 公式：IoU = |A ∩ B| / |A ∪ B|
func calculate_iou(prediction: Array, ground_truth: Array) -> float:
	var intersection = 0
	var union = 0
	
	for i in range(prediction.size()):
		for j in range(prediction[i].size()):
			var p = 1.0 if prediction[i][j] > 0.5 else 0.0
			var g = 1.0 if ground_truth[i][j] > 0.5 else 0.0
			
			intersection += p * g
			union += max(p, g)
	
	if union == 0:
		return 1.0
	
	return float(intersection) / union

## 计算灵敏度 (Sensitivity/Recall)
## 公式：Sensitivity = TP / (TP + FN)
func calculate_sensitivity(prediction: Array, ground_truth: Array) -> float:
	var tp = 0
	var fn = 0
	
	for i in range(prediction.size()):
		for j in range(prediction[i].size()):
			var p = 1.0 if prediction[i][j] > 0.5 else 0.0
			var g = 1.0 if ground_truth[i][j] > 0.5 else 0.0
			
			if p == 1 and g == 1:
				tp += 1
			elif p == 0 and g == 1:
				fn += 1
	
	if tp + fn == 0:
		return 0.0
	
	return float(tp) / (tp + fn)

## 计算特异度 (Specificity)
## 公式：Specificity = TN / (TN + FP)
func calculate_specificity(prediction: Array, ground_truth: Array) -> float:
	var tn = 0
	var fp = 0
	
	for i in range(prediction.size()):
		for j in range(prediction[i].size()):
			var p = 1.0 if prediction[i][j] > 0.5 else 0.0
			var g = 1.0 if ground_truth[i][j] > 0.5 else 0.0
			
			if p == 0 and g == 0:
				tn += 1
			elif p == 1 and g == 0:
				fp += 1
	
	if tn + fp == 0:
		return 0.0
	
	return float(tn) / (tn + fp)

# ============ 内部方法 ============
func _extract_window(image: Array, center_x: int, center_y: int, window_size: int) -> Array:
	var half = window_size / 2
	var window = []
	
	for dy in range(-half, half + 1):
		var row = []
		for dx in range(-half, half + 1):
			var x = center_x + dx
			var y = center_y + dy
			if x >= 0 and x < image.size() and y >= 0 and y < image[x].size():
				row.append(image[x][y])
			else:
				row.append(0)
		window.append(row)
	
	return window

func _calculate_ssim_window(window1: Array, window2: Array, C1: float, C2: float) -> float:
	var size = window1.size()
	if size == 0:
		return 1.0
	
	# 计算均值
	var mu1 = 0.0
	var mu2 = 0.0
	var n = 0
	
	for i in range(size):
		for j in range(window1[i].size()):
			mu1 += window1[i][j]
			mu2 += window2[i][j]
			n += 1
	
	mu1 /= n
	mu2 /= n
	
	# 计算方差和协方差
	var var1 = 0.0
	var var2 = 0.0
	var covar = 0.0
	
	for i in range(size):
		for j in range(window1[i].size()):
			var diff1 = window1[i][j] - mu1
			var diff2 = window2[i][j] - mu2
			
			var1 += diff1 * diff1
			var2 += diff2 * diff2
			covar += diff1 * diff2
	
	var1 /= n
	var2 /= n
	covar /= n
	
	# SSIM 公式
	var numerator = (2 * mu1 * mu2 + C1) * (2 * covar + C2)
	var denominator = (mu1 * mu1 + mu2 * mu2 + C1) * (var1 + var2 + C2)
	
	if denominator == 0:
		return 1.0
	
	return numerator / denominator

func _calculate_mean(image: Array) -> float:
	var sum_val = 0.0
	var n = 0
	
	for i in range(image.size()):
		for j in range(image[i].size()):
			sum_val += image[i][j]
			n += 1
	
	if n == 0:
		return 0.0
	
	return sum_val / n

# ============ 工具方法 ============
## 格式化指标输出
func format_metrics(metrics: Dictionary) -> String:
	var lines = []
	lines.append("=== 图像质量指标 ===")
	
	if metrics.has("mse"):
		lines.append("MSE: %.6f" % metrics.mse)
	if metrics.has("psnr"):
		lines.append("PSNR: %.2f dB" % metrics.psnr)
	if metrics.has("ssim"):
		lines.append("SSIM: %.4f" % metrics.ssim)
	if metrics.has("mae"):
		lines.append("MAE: %.6f" % metrics.mae)
	if metrics.has("ncc"):
		lines.append("NCC: %.4f" % metrics.ncc)
	
	if metrics.has("dice"):
		lines.append("Dice: %.4f" % metrics.dice)
	if metrics.has("iou"):
		lines.append("IoU: %.4f" % metrics.iou)
	
	return "\n".join(lines)

## 比较两组指标
func compare_metrics(metrics1: Dictionary, metrics2: Dictionary) -> Dictionary:
	var comparison = {}
	
	for key in metrics1.keys():
		if metrics2.has(key):
			var val1 = metrics1[key]
			var val2 = metrics2[key]
			
			# 对于误差类指标（越小越好）
			if key.to_lower() in ["mse", "mae"]:
				comparison[key] = {
					"value1": val1,
					"value2": val2,
					"improvement": val1 - val2,
					"better": 2 if val2 < val1 else 1
				}
			# 对于质量类指标（越大越好）
			else:
				comparison[key] = {
					"value1": val1,
					"value2": val2,
					"improvement": val2 - val1,
					"better": 2 if val2 > val1 else 1
				}
	
	return comparison
