class_name VerificationModule
extends Node
## 测试验证流程子系统
## 功能：流程自动化、日志记录、结果对比、报告生成

# ============ 信号定义 ============
signal workflow_started()
signal workflow_stage_changed(stage: String, progress: float)
signal workflow_completed(results: Dictionary)
signal workflow_failed(stage: String, error: String)
signal comparison_ready(comparison_data: Dictionary)
signal report_generated(path: String)

# ============ 工作流阶段 ============
enum WorkflowStage {
	INIT,
	DESIGN,
	SCAN,
	RECONSTRUCT,
	RECOGNIZE,
	EVALUATE,
	REPORT,
	COMPLETE
}

# ============ 成员变量 ============
var current_stage: WorkflowStage = WorkflowStage.INIT
var workflow_running: bool = false
var workflow_results: Dictionary = {}
var comparison_data: Dictionary = {}

# 工作流配置
var workflow_config: Dictionary = {
	"auto_save": true,
	"generate_report": true,
	"compare_algorithms": true,
	"algorithms_to_compare": ["FBP", "ART"]
}

# 模块引用
var design_module: DesignModule
var scan_module: ScanModule
var reconstruction_module: ReconstructionModule
var recognition_module: RecognitionModule

# ============ 初始化 ============
func _ready() -> void:
	pass

# ============ 模块初始化 ============
## 初始化所有模块引用
func initialize_modules() -> void:
	design_module = get_node_or_null("/root/GlobalState/DesignModule")
	if not design_module:
		design_module = DesignModule.new()
		get_node_or_null("/root/GlobalState").add_child(design_module)
	
	scan_module = get_node_or_null("/root/GlobalState/ScanModule")
	if not scan_module:
		scan_module = ScanModule.new()
		get_node_or_null("/root/GlobalState").add_child(scan_module)
	
	reconstruction_module = get_node_or_null("/root/GlobalState/ReconstructionModule")
	if not reconstruction_module:
		reconstruction_module = ReconstructionModule.new()
		get_node_or_null("/root/GlobalState").add_child(reconstruction_module)
	
	recognition_module = get_node_or_null("/root/GlobalState/RecognitionModule")
	if not recognition_module:
		recognition_module = RecognitionModule.new()
		get_node_or_null("/root/GlobalState").add_child(recognition_module)

# ============ 一键式工作流 ============
## 执行完整工作流
## 设计→扫描→重建→识别→评估→报告
func run_full_workflow(config: Dictionary = {}) -> void:
	if workflow_running:
		print("WARNING:", "工作流正在运行中", "VERIFICATION")
		return
	
	workflow_running = true
	workflow_results = {}
	current_stage = WorkflowStage.INIT
	
	# 合并配置
	for key in config:
		workflow_config[key] = config[key]
	
	workflow_started.emit()
	print("INFO:", "开始完整工作流", "VERIFICATION")
	
	# 阶段 1: 设计
	await _run_design_stage()
	if not workflow_running:
		return
	
	# 阶段 2: 扫描
	await _run_scan_stage()
	if not workflow_running:
		return
	
	# 阶段 3: 重建
	await _run_reconstruction_stage()
	if not workflow_running:
		return
	
	# 阶段 4: 识别
	await _run_recognition_stage()
	if not workflow_running:
		return
	
	# 阶段 5: 评估
	await _run_evaluation_stage()
	if not workflow_running:
		return
	
	# 阶段 6: 报告
	if workflow_config.generate_report:
		await _run_report_stage()
	
	workflow_running = false
	current_stage = WorkflowStage.COMPLETE
	workflow_completed.emit(workflow_results)
	print("INFO:", "工作流完成", "VERIFICATION")

## 设计阶段
func _run_design_stage() -> void:
	current_stage = WorkflowStage.DESIGN
	workflow_stage_changed.emit("DESIGN", 0.0)
	
	print("INFO:", "阶段 1/5: 设计", "VERIFICATION")
	
	# 检查场景是否有对象
	if design_module.is_scene_empty():
		# 创建测试模型：立方体 + 球体
		_create_test_model()
	
	# 获取场景统计
	var stats = design_module.get_scene_statistics()
	workflow_results.design = {
		"num_objects": stats.total_objects,
		"bounds": str(stats.bounds),
		"by_type": stats.by_type
	}
	
	workflow_stage_changed.emit("DESIGN", 1.0)
	await get_tree().create_timer(0.1).timeout

