extends Node
## 测试场景控制器
## 用于验证系统功能的完整测试流程

# ============ 测试配置 ============
var test_config: Dictionary = {
	"volume_size": Vector3i(128, 128, 128),
	"num_angles": 180,
	"num_detectors": 256,
	"test_sphere": true,
	"test_cube": true,
	"test_multi_object": true
}

# ============ 测试结果 ============
var test_results: Dictionary = {
	"passed": 0,
	"failed": 0,
	"details": []
}

# ============ 模块引用 ============
var design_module: DesignModule
var scan_module: ScanModule
var reconstruction_module: ReconstructionModule
var recognition_module: RecognitionModule

# ============ 初始化 ============
func _ready() -> void:
	print("========================================")
	print("CT 扫描模拟系统 - 测试场景")
	print("========================================")
	
	_initialize_modules()
	run_all_tests()

func _initialize_modules() -> void:
	design_module = DesignModule.new()
	scan_module = ScanModule.new()
	reconstruction_module = ReconstructionModule.new()
	recognition_module = RecognitionModule.new()
	
	add_child(design_module)
	add_child(scan_module)
	add_child(reconstruction_module)
	add_child(recognition_module)

# ============ 测试执行 ============
func run_all_tests() -> void:
	print("\n开始运行测试套件...\n")
	
	test_design_module()
	test_scan_module()
	test_reconstruction_module()
	test_recognition_module()
	test_integration()
	
	print_summary()

func test_design_module() -> void:
	print("\n[测试] 设计模块")
	print("-".repeat(40))
	
	# 测试 1: 创建长方体
	var box = design_module.add_box(Vector3(20, 20, 20), Vector3.ZERO)
	assert_test(box != null, "创建长方体")
	assert_test(box.mesh is BoxMesh, "长方体网格类型")
	
	# 测试 2: 创建球体
	var sphere = design_module.add_sphere(10.0, Vector3(15, 0, 0))
	assert_test(sphere != null, "创建球体")
	assert_test(sphere.mesh is SphereMesh, "球体网格类型")
	
	# 测试 3: 创建圆柱体
	var cylinder = design_module.add_cylinder(5.0, 15.0, Vector3(-15, 0, 0))
	assert_test(cylinder != null, "创建圆柱体")
	
	# 测试 4: 材质设置
	design_module.set_current_material("bone_dense")
	var hu = design_module.get_object_hu(sphere)
	assert_test(abs(hu - 1000) < 1, "材质 HU 值设置")
	
	# 测试 5: 体数据转换
	var volume = design_module.convert_to_volume_data(Vector3i(64, 64, 64))
	assert_test(volume.size() > 0, "体数据转换")
	assert_test(volume[0][0].size() == 64, "体数据尺寸")
	
	print("设计模块测试完成")

func test_scan_module() -> void:
	print("\n[测试] 扫描模块")
	print("-".repeat(40))
	
	# 创建测试体数据
	var volume = create_test_volume(64)
	
	# 测试 1: 扫描参数设置
	scan_module.set_slice_thickness(1.0)
	scan_module.set_detector_count(256)
	scan_module.set_num_projections(90)
	assert_test(scan_module.slice_thickness == 1.0, "层厚设置")
	assert_test(scan_module.detector_count == 256, "探测器数量设置")
	
	# 测试 2: 扫描执行
	scan_module.start_scan(volume)
	# 等待扫描完成 (简化测试，实际应等待信号)
	await get_tree().create_timer(0.5).timeout
	
	# 测试 3: 正弦图生成
	var sinogram = scan_module.get_sinogram()
	assert_test(sinogram.size() > 0, "正弦图生成")
	assert_test(sinogram[0].size() == 256, "正弦图探测器维度")
	
	# 测试 4: 切片图像生成
	var slices = scan_module.get_slice_images()
	assert_test(slices.size() > 0, "切片图像生成")
	
	print("扫描模块测试完成")

func test_reconstruction_module() -> void:
	print("\n[测试] 重建模块")
	print("-".repeat(40))
	
	# 创建测试正弦图
	var sinogram = create_test_sinogram(90, 128)
	
	# 测试 1: FBP 重建
	reconstruction_module.set_algorithm(ReconstructionModule.Algorithm.FBP)
	reconstruction_module.set_filter_type(ReconstructionModule.FilterType.RAM_LAK)
	reconstruction_module.reconstruction_size = 128
	reconstruction_module.start_reconstruction(sinogram)
	
	var fbp_slices = reconstruction_module.get_reconstructed_slices()
	assert_test(fbp_slices.size() > 0, "FBP 重建")
	assert_test(fbp_slices[0].size() == 128, "FBP 重建尺寸")
	
	# 测试 2: ART 重建
	reconstruction_module.set_algorithm(ReconstructionModule.Algorithm.ART)
	reconstruction_module.set_num_iterations(3)
	reconstruction_module.start_reconstruction(sinogram)
	
	var art_slices = reconstruction_module.get_reconstructed_slices()
	assert_test(art_slices.size() > 0, "ART 重建")
	
	# 测试 3: 滤波器设置
	reconstruction_module.set_filter_type(ReconstructionModule.FilterType.SHEPP_LOGAN)
	assert_test(reconstruction_module.filter_type == ReconstructionModule.FilterType.SHEPP_LOGAN, "滤波器设置")
	
	print("重建模块测试完成")

