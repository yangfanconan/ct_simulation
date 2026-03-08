class_name ReconstructionModule
extends Node
## CT 重建算法子系统
## 功能：FBP/ART/OSEM 重建算法、参数配置、结果可视化

# ============ 信号定义 ============
signal reconstruction_started(algorithm: String, params: Dictionary)
signal reconstruction_progress_updated(progress: float, iteration: int)
signal reconstruction_completed(slices: Array, volume: Array, algorithm: String)
signal reconstruction_failed(error: String)
signal algorithm_comparison_ready(results: Dictionary)

# ============ 重建算法枚举 ============
enum Algorithm {
	FBP,    # 滤波反投影 (Filtered Back Projection)
	ART,    # 代数重建技术 (Algebraic Reconstruction Technique)
	OSEM,   # 有序子集期望最大化 (Ordered Subset Expectation Maximization)
	SIRT    # 同步迭代重建技术 (Simultaneous Iterative Reconstruction Technique)
}

enum FilterType {
	RAM_LAK,     # Ram-Lak (斜坡滤波器)
	SHEPP_LOGAN, # Shepp-Logan (sinc 加权)
	COSINE,      # Cosine 滤波器
	HAMMING,     # Hamming 滤波器
	HANN,        # Hann 滤波器
	NONE         # 无滤波器
}

# ============ 重建参数 ============
var current_algorithm: Algorithm = Algorithm.FBP
var filter_type: FilterType = FilterType.RAM_LAK
var num_iterations: int = 10          # 迭代次数 (ART/OSEM)
var regularization_param: float = 0.01  # 正则化系数
var num_subsets: int = 4              # 子集数量 (OSEM)
var relaxation_param: float = 0.1     # 松弛因子 (ART)
var reconstruction_size: int = 256    # 重建图像尺寸

# 重建状态
var is_reconstructing: bool = false
var reconstructed_slices: Array = []
var volume_data: Array = []
var algorithm_results: Dictionary = {}

# ============ 初始化 ============
func _ready() -> void:
	pass

# ============ 参数设置 ============
## 设置重建算法
func set_algorithm(algo: Algorithm) -> void:
	current_algorithm = algo
	GlobalState.set_reconstruction_parameter("algorithm", algo)
	var algo_names = ["FBP", "ART", "OSEM", "SIRT"]
	print("INFO:", "设置重建算法：%s" % algo_names[algo], "RECONSTRUCTION")

## 设置滤波器类型
func set_filter_type(filter: FilterType) -> void:
	filter_type = filter
	GlobalState.set_reconstruction_parameter("filter_type", filter)
	var filter_names = ["Ram-Lak", "Shepp-Logan", "Cosine", "Hamming", "Hann", "None"]
	print("DEBUG:", "设置滤波器：%s" % filter_names[filter], "RECONSTRUCTION")

## 设置迭代次数
func set_num_iterations(num: int) -> void:
	num_iterations = max(1, num)
	GlobalState.set_reconstruction_parameter("iterations", num_iterations)

## 设置正则化参数
func set_regularization_param(param: float) -> void:
	regularization_param = clamp(param, 0.0, 1.0)
	GlobalState.set_reconstruction_parameter("regularization", regularization_param)

## 设置子集数量
func set_num_subsets(num: int) -> void:
	num_subsets = clamp(num, 1, 16)
	GlobalState.set_reconstruction_parameter("subsets", num_subsets)

## 设置松弛因子
func set_relaxation_param(param: float) -> void:
	relaxation_param = clamp(param, 0.01, 1.0)
	GlobalState.set_reconstruction_parameter("relaxation", relaxation_param)

## 设置重建尺寸
func set_reconstruction_size(size: int) -> void:
	reconstruction_size = clamp(size, 64, 512)
	GlobalState.set_reconstruction_parameter("size", reconstruction_size)

## 获取当前参数
func get_parameters() -> Dictionary:
	var algo_names = ["FBP", "ART", "OSEM", "SIRT"]
	var filter_names = ["Ram-Lak", "Shepp-Logan", "Cosine", "Hamming", "Hann", "None"]
	
	return {
		"algorithm": algo_names[current_algorithm],
		"filter_type": filter_names[filter_type],
		"iterations": num_iterations,
		"regularization": regularization_param,
		"subsets": num_subsets,
		"relaxation": relaxation_param,
		"reconstruction_size": reconstruction_size
	}

