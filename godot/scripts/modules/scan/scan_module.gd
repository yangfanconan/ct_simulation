class_name ScanModule
extends Node
## CT 扫描模拟子系统
## 功能：扫描参数配置、投影数据生成、CT 切片生成

# ============ 信号定义 ============
signal scan_started(params: Dictionary)
signal scan_progress_updated(progress: float, current_slice: int, total_slices: int)
signal scan_completed(sinogram: Array, slices: Array)
signal scan_failed(error: String)

# ============ 扫描参数 ============
var slice_thickness: float = 1.0      # 层厚 (mm)
var slice_spacing: float = 1.0        # 层间距 (mm)
var scan_range_start: float = -50.0   # 扫描范围起始 (mm)
var scan_range_end: float = 50.0      # 扫描范围结束 (mm)
var detector_count: int = 512         # 探测器数量
var rotation_angle: float = 360.0     # 旋转角度 (度)
var num_projections: int = 180        # 投影数量
var source_to_detector: float = 1000.0  # 源到探测器距离 (mm)
var source_to_object: float = 500.0     # 源到物体距离 (mm)

# 扫描状态
var is_scanning: bool = false
var current_volume_data: Array = []
var sinogram_data: Array = []
var slice_images: Array = []

# ============ 初始化 ============
func _ready() -> void:
	pass

# ============ 扫描参数设置 ============
## 设置层厚
func set_slice_thickness(thickness: float) -> void:
	slice_thickness = max(0.1, thickness)
	GlobalState.set_scan_parameter("slice_thickness", slice_thickness)

## 设置层间距
func set_slice_spacing(spacing: float) -> void:
	slice_spacing = max(0.1, spacing)
	GlobalState.set_scan_parameter("slice_spacing", slice_spacing)

## 设置扫描范围
func set_scan_range(start: float, end: float) -> void:
	scan_range_start = min(start, end)
	scan_range_end = max(start, end)
	GlobalState.set_scan_parameter("scan_range_start", scan_range_start)
	GlobalState.set_scan_parameter("scan_range_end", scan_range_end)

## 设置探测器数量
func set_detector_count(count: int) -> void:
	detector_count = clamp(count, 64, 2048)
	GlobalState.set_scan_parameter("detector_count", detector_count)

## 设置旋转角度
func set_rotation_angle(angle: float) -> void:
	rotation_angle = clamp(angle, 0.0, 360.0)
	GlobalState.set_scan_parameter("rotation_angle", rotation_angle)

## 设置投影数量
func set_num_projections(num: int) -> void:
	num_projections = max(1, num)
	GlobalState.set_scan_parameter("num_projections", num_projections)

## 获取当前扫描参数
func get_scan_parameters() -> Dictionary:
	return {
		"slice_thickness": slice_thickness,
		"slice_spacing": slice_spacing,
		"scan_range_start": scan_range_start,
		"scan_range_end": scan_range_end,
		"detector_count": detector_count,
		"rotation_angle": rotation_angle,
		"num_projections": num_projections,
		"source_to_detector": source_to_detector,
		"source_to_object": source_to_object
	}

# ============ 扫描执行 ============
## 开始扫描
## volume_data: 3D 体数据 (HU 值数组)
func start_scan(volume_data: Array) -> void:
	if is_scanning:
		print("WARNING:", "扫描正在进行中", "SCAN")
		return
	
	if volume_data.is_empty():
		scan_failed.emit("体数据为空")
		return
	
	is_scanning = true
	self.self.current_volume_data = volume_data
	
	var params = get_scan_parameters()
	scan_started.emit(params)
	print("INFO:", "开始 CT 扫描，参数：%s" % str(params), "SCAN")
	
	# 计算切片数量
	var scan_length = scan_range_end - scan_range_start
	var num_slices = int(ceil(scan_length / slice_spacing)) + 1
	num_slices = clamp(num_slices, 1, 1024)
	
	# 生成正弦图
	_generate_sinogram_async(num_slices)

## 异步生成正弦图
func _generate_sinogram_async(num_slices: int) -> void:
	sinogram_data.clear()
	slice_images.clear()
	
	var total_angles = num_projections
	var sinograms = []
	
	# 对每个切片生成正弦图
	for slice_idx in range(num_slices):
		var progress = float(slice_idx) / num_slices
		scan_progress_updated.emit(progress, slice_idx, num_slices)
		
		# 获取当前切片的体数据
		var slice_data = _extract_slice(self.current_volume_data, slice_idx, num_slices)
		
		# 生成该切片的正弦图
		var sinogram = _generate_single_sinogram(slice_data, total_angles, detector_count)
		sinograms.append(sinogram)
	
	sinogram_data = sinograms
	
	# 从正弦图生成切片图像
	_generate_slice_images()
	
	is_scanning = false
	scan_completed.emit(sinogram_data, slice_images)
	print("INFO:", "CT 扫描完成，生成 %d 层切片" % num_slices, "SCAN")