## 扫描阶段
func _run_scan_stage() -> void:
	current_stage = WorkflowStage.SCAN
	workflow_stage_changed.emit("SCAN", 0.0)
	
	print("INFO:", "阶段 2/5: 扫描", "VERIFICATION")
	
	# 将设计转换为体数据
	var volume_data = design_module.convert_to_volume_data()
	
	# 开始扫描
	var scan_params = scan_module.get_scan_parameters()
	scan_module.start_scan(volume_data)
	
	# 等待扫描完成 (实际实现需要信号连接)
	await get_tree().create_timer(1.0).timeout
	
	var sinogram = scan_module.get_sinogram()
	workflow_results.scan = {
		"parameters": scan_params,
		"num_slices": sinogram.size(),
		"sinogram_size": sinogram[0].size() if sinogram.size() > 0 else 0
	}
	
	workflow_stage_changed.emit("SCAN", 1.0)
	await get_tree().create_timer(0.1).timeout

## 重建阶段
func _run_reconstruction_stage() -> void:
	current_stage = WorkflowStage.RECONSTRUCT
	workflow_stage_changed.emit("RECONSTRUCT", 0.0)
	
	print("INFO:", "阶段 3/5: 重建", "VERIFICATION")
	
	var sinogram = scan_module.get_sinogram()
	
	if workflow_config.compare_algorithms:
		# 多算法对比
		var results = reconstruction_module.compare_algorithms(
			sinogram, 
			_get_algorithm_enums(workflow_config.algorithms_to_compare)
		)
		workflow_results.reconstruction = {
			"comparison": true,
			"algorithms": results.keys()
		}
		comparison_data = results
	else:
		# 单算法重建
		reconstruction_module.start_reconstruction(sinogram)
		await get_tree().create_timer(1.0).timeout
		
		workflow_results.reconstruction = {
			"algorithm": reconstruction_module.get_parameters().algorithm,
			"num_slices": reconstruction_module.get_reconstructed_slices().size()
		}
	
	workflow_stage_changed.emit("RECONSTRUCT", 1.0)
	await get_tree().create_timer(0.1).timeout

## 识别阶段
func _run_recognition_stage() -> void:
	current_stage = WorkflowStage.RECOGNIZE
	workflow_stage_changed.emit("RECOGNIZE", 0.0)
	
	print("INFO:", "阶段 4/5: 识别", "VERIFICATION")
	
	var slices = reconstruction_module.get_reconstructed_slices()
	if slices.is_empty():
		slices = scan_module.get_slice_images()
	
	if slices.size() > 0:
		# 对中间切片进行识别
		var middle_slice = slices[slices.size() / 2]
		recognition_module.run_recognition(middle_slice)
		
		workflow_results.recognition = {
			"model_type": recognition_module._get_model_name(),
			"num_detections": recognition_module.detection_results.size()
		}
	
	workflow_stage_changed.emit("RECOGNIZE", 1.0)
	await get_tree().create_timer(0.1).timeout

## 评估阶段
func _run_evaluation_stage() -> void:
	current_stage = WorkflowStage.EVALUATE
	workflow_stage_changed.emit("EVALUATE", 0.0)
	
	print("INFO:", "阶段 5/5: 评估", "VERIFICATION")
	
	# 生成 ground truth (从设计数据)
	var gt_mask = _generate_ground_truth_mask()
	var prediction = recognition_module.segmentation_masks[0] if recognition_module.segmentation_masks.size() > 0 else []
	
	if prediction.size() > 0 and gt_mask.size() > 0:
		var metrics = recognition_module.evaluate(prediction, gt_mask)
		workflow_results.evaluation = metrics
	
	workflow_stage_changed.emit("EVALUATE", 1.0)
	await get_tree().create_timer(0.1).timeout

## 报告阶段
func _run_report_stage() -> void:
	current_stage = WorkflowStage.REPORT
	workflow_stage_changed.emit("REPORT", 0.0)
	
	print("INFO:", "生成报告", "VERIFICATION")
	
	var report_path = generate_report()
	workflow_results.report_path = report_path
	
	workflow_stage_changed.emit("REPORT", 1.0)