# ============ 重建执行 ============
## 开始重建
## sinogram: 正弦图数据
func start_reconstruction(sinogram: Array) -> void:
	if is_reconstructing:
		print("WARNING:", "重建正在进行中", "RECONSTRUCTION")
		return
	
	if sinogram.is_empty():
		reconstruction_failed.emit("正弦图数据为空")
		return
	
	is_reconstructing = true
	reconstructed_slices.clear()
	
	var params = get_parameters()
	reconstruction_started.emit(params.algorithm, params)
	print("INFO:", "开始重建，算法：%s, 参数：%s" % [params.algorithm, str(params)], "RECONSTRUCTION")
	
	var start_time = Time.get_ticks_msec()
	
	# 根据算法选择重建方法
	match current_algorithm:
		Algorithm.FBP:
			_reconstruct_fbp(sinogram)
		Algorithm.ART:
			_reconstruct_art(sinogram)
		Algorithm.OSEM:
			_reconstruct_osem(sinogram)
		Algorithm.SIRT:
			_reconstruct_sirt(sinogram)
	
	var duration = Time.get_ticks_msec() - start_time
	
	# 从切片构建体数据
	_build_volume_from_slices()
	
	is_reconstructing = false

	var _result = {
		"algorithm": params.algorithm,
		"num_slices": reconstructed_slices.size(),
		"duration_ms": duration,
		"parameters": params
	}

	reconstruction_completed.emit(reconstructed_slices, volume_data, params.algorithm)
	pass  # logged

# ============ FBP 重建 ============
## 滤波反投影 (Filtered Back Projection)
## 
## 数学原理：
## 1. 傅里叶切片定理：投影的 1D FFT 等于原图像 2D FFT 的一个径向切片
## 2. 对每个角度的投影进行滤波 (乘以斜坡滤波器 |ω|)
## 3. 将滤波后的投影反投影到图像空间
## 4. 累加所有角度的反投影结果
##
## 公式：
## f(x,y) = ∫[0,π] ∫[-∞,∞] P(θ,t) * h(t - x*cosθ - y*sinθ) dt dθ
## 其中 h 是斜坡滤波器的逆傅里叶变换
func _reconstruct_fbp(sinogram: Array) -> void:
	var num_angles = sinogram.size()
	if num_angles == 0:
		return
	
	var num_detectors = sinogram[0].size()
	var image_size = reconstruction_size
	
	print("DEBUG:", "FBP 重建：角度数=%d, 探测器数=%d, 图像尺寸=%d" % [num_angles, num_detectors, image_size], "RECONSTRUCTION")
	
	# 初始化重建图像
	var image = _create_zero_image(image_size)
	
	# 预计算滤波器
	var filter = _create_filter(num_detectors, filter_type)
	
	# 对每个角度进行滤波和反投影
	for angle_idx in range(num_angles):
		var progress = float(angle_idx) / num_angles
		reconstruction_progress_updated.emit(progress, angle_idx)
		
		var projection = sinogram[angle_idx]
		
		# 1. 对投影进行 FFT
		var fft_proj = _fft_1d(projection)
		
		# 2. 应用滤波器 (频域相乘)
		var filtered_fft = []
		for i in range(fft_proj.size()):
			filtered_fft.append(fft_proj[i] * filter[i])
		
		# 3. 逆 FFT 得到滤波后的投影
		var filtered_proj = _ifft_1d(filtered_fft)
		
		# 4. 反投影
		_backproject(image, filtered_proj, angle_idx, num_angles)
	
	# 归一化
	var scale = PI / num_angles
	_scale_image(image, scale)
	
	reconstructed_slices = image

## 创建滤波器
## 滤波器类型决定了重建图像的频率响应特性
func _create_filter(size: int, filter_type: FilterType) -> Array:
	var filter = []
	var cutoff = 0.5  # 归一化截止频率
	
	for i in range(size):
		var f = float(i) / size - 0.5  # 频率范围 [-0.5, 0.5]
		var abs_f = abs(f)
		
		var h: float = 0.0
		
		if abs_f <= cutoff:
			match filter_type:
				FilterType.RAM_LAK:
					# 斜坡滤波器：|f|
					h = 2.0 * abs_f
				
				FilterType.SHEPP_LOGAN:
					# Shepp-Logan: |f| * sinc(f/2cutoff)
					if abs_f > 0:
						h = 2.0 * abs_f * sin(PI * abs_f / (2 * cutoff)) / (PI * abs_f / (2 * cutoff))
					else:
						h = 2.0 * abs_f
				
				FilterType.COSINE:
					# Cosine: |f| * cos(πf/2cutoff)
					h = 2.0 * abs_f * cos(PI * abs_f / (2 * cutoff))
				
				FilterType.HAMMING:
					# Hamming: |f| * (0.54 + 0.46*cos(πf/cutoff))
					h = 2.0 * abs_f * (0.54 + 0.46 * cos(PI * abs_f / cutoff))
				
				FilterType.HANN:
					# Hann: |f| * (0.5 + 0.5*cos(πf/cutoff))
					h = 2.0 * abs_f * (0.5 + 0.5 * cos(PI * abs_f / cutoff))
				
				FilterType.NONE:
					h = 1.0
		
		# 复数滤波器 (实部，虚部)
		filter.append(Vector2(h, 0.0))
	
	return filter