## 提取单层切片数据
func _extract_slice(volume_data: Array, slice_idx: int, num_slices: int) -> Array:
	var volume_size = volume_data.size()
	if volume_size == 0:
		return []
	
	# 计算切片的 Z 坐标
	var scan_length = scan_range_end - scan_range_start
	var z_pos = scan_range_start + (float(slice_idx) / num_slices) * scan_length
	
	# 从体数据中提取该位置的数据
	# 简化处理：假设体数据是 [x][y][z] 格式
	var slice_data = []
	var slice_thickness_samples = max(1, int(slice_thickness))
	
	for x in range(volume_size):
		var row = []
		for y in range(volume_data[x].size()):
			var sum_val = 0.0
			var count = 0
			for dz in range(-slice_thickness_samples/2, slice_thickness_samples/2 + 1):
				var z_idx = int((z_pos / scan_length + 0.5) * volume_data[x][y].size()) + dz
				z_idx = clamp(z_idx, 0, volume_data[x][y].size() - 1)
				sum_val += volume_data[x][y][z_idx]
				count += 1
			row.append(sum_val / count if count > 0 else 0.0)
		slice_data.append(row)
	
	return slice_data

# ============ 正弦图生成 ============
## 生成单个切片的正弦图
## 数学原理：
## 正弦图 (Sinogram) 是 Radon 变换的结果
## 对于每个角度θ，计算沿该角度平行射线的线积分
func _generate_single_sinogram(slice_data: Array, num_angles: int, num_detectors: int) -> Array:
	var sinogram = []
	var image_size = slice_data.size()
	if image_size == 0:
		return sinogram
	
	# 计算探测器间距
	var detector_spacing = 2.0 * sqrt(2) * image_size / num_detectors
	
	for angle_idx in range(num_angles):
		var angle = float(angle_idx) / num_angles * (rotation_angle / 180.0 * PI)
		var projection = _compute_projection(slice_data, angle, num_detectors, detector_spacing)
		sinogram.append(projection)
	
	return sinogram

## 计算单个角度的投影
## 使用射线追踪法计算线积分
func _compute_projection(slice_data: Array, angle: float, num_detectors: int, detector_spacing: float) -> Array:
	var image_size = slice_data.size()
	var projection = []
	
	var cos_a = cos(angle)
	var sin_a = sin(angle)
	
	for det_idx in range(num_detectors):
		# 探测器位置
		var t = (det_idx - num_detectors / 2.0) * detector_spacing
		
		# 计算射线参数
		var ray_sum = 0.0
		var ray_length = 0.0
		
		# 沿射线方向采样
		var num_samples = image_size * 2
		var sample_spacing = sqrt(2) * image_size / num_samples
		
		for s in range(num_samples):
			# 射线上的点：x = t*cos(θ) - s*sin(θ), y = t*sin(θ) + s*cos(θ)
			var x = t * cos_a - (s - num_samples/2.0) * sample_spacing * sin_a
			var y = t * sin_a + (s - num_samples/2.0) * sample_spacing * cos_a
			
			# 双线性插值获取该点的值
			var value = _bilinear_interpolate(slice_data, x, y, image_size)
			ray_sum += value
			ray_length += sample_spacing
		
		# 线积分 (平均衰减)
		if ray_length > 0:
			projection.append(ray_sum * sample_spacing)
		else:
			projection.append(0.0)
	
	return projection

## 双线性插值
func _bilinear_interpolate(data: Array, x: float, y: float, size: int) -> float:
	# 转换到数组坐标
	var cx = x + size / 2.0
	var cy = y + size / 2.0
	
	var x0 = int(floor(cx))
	var y0 = int(floor(cy))
	var x1 = x0 + 1
	var y1 = y0 + 1
	
	# 边界检查
	if x0 < 0 or x1 >= size or y0 < 0 or y1 >= size:
		return 0.0
	
	# 获取四个角的值
	var v00 = _safe_get(data, x0, y0, size)
	var v01 = _safe_get(data, x0, y1, size)
	var v10 = _safe_get(data, x1, y0, size)
	var v11 = _safe_get(data, x1, y1, size)
	
	# 插值权重
	var wx = cx - x0
	var wy = cy - y0
	
	# 双线性插值
	var v0 = v00 * (1 - wx) + v10 * wx
	var v1 = v01 * (1 - wx) + v11 * wx
	
	return v0 * (1 - wy) + v1 * wy

func _safe_get(data: Array, x: int, y: int, size: int) -> float:
	if x >= 0 and x < size and y >= 0 and y < data[x].size():
		return data[x][y]
	return 0.0