# ============ 结果对比 ============
## 对比不同算法的结果
func compare_results(algorithm_results: Dictionary) -> Dictionary:
	comparison_data = {}
	
	var algorithms = algorithm_results.keys()
	if algorithms.size() < 2:
		return comparison_data
	
	# 计算对比指标
	var reference = algorithm_results[algorithms[0]]
	
	for i in range(1, algorithms.size()):
		var algo = algorithms[i]
		var result = algorithm_results[algo]
		
		# 计算与参考的差异
		var diff = _calculate_difference(reference, result)
		comparison_data[algo] = diff
	
	comparison_ready.emit(comparison_data)
	return comparison_data

func _calculate_difference(ref: Dictionary, other: Dictionary) -> Dictionary:
	# 简化差异计算
	return {
		"duration_diff": other.get("duration_ms", 0) - ref.get("duration_ms", 0),
		"quality_diff": 0.0  # 需要实际图像质量指标
	}

## 可视化对比
func visualize_comparison() -> Array:
	var visualizations = []
	
	for algo in comparison_data:
		var viz = {
			"algorithm": algo,
			"data": comparison_data[algo],
			"image": null  # 对比图像
		}
		visualizations.append(viz)
	
	return visualizations

# ============ 报告生成 ============
## 生成完整报告
func generate_report(format: String = "html") -> String:
	var timestamp = Time.get_datetime_string_from_system(false, true)
	var report_dir = "user://reports/"
	
	# 创建目录
	var dir = DirAccess.open("user://")
	if not dir.dir_exists(report_dir):
		dir.make_dir(report_dir)
	
	var filepath = "%s/report_%s.%s" % [report_dir, timestamp, format]
	
	var content = ""
	match format:
		"html":
			content = _generate_html_report()
		"json":
			content = JSON.stringify(workflow_results, "  ")
		"markdown":
			content = _generate_markdown_report()
	
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if file:
		file.store_string(content)
		file.close()
		
		report_generated.emit(filepath)
		print("INFO:", "报告已生成：%s" % filepath, "VERIFICATION")
		return filepath
	
	return ""

func _generate_html_report() -> String:
	var timestamp = Time.get_datetime_string_from_system(false, true)
	var html = """
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>CT 扫描模拟与算法验证报告</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        h1 { color: #333; }
        h2 { color: #666; border-bottom: 1px solid #ccc; }
        table { border-collapse: collapse; width: 100%; margin: 20px 0; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #4CAF50; color: white; }
        .metric { color: #2196F3; font-weight: bold; }
        .timestamp { color: #999; font-size: 0.9em; }
    </style>
</head>
<body>
    <h1>CT 扫描模拟与算法验证报告</h1>
    <p class="timestamp">生成时间：%s</p>
    
    <h2>1. 设计阶段</h2>
    <table>
        <tr><th>指标</th><th>值</th></tr>
        <tr><td>对象数量</td><td>%d</td></tr>
        <tr><td>场景边界</td><td>%s</td></tr>
    </table>
    
    <h2>2. 扫描阶段</h2>
    <table>
        <tr><th>参数</th><th>值</th></tr>
        <tr><td>层厚</td><td>%.2f mm</td></tr>
        <tr><td>探测器数量</td><td>%d</td></tr>
        <tr><td>切片数量</td><td>%d</td></tr>
    </table>
    
    <h2>3. 重建阶段</h2>
    <table>
        <tr><th>算法</th><th>值</th></tr>
        <tr><td>算法类型</td><td>%s</td></tr>
    </table>
    
    <h2>4. 评估指标</h2>
    <table>
        <tr><th>指标</th><th>值</th></tr>
        <tr><td>Dice 系数</td><td class="metric">%.4f</td></tr>
        <tr><td>IoU</td><td class="metric">%.4f</td></tr>
        <tr><td>准确率</td><td class="metric">%.4f</td></tr>
    </table>
</body>
</html>
""" % [
		timestamp,
		workflow_results.get("design", {}).get("num_objects", 0),
		workflow_results.get("design", {}).get("bounds", ""),
		workflow_results.get("scan", {}).get("parameters", {}).get("slice_thickness", 1.0),
		workflow_results.get("scan", {}).get("parameters", {}).get("detector_count", 512),
		workflow_results.get("scan", {}).get("num_slices", 0),
		workflow_results.get("reconstruction", {}).get("algorithm", "FBP"),
		workflow_results.get("evaluation", {}).get("dice", 0.0),
		workflow_results.get("evaluation", {}).get("iou", 0.0),
		workflow_results.get("evaluation", {}).get("accuracy", 0.0)
	]
	
	return html