## 反投影
func _backproject(image: Array, projection: Array, angle_idx: int, num_angles: float) -> void:
	var image_size = image.size()
	var angle = float(angle_idx) / num_angles * PI
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	var num_detectors = projection.size()
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	for x in range(image_size):
		for y in range(image_size):
			# 计算该点在探测器上的位置
			var t = (x - image_size/2.0) * cos_a + (y - image_size/2.0) * sin_a
			
			# 找到对应的探测器索引
			var det_idx = (t / detector_spacing) + num_detectors / 2.0
			det_idx = clamp(det_idx, 0, num_detectors - 1)
			
			# 线性插值获取投影值
			var det_idx_low = int(floor(det_idx))
			var det_idx_high = min(det_idx_low + 1, num_detectors - 1)
			var frac = det_idx - det_idx_low
			
			var v_low = projection[det_idx_low] if det_idx_low < projection.size() else 0.0
			var v_high = projection[det_idx_high] if det_idx_high < projection.size() else 0.0
			
			var value = v_low * (1 - frac) + v_high * frac
			
			image[x][y] += value

# ============ ART 重建 ============
## 代数重建技术 (Algebraic Reconstruction Technique)
##
## 数学原理：
## 将重建问题转化为线性方程组 Ax = b
## 其中 A 是系统矩阵，x 是待重建的图像，b 是投影数据
## ART 通过迭代方式逐个方程求解
##
## 迭代公式：
## x^(k+1) = x^(k) + λ * (b_i - a_i·x^(k)) / ||a_i||^2 * a_i
## 其中 λ 是松弛因子，a_i 是第 i 个投影对应的系统矩阵行
func _reconstruct_art(sinogram: Array) -> void:
	var num_angles = sinogram.size()
	var num_detectors = sinogram[0].size() if num_angles > 0 else 0
	var image_size = reconstruction_size
	
	print("DEBUG:", "ART 重建：迭代次数=%d, 松弛因子=%.3f" % [num_iterations, relaxation_param], "RECONSTRUCTION")
	
	# 初始化为零
	var image = _create_zero_image(image_size)
	
	for iteration in range(num_iterations):
		var progress = float(iteration) / num_iterations
		reconstruction_progress_updated.emit(progress, iteration)
		
		# 遍历所有投影
		for angle_idx in range(num_angles):
			var angle = float(angle_idx) / num_angles * PI
			var projection = sinogram[angle_idx]
			
			# 对每个探测器
			for det_idx in range(num_detectors):
				var measured = projection[det_idx]
				
				# 计算当前估计的投影
				var estimated = _forward_project(image, angle, det_idx, num_detectors)
				
				# 计算误差
				var error = measured - estimated
				
				# 更新图像 (简化版，实际需要考虑射线权重)
				if abs(error) > 0.001:
					_update_image_along_ray(image, angle, det_idx, error * relaxation_param, num_detectors)
		
		# 应用正则化
		if regularization_param > 0:
			_apply_regularization(image, regularization_param)
	
	reconstructed_slices = image

## 前向投影
func _forward_project(image: Array, angle: float, det_idx: int, num_detectors: int) -> float:
	var image_size = image.size()
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	var t = (det_idx - num_detectors / 2.0) * detector_spacing
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	var sum_val = 0.0
	var num_samples = image_size * 2
	var sample_spacing = sqrt(2) * image_size / num_samples
	
	for s in range(num_samples):
		var x = t * cos_a - (s - num_samples/2.0) * sample_spacing * sin_a
		var y = t * sin_a + (s - num_samples/2.0) * sample_spacing * cos_a
		
		var value = _bilinear_interpolate_image(image, x, y, image_size)
		sum_val += value
	
	return sum_val * sample_spacing