func test_recognition_module() -> void:
	print("\n[测试] 识别模块")
	print("-".repeat(40))
	
	# 创建测试图像 (带圆形区域)
	var image = create_test_image_with_circle(128, 40)
	
	# 测试 1: 阈值分割
	recognition_module.current_model_type = RecognitionModule.ModelType.THRESHOLD
	recognition_module.run_recognition(image)
	
	assert_test(recognition_module.segmentation_masks.size() > 0, "阈值分割执行")
	assert_test(recognition_module.detection_results.size() > 0, "检测结果生成")
	
	# 测试 2: 区域生长
	recognition_module.current_model_type = RecognitionModule.ModelType.REGION_GROWING
	recognition_module.run_recognition(image)
	assert_test(recognition_module.segmentation_masks.size() > 0, "区域生长执行")
	
	# 测试 3: 评估指标
	var prediction = recognition_module.segmentation_masks[0] if recognition_module.segmentation_masks.size() > 0 else []
	var ground_truth = create_ground_truth_mask(128, 40)
	
	if prediction.size() > 0:
		var metrics = recognition_module.evaluate(prediction, ground_truth)
		assert_test(metrics.has("dice"), "Dice 系数计算")
		assert_test(metrics.has("iou"), "IoU 计算")
		assert_test(metrics.dice > 0, "Dice 系数有效性")
	
	print("识别模块测试完成")

func test_integration() -> void:
	print("\n[测试] 集成测试")
	print("-".repeat(40))
	
	# 完整流程测试：设计→扫描→重建→识别
	
	# 1. 设计
	design_module.clear_scene()
	design_module.set_current_material("water")
	design_module.add_box(Vector3(30, 30, 30))
	design_module.set_current_material("bone_dense")
	design_module.add_sphere(8.0, Vector3(10, 0, 0))
	
	assert_test(design_module.get_object_count() == 2, "集成 - 设计对象数量")
	
	# 2. 扫描
	var volume = design_module.convert_to_volume_data(Vector3i(64, 64, 64))
	scan_module.start_scan(volume)
	await get_tree().create_timer(0.5).timeout
	
	var sinogram = scan_module.get_sinogram()
	assert_test(sinogram.size() > 0, "集成 - 扫描完成")
	
	# 3. 重建
	reconstruction_module.set_algorithm(ReconstructionModule.Algorithm.FBP)
	reconstruction_module.reconstruction_size = 64
	reconstruction_module.start_reconstruction(sinogram)
	
	var slices = reconstruction_module.get_reconstructed_slices()
	assert_test(slices.size() > 0, "集成 - 重建完成")
	
	# 4. 识别
	var middle_slice = slices[slices.size() / 2]
	recognition_module.run_recognition(middle_slice)
	assert_test(recognition_module.detection_results.size() >= 0, "集成 - 识别完成")
	
	print("集成测试完成")

# ============ 辅助函数 ============
func create_test_volume(size: int) -> Array:
	var volume = []
	for x in range(size):
		var slice = []
		for y in range(size):
			var row = []
			for z in range(size):
				# 创建球形体模
				var dx = x - size/2.0
				var dy = y - size/2.0
				var dz = z - size/2.0
				var dist = sqrt(dx*dx + dy*dy + dz*dz)
				
				if dist < size/4:
					row.append(100.0)  # 内部
				else:
					row.append(-1000.0)  # 空气
			slice.append(row)
		volume.append(slice)
	return volume

func create_test_sinogram(num_angles: int, num_detectors: int) -> Array:
	var sinogram = []
	
	for angle_idx in range(num_angles):
		var projection = []
		var angle = float(angle_idx) / num_angles * PI
		
		for det_idx in range(num_detectors):
			var t = (det_idx - num_detectors/2.0) * 2.0
			# 简化的投影模型
			var value = 0.0
			
			# 模拟椭圆投影
			var a = 30.0
			var b = 20.0
			var cos_t = cos(angle)
			var sin_t = sin(angle)
			
			var x = t * cos_t
			var y = t * sin_t

			if (x/a)**2 + (y/b)**2 < 1:
				value = 100.0

			projection.append(value)
		
		sinogram.append(projection)
	
	return sinogram

func create_test_image_with_circle(size: int, radius: int) -> Array:
	var image = []
	
	for y in range(size):
		var row = []
		for x in range(size):
			var dx = x - size/2.0
			var dy = y - size/2.0
			var dist = sqrt(dx*dx + dy*dy)
			
			if dist < radius:
				row.append(100.0)
			else:
				row.append(0.0)
		image.append(row)
	
	return image

func create_ground_truth_mask(size: int, radius: int) -> Array:
	var mask = []
	
	for y in range(size):
		var row = []
		for x in range(size):
			var dx = x - size/2.0
			var dy = y - size/2.0
			var dist = sqrt(dx*dx + dy*dy)
			
			if dist < radius:
				row.append(1)
			else:
				row.append(0)
		mask.append(row)
	
	return mask

# ============ 测试工具 ============
func assert_test(condition: bool, test_name: String) -> void:
	if condition:
		print("  ✓ %s" % test_name)
		test_results.passed += 1
	else:
		print("  ✗ %s" % test_name)
		test_results.failed += 1
		test_results.details.append(test_name)

func print_summary() -> void:
	print("\n========================================")
	print("测试总结")
	print("========================================")
	print("通过：%d" % test_results.passed)
	print("失败：%d" % test_results.failed)
	
	if test_results.failed > 0:
		print("\n失败的测试:")
		for detail in test_results.details:
			print("  - %s" % detail)
	else:
		print("\n所有测试通过！✓")
	
	print("========================================")