func _generate_markdown_report() -> String:
	var timestamp = Time.get_datetime_string_from_system(false, true)
	var md = """# CT 扫描模拟与算法验证报告

生成时间：%s

## 1. 设计阶段

- 对象数量：%d
- 场景边界：%s

## 2. 扫描阶段

| 参数 | 值 |
|------|-----|
| 层厚 | %.2f mm |
| 探测器数量 | %d |
| 切片数量 | %d |

## 3. 重建阶段

- 算法类型：%s

## 4. 评估指标

| 指标 | 值 |
|------|-----|
| Dice 系数 | %.4f |
| IoU | %.4f |
| 准确率 | %.4f |
""" % [
		timestamp,
		workflow_results.get("design", {}).get("num_objects", 0),
		workflow_results.get("design", {}).get("bounds", ""),
		workflow_results.get("scan", {}).get("parameters", {}).get("slice_thickness", 1.0),
		workflow_results.get("scan", {}).get("parameters", {}).get("detector_count", 512),
		workflow_results.get("scan", {}).get("num_slices", 0),
		workflow_results.get("reconstruction", {}).get("algorithm", "FBP"),
		workflow_results.get("evaluation", {}).get("dice", 0.0),
		workflow_results.get("evaluation", {}).get("iou", 0.0),
		workflow_results.get("evaluation", {}).get("accuracy", 0.0)
	]
	
	return md

# ============ 测试模型创建 ============
## 创建测试模型 (立方体 + 球体)
func _create_test_model() -> void:
	if not design_module:
		design_module = DesignModule.new()
	
	# 添加立方体 (水密度)
	design_module.set_current_material("water")
	design_module.add_box(Vector3(40, 40, 40), Vector3.ZERO)
	
	# 添加球体 (骨密度)
	design_module.set_current_material("bone_dense")
	design_module.add_sphere(10.0, Vector3(15, 0, 0))
	
	print("INFO:", "测试模型已创建：立方体 (水) + 球体 (骨)", "VERIFICATION")

func _generate_ground_truth_mask() -> Array:
	# 从设计数据生成 ground truth
	var size = 256
	var mask = []
	
	for y in range(size):
		var row = []
		for x in range(size):
			# 简化的 ground truth：中心区域为 1
			var dx = x - size/2.0
			var dy = y - size/2.0
			var dist = sqrt(dx*dx + dy*dy)
			row.append(1 if dist < 50 else 0)
		mask.append(row)
	
	return mask

func _get_algorithm_enums(names: Array) -> Array:
	var enums = []
	var algo_names = ["FBP", "ART", "OSEM", "SIRT"]
	for name in names:
		for i in range(algo_names.size()):
			if algo_names[i] == name:
				enums.append(i)
	return enums

# ============ 日志管理 ============
## 获取工作流日志
func get_workflow_logs() -> Array:
	var logger = get_node_or_null("/root/GlobalState/Logger")
	if logger:
		return logger.get_logs_by_category("VERIFICATION")
	return []

## 导出工作流日志
func export_workflow_logs(_path: String) -> String:
	var logger = get_node_or_null("/root/GlobalState/Logger")
	if logger:
		return logger.export_logs("json")
	return ""

# ============ 工具方法 ============
## 停止工作流
func stop_workflow() -> void:
	workflow_running = false
	print("INFO:", "工作流已停止", "VERIFICATION")

## 重置工作流
func reset_workflow() -> void:
	workflow_running = false
	current_stage = WorkflowStage.INIT
	workflow_results = {}
	comparison_data = {}
	print("INFO:", "工作流已重置", "VERIFICATION")

## 获取当前阶段名称
func get_current_stage_name() -> String:
	var names = ["INIT", "DESIGN", "SCAN", "RECONSTRUCT", "RECOGNIZE", "EVALUATE", "REPORT", "COMPLETE"]
	return names[current_stage]

## 获取工作流状态
func get_workflow_status() -> Dictionary:
	return {
		"running": workflow_running,
		"stage": get_current_stage_name(),
		"results": workflow_results
	}