## 沿射线更新图像
func _update_image_along_ray(image: Array, angle: float, det_idx: int, delta: float, num_detectors: int) -> void:
	var image_size = image.size()
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	var t = (det_idx - num_detectors / 2.0) * detector_spacing
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	var num_samples = image_size * 2
	var sample_spacing = sqrt(2) * image_size / num_samples
	
	for s in range(num_samples):
		var x = t * cos_a - (s - num_samples/2.0) * sample_spacing * sin_a
		var y = t * sin_a + (s - num_samples/2.0) * sample_spacing * cos_a
		
		var ix = int(x + image_size / 2.0)
		var iy = int(y + image_size / 2.0)
		
		if ix >= 0 and ix < image_size and iy >= 0 and iy < image_size:
			image[ix][iy] += delta / num_samples

# ============ OSEM 重建 ============
## 有序子集期望最大化 (Ordered Subset Expectation Maximization)
##
## 数学原理：
## OSEM 是 MLEM (最大似然期望最大化) 的加速版本
## 将投影数据分成多个子集，每个子集进行一次 MLEM 更新
##
## MLEM 更新公式：
## x_j^(k+1) = x_j^(k) / Σ_i a_ij * Σ_i a_ij * (b_i / Σ_l a_il * x_l^(k))
##
## OSEM 对每个子集 S_m:
## x_j^(k,m+1) = x_j^(k,m) / Σ_{i∈S_m} a_ij * Σ_{i∈S_m} a_ij * (b_i / Σ_l a_il * x_l^(k,m))
func _reconstruct_osem(sinogram: Array) -> void:
	var num_angles = sinogram.size()
	var num_detectors = sinogram[0].size() if num_angles > 0 else 0
	var image_size = reconstruction_size
	
	print("DEBUG:", "OSEM 重建：迭代次数=%d, 子集数=%d" % [num_iterations, num_subsets], "RECONSTRUCTION")
	
	# 初始化为小的正值
	var image = _create_constant_image(image_size, 0.001)
	
	# 计算子集大小
	var subset_size = max(1, num_angles / num_subsets)
	
	for iteration in range(num_iterations):
		var progress = float(iteration) / num_iterations
		reconstruction_progress_updated.emit(progress, iteration)
		
		# 遍历所有子集
		for subset_idx in range(num_subsets):
			var start_angle = subset_idx * subset_size
			var end_angle = min(start_angle + subset_size, num_angles)
			
			# 对该子集进行 MLEM 更新
			_mlem_update(image, sinogram, start_angle, end_angle, num_detectors)
		
		# 应用正则化
		if regularization_param > 0:
			_apply_regularization(image, regularization_param)
	
	reconstructed_slices = image

## MLEM 更新
func _mlem_update(image: Array, sinogram: Array, start_angle: int, end_angle: int, num_detectors: int) -> void:
	var image_size = image.size()
	var num_angles = end_angle - start_angle
	
	if num_angles <= 0:
		return
	
	# 计算灵敏度图 (分母)
	var sensitivity = _create_zero_image(image_size)
	for angle_idx in range(start_angle, end_angle):
		var angle = float(angle_idx) / sinogram.size() * PI
		for det_idx in range(num_detectors):
			_add_ray_weights(sensitivity, angle, det_idx, num_detectors)
	
	# 更新图像
	var new_image = _create_zero_image(image_size)
	
	for angle_idx in range(start_angle, end_angle):
		var angle = float(angle_idx) / sinogram.size() * PI
		var projection = sinogram[angle_idx]
		
		for det_idx in range(num_detectors):
			if projection[det_idx] <= 0:
				continue
			
			# 计算估计的投影
			var estimated = _forward_project(image, angle, det_idx, num_detectors)
			
			if estimated > 0:
				var ratio = projection[det_idx] / estimated
				_add_weighted_backprojection(new_image, angle, det_idx, ratio, num_detectors)
	
	# 应用更新
	for x in range(image_size):
		for y in range(image_size):
			if sensitivity[x][y] > 0:
				image[x][y] *= new_image[x][y] / sensitivity[x][y] / num_angles