# ============ 切片图像生成 ============
## 从正弦图生成切片图像 (这里先直接使用原始切片数据)
func _generate_slice_images() -> void:
	slice_images.clear()
	
	# 对于模拟数据，直接使用体数据的切片
	# 实际 CT 中这里会是重建后的图像
	for slice_idx in range(sinogram_data.size()):
		var slice_data = _extract_slice(current_volume_data, slice_idx, sinogram_data.size())
		slice_images.append(slice_data)
	
	GlobalState.set_scan_parameter("slice_images", slice_images)

# ============ 正弦图操作 ============
## 获取正弦图数据
func get_sinogram() -> Array:
	return sinogram_data

## 获取切片图像
func get_slice_images() -> Array:
	return slice_images

## 获取指定角度的投影
func get_projection_at_angle(angle_idx: int) -> Array:
	if sinogram_data.is_empty():
		return []
	return sinogram_data[angle_idx] if angle_idx < sinogram_data.size() else []

## 获取指定探测器的正弦曲线
func get_detector_sinogram(detector_idx: int) -> Array:
	var curve = []
	for angle_idx in range(sinogram_data.size()):
		if detector_idx < sinogram_data[angle_idx].size():
			curve.append(sinogram_data[angle_idx][detector_idx])
		else:
			curve.append(0.0)
	return curve

# ============ 工具方法 ============
## 正弦图到图像坐标转换
func sinogram_to_image_coords(angle_idx: int, detector_idx: int, image_size: int) -> Dictionary:
	var angle = float(angle_idx) / num_projections * (rotation_angle / 180.0 * PI)
	var detector_count_f = float(detector_count)
	var t = (detector_idx - detector_count_f / 2.0) * 2.0 * sqrt(2) * image_size / detector_count_f
	
	return {
		"angle": angle,
		"t": t,
		"cos": cos(angle),
		"sin": sin(angle)
	}

## 计算扫描时间估算
func estimate_scan_time() -> float:
	# 简化估算：假设每个投影需要固定时间
	var time_per_projection = 0.01  # 秒
	return num_projections * time_per_projection

## 获取扫描范围
func get_scan_range() -> float:
	return scan_range_end - scan_range_start

## 获取切片数量
func get_num_slices() -> int:
	var scan_length = get_scan_range()
	return int(ceil(scan_length / slice_spacing)) + 1

## 重置扫描数据
func reset_scan_data() -> void:
	sinogram_data.clear()
	slice_images.clear()
	current_volume_data.clear()
	is_scanning = false

# ============ 导出功能 ============
## 导出正弦图为图像
func export_sinogram_to_image() -> Image:
	if sinogram_data.is_empty():
		return null
	
	var num_angles = sinogram_data.size()
	var num_detectors = sinogram_data[0].size() if num_angles > 0 else 0
	
	var image = Image.create(num_detectors, num_angles, false, Image.FORMAT_R8)
	
	# 找到最大最小值用于归一化
	var min_val = INF
	var max_val = -INF
	for angle in sinogram_data:
		for val in angle:
			min_val = min(min_val, val)
			max_val = max(max_val, val)
	
	var range_val = max_val - min_val
	if range_val == 0:
		range_val = 1
	
	# 填充图像
	for angle_idx in range(num_angles):
		for det_idx in range(num_detectors):
			var val = sinogram_data[angle_idx][det_idx]
			var normalized = (val - min_val) / range_val
			var pixel_val = int(normalized * 255)
			image.set_pixel(det_idx, angle_idx, Color(pixel_val/255.0, pixel_val/255.0, pixel_val/255.0))
	
	return image

## 导出切片为图像序列
func export_slices_to_images() -> Array:
	var images = []
	
	for slice_idx in range(slice_images.size()):
		var slice_data = slice_images[slice_idx]
		var image = _slice_data_to_image(slice_data)
		images.append({
			"index": slice_idx,
			"image": image,
			"position": scan_range_start + slice_idx * slice_spacing
		})
	
	return images

func _slice_data_to_image(slice_data: Array) -> Image:
	var size = slice_data.size()
	if size == 0:
		return null
	
	var image = Image.create(size, size, false, Image.FORMAT_R8)
	
	# 找到最大最小值
	var min_val = INF
	var max_val = -INF
	for row in slice_data:
		for val in row:
			min_val = min(min_val, val)
			max_val = max(max_val, val)
	
	var range_val = max_val - min_val
	if range_val == 0:
		range_val = 1
	
	# 使用窗宽窗位转换
	var window_width = 2000.0
	var window_level = 200.0
	
	for x in range(size):
		for y in range(size):
			var hu = slice_data[x][y]
			var gray = GlobalState.hu_to_grayscale(hu, window_width, window_level)
			image.set_pixel(x, y, Color(gray/255.0, gray/255.0, gray/255.0))
	
	return image