func _add_ray_weights(image: Array, angle: float, det_idx: int, num_detectors: int) -> void:
	var image_size = image.size()
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	var t = (det_idx - num_detectors / 2.0) * detector_spacing
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	var num_samples = image_size * 2
	var sample_spacing = sqrt(2) * image_size / num_samples
	
	for s in range(num_samples):
		var x = t * cos_a - (s - num_samples/2.0) * sample_spacing * sin_a
		var y = t * sin_a + (s - num_samples/2.0) * sample_spacing * cos_a
		
		var ix = int(x + image_size / 2.0)
		var iy = int(y + image_size / 2.0)
		
		if ix >= 0 and ix < image_size and iy >= 0 and iy < image_size:
			image[ix][iy] += 1.0

func _add_weighted_backprojection(image: Array, angle: float, det_idx: int, weight: float, num_detectors: int) -> void:
	var image_size = image.size()
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	var t = (det_idx - num_detectors / 2.0) * detector_spacing
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	var num_samples = image_size * 2
	var sample_spacing = sqrt(2) * image_size / num_samples
	
	for s in range(num_samples):
		var x = t * cos_a - (s - num_samples/2.0) * sample_spacing * sin_a
		var y = t * sin_a + (s - num_samples/2.0) * sample_spacing * cos_a
		
		var ix = int(x + image_size / 2.0)
		var iy = int(y + image_size / 2.0)
		
		if ix >= 0 and ix < image_size and iy >= 0 and iy < image_size:
			image[ix][iy] += weight / num_samples

# ============ SIRT 重建 ============
## 同步迭代重建技术 (Simultaneous Iterative Reconstruction Technique)
##
## 数学原理：
## SIRT 同时使用所有投影进行更新，而不是逐个投影
## 更新公式：
## x^(k+1) = x^(k) + λ * A^T * (b - Ax) / (A^T * 1)
func _reconstruct_sirt(sinogram: Array) -> void:
	var num_angles = sinogram.size()
	var num_detectors = sinogram[0].size() if num_angles > 0 else 0
	var image_size = reconstruction_size
	
	print("DEBUG:", "SIRT 重建：迭代次数=%d" % [num_iterations], "RECONSTRUCTION")
	
	var image = _create_zero_image(image_size)
	
	for iteration in range(num_iterations):
		var progress = float(iteration) / num_iterations
		reconstruction_progress_updated.emit(progress, iteration)
		
		# 计算所有投影的残差
		var correction = _create_zero_image(image_size)
		var weight_sum = _create_zero_image(image_size)
		
		for angle_idx in range(num_angles):
			var angle = float(angle_idx) / num_angles * PI
			var projection = sinogram[angle_idx]
			
			for det_idx in range(num_detectors):
				var measured = projection[det_idx]
				var estimated = _forward_project(image, angle, det_idx, num_detectors)
				var error = measured - estimated
				
				if abs(error) > 0.001:
					_add_weighted_backprojection(correction, angle, det_idx, error, num_detectors)
					_add_ray_weights(weight_sum, angle, det_idx, num_detectors)
		
		# 应用更新
		for x in range(image_size):
			for y in range(image_size):
				if weight_sum[x][y] > 0:
					image[x][y] += relaxation_param * correction[x][y] / weight_sum[x][y]
		
		# 非负约束
		_apply_nonnegativity(image)
	
	reconstructed_slices = image

# ============ 正则化 ============
## 应用正则化 (Tikhonov 正则化)
func _apply_regularization(image: Array, param: float) -> void:
	var image_size = image.size()
	var laplacian = _create_zero_image(image_size)
	
	# 计算拉普拉斯算子
	for x in range(1, image_size - 1):
		for y in range(1, image_size - 1):
			laplacian[x][y] = 4 * image[x][y] - image[x-1][y] - image[x+1][y] - image[x][y-1] - image[x][y+1]
	
	# 应用正则化
	for x in range(image_size):
		for y in range(image_size):
			image[x][y] -= param * laplacian[x][y]

## 非负约束
func _apply_nonnegativity(image: Array) -> void:
	var image_size = image.size()
	for x in range(image_size):
		for y in range(image_size):
			image[x][y] = max(0, image[x][y])

# ============ 工具函数 ============
func _create_zero_image(size: int) -> Array:
	var image = []
	for x in range(size):
		var row = []
		for y in range(size):
			row.append(0.0)
		image.append(row)
	return image

func _create_constant_image(size: int, value: float) -> Array:
	var image = []
	for x in range(size):
		var row = []
		for y in range(size):
			row.append(value)
		image.append(row)
	return image

func _scale_image(image: Array, scale: float) -> void:
	for x in range(image.size()):
		for y in range(image.size()):
			image[x][y] *= scale

func _bilinear_interpolate_image(image: Array, x: float, y: float, size: int) -> float:
	var cx = x + size / 2.0
	var cy = y + size / 2.0
	
	var x0 = int(floor(cx))
	var y0 = int(floor(cy))
	var x1 = x0 + 1
	var y1 = y0 + 1
	
	if x0 < 0 or x1 >= size or y0 < 0 or y1 >= size:
		return 0.0
	
	var v00 = image[x0][y0] if x0 < image.size() and y0 < image[x0].size() else 0.0
	var v01 = image[x0][y1] if x0 < image.size() and y1 < image[x0].size() else 0.0
	var v10 = image[x1][y0] if x1 < image.size() and y0 < image[x1].size() else 0.0
	var v11 = image[x1][y1] if x1 < image.size() and y1 < image[x1].size() else 0.0
	
	var wx = cx - x0
	var wy = cy - y0
	
	var v0 = v00 * (1 - wx) + v10 * wx
	var v1 = v01 * (1 - wx) + v11 * wx
	
	return v0 * (1 - wy) + v1 * wy

# ============ FFT 实现 ============
## 1D FFT (Cooley-Tukey 算法)
func _fft_1d(data: Array) -> Array:
	var n = data.size()
	if n <= 1:
		return [Vector2(data[0], 0.0)]
	
	# 填充到 2 的幂
	var log_n = ceil(log(n) / log(2))
	var padded_size = int(pow(2, log_n))
	var padded = []
	for i in range(padded_size):
		if i < n:
			padded.append(Vector2(data[i], 0.0))
		else:
			padded.append(Vector2(0.0, 0.0))
	
	return _fft_recursive(padded)

func _fft_recursive(x: Array) -> Array:
	var n = x.size()
	if n == 1:
		return x
	
	# 分治
	var even = []
	var odd = []
	for i in range(n):
		if i % 2 == 0:
			even.append(x[i])
		else:
			odd.append(x[i])
	
	even = _fft_recursive(even)
	odd = _fft_recursive(odd)
	
	# 合并
	var result = []
	for k in range(n):
		var angle = -2 * PI * k / n
		var w = Vector2(cos(angle), sin(angle))
		var t = _complex_mul(w, odd[k % odd.size()])
		result.append(_complex_add(even[k % even.size()], t))
	
	return result

func _ifft_1d(data: Array) -> Array:
	var n = data.size()
	
	# 共轭
	var conjugated = []
	for x in data:
		conjugated.append(Vector2(x.x, -x.y))

	# FFT
	var fft_input = []
	for x in conjugated:
		fft_input.append(x.x)
	var fft_result = _fft_1d(fft_input)

	# 共轭并归一化
	var result = []
	for x in fft_result:
		result.append(Vector2(x.x / n, -x.y / n))
	
	# 返回实部
	var real_result = []
	for x in result:
		real_result.append(x.x)
	
	return real_result

func _complex_add(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(a.x + b.x, a.y + b.y)

func _complex_mul(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x)

# ============ 体数据构建 ============
func _build_volume_from_slices() -> void:
	if reconstructed_slices.is_empty():
		return
	
	volume_data = reconstructed_slices.duplicate(true)
	GlobalState.set_reconstruction_parameter("volume_data", volume_data)

# ============ 结果获取 ============
func get_reconstructed_slices() -> Array:
	return reconstructed_slices

func get_volume_data() -> Array:
	return volume_data

func get_algorithm_results() -> Dictionary:
	return algorithm_results

# ============ 算法对比 ============
## 运行多个算法进行对比
func compare_algorithms(sinogram: Array, algorithms: Array = [Algorithm.FBP, Algorithm.ART]) -> Dictionary:
	var results = {}
	
	for algo in algorithms:
		set_algorithm(algo)
		var start_time = Time.get_ticks_msec()
		
		# 执行重建
		var temp_slices = []
		match algo:
			Algorithm.FBP:
				_reconstruct_fbp(sinogram)
				temp_slices = reconstructed_slices.duplicate()
			Algorithm.ART:
				_reconstruct_art(sinogram)
				temp_slices = reconstructed_slices.duplicate()
		
		var duration = Time.get_ticks_msec() - start_time
		
		var algo_names = ["FBP", "ART", "OSEM", "SIRT"]
		results[algo_names[algo]] = {
			"slices": temp_slices,
			"duration_ms": duration,
			"parameters": get_parameters()
		}
	
	algorithm_comparison_ready.emit(results)
	return results
