extends Node
## 实验管理器 - 科研级实验管理与可复现性系统
## Experiment Manager - Research-grade experiment management and reproducibility system
##
## 功能：
## - 实验项目创建与唯一 ID 生成
## - 参数自动记录（扫描/算法/硬件）
## - 批量参数实验
## - 实验日志导出（JSON/CSV）
## - 结果可视化对比
##
## 数学原理：
## 实验 ID 生成基于时间戳 + 随机数的 SHA256 哈希：
## experiment_id = SHA256(timestamp + random_bytes)[0:12]
##
## 复杂度分析：
## - 时间复杂度：O(1) 创建实验，O(n) 批量实验
## - 空间复杂度：O(n*m) n 为实验数，m 为平均参数量

class_name ExperimentManagerService

# ============ 信号定义 ============
signal experiment_created(experiment_id: String)
signal experiment_completed(experiment_id: String, results: Dictionary)
signal batch_experiment_progress(current: int, total: int, current_experiment: String)
signal batch_experiment_completed(results: Array)

# ============ 实验状态枚举 ============
enum ExperimentStatus {
	PENDING,     # 待执行
	RUNNING,     # 执行中
	COMPLETED,   # 已完成
	FAILED,      # 失败
	CANCELLED    # 已取消
}

# ============ 实验数据结构 ============
class Experiment:
	var id: String
	var name: String
	var description: String
	var created_at: Dictionary
	var status: ExperimentStatus = ExperimentStatus.PENDING
	
	# 实验参数
	var scan_parameters: Dictionary = {}
	var reconstruction_parameters: Dictionary = {}
	var recognition_parameters: Dictionary = {}
	
	# 实验结果
	var results: Dictionary = {}
	var metrics: Dictionary = {}
	
	# 元数据
	var hardware_info: Dictionary = {}
	var software_versions: Dictionary = {}
	var notes: String = ""
	
	# 文件路径
	var data_dir: String = ""
	var log_file: String = ""
	var results_file: String = ""
	
	func to_dict() -> Dictionary:
		return {
			"id": id,
			"name": name,
			"description": description,
			"created_at": created_at,
			"status": status,
			"scan_parameters": scan_parameters,
			"reconstruction_parameters": reconstruction_parameters,
			"recognition_parameters": recognition_parameters,
			"results": results,
			"metrics": metrics,
			"hardware_info": hardware_info,
			"software_versions": software_versions,
			"notes": notes,
			"data_dir": data_dir,
			"log_file": log_file,
			"results_file": results_file
		}
	
	func from_dict(data: Dictionary) -> void:
		id = data.get("id", "")
		name = data.get("name", "")
		description = data.get("description", "")
		created_at = data.get("created_at", {})
		status = data.get("status", ExperimentStatus.PENDING)
		scan_parameters = data.get("scan_parameters", {})
		reconstruction_parameters = data.get("reconstruction_parameters", {})
		recognition_parameters = data.get("recognition_parameters", {})
		results = data.get("results", {})
		metrics = data.get("metrics", {})
		hardware_info = data.get("hardware_info", {})
		software_versions = data.get("software_versions", {})
		notes = data.get("notes", "")
		data_dir = data.get("data_dir", "")
		log_file = data.get("log_file", "")
		results_file = data.get("results_file", "")

# ============ 成员变量 ============
var experiments: Dictionary = {}  # experiment_id -> Experiment
var current_experiment: Experiment = null
var experiment_counter: int = 0

# 实验配置
var base_data_dir: String = "user://experiments/"
var auto_save: bool = true
var log_level: int = 1  # 0=DEBUG, 1=INFO, 2=WARNING, 3=ERROR

# ============ 初始化 ============
func _ready() -> void:
	_ensure_directories()
	_collect_hardware_info()

# ============ 实验创建 ============
## 创建新实验
## name: 实验名称
## description: 实验描述
## 返回：实验 ID
func create_experiment(name: String, description: String = "") -> String:
	var experiment = Experiment.new()
	experiment.id = _generate_experiment_id()
	experiment.name = name
	experiment.description = description
	experiment.created_at = Time.get_datetime_dict_from_system()
	experiment.data_dir = "%s%s/" % [base_data_dir, experiment.id]
	experiment.log_file = experiment.data_dir + "experiment.log"
	experiment.results_file = experiment.data_dir + "results.json"
	
	# 收集软件版本信息
	experiment.software_versions = _collect_software_versions()
	experiment.hardware_info = _get_hardware_info()
	
	# 创建实验目录
	_create_experiment_directory(experiment.data_dir)
	
	# 保存实验
	experiments[experiment.id] = experiment
	current_experiment = experiment
	
	# 记录实验创建
	_log_experiment(experiment, "Experiment created")
	
	experiment_created.emit(experiment.id)
	_print("实验已创建：%s (ID: %s)" % [name, experiment.id])
	
	return experiment.id

## 生成唯一实验 ID
## 使用 SHA256 哈希前 12 位
func _generate_experiment_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system() * 1000)
	var random_str = str(randi())
	var hash_input = timestamp + random_str
	
	# 简化哈希（实际应该用 SHA256）
	var hash = hash_input.hash()
	var id = "%012x" % abs(hash)
	
	experiment_counter += 1
	return "EXP_%s_%03d" % [id, experiment_counter]

## 加载已有实验
func load_experiment(experiment_id: String) -> Experiment:
	var experiment = experiments.get(experiment_id)
	if experiment:
		current_experiment = experiment
		_print("实验已加载：%s" % experiment_id)
	return experiment

## 删除实验
func delete_experiment(experiment_id: String) -> bool:
	if not experiments.has(experiment_id):
		return false
	
	var experiment = experiments[experiment_id]
	
	# 删除实验目录
	var dir = DirAccess.open(experiment.data_dir)
	if dir:
		_delete_directory_recursive(experiment.data_dir)
	
	experiments.erase(experiment_id)
	_print("实验已删除：%s" % experiment_id)
	return true

# ============ 参数管理 ============
## 设置扫描参数
func set_scan_parameters(params: Dictionary) -> void:
	if current_experiment:
		current_experiment.scan_parameters = params
		_log_experiment(current_experiment, "Scan parameters set: " + str(params))

## 设置重建参数
func set_reconstruction_parameters(params: Dictionary) -> void:
	if current_experiment:
		current_experiment.reconstruction_parameters = params
		_log_experiment(current_experiment, "Reconstruction parameters set: " + str(params))

## 设置识别参数
func set_recognition_parameters(params: Dictionary) -> void:
	if current_experiment:
		current_experiment.recognition_parameters = params
		_log_experiment(current_experiment, "Recognition parameters set: " + str(params))

## 获取当前实验参数
func get_experiment_parameters() -> Dictionary:
	if not current_experiment:
		return {}
	
	return {
		"scan": current_experiment.scan_parameters,
		"reconstruction": current_experiment.reconstruction_parameters,
		"recognition": current_experiment.recognition_parameters
	}

# ============ 结果记录 ============
## 记录实验结果
func record_results(metrics: Dictionary, data: Dictionary = {}) -> void:
	if not current_experiment:
		push_error("No active experiment")
		return
	
	current_experiment.metrics = metrics
	current_experiment.results = data
	current_experiment.status = ExperimentStatus.COMPLETED
	
	# 保存结果
	_save_experiment_results(current_experiment)
	
	# 记录完成
	_log_experiment(current_experiment, "Experiment completed with metrics: " + str(metrics))
	
	experiment_completed.emit(current_experiment.id, current_experiment.results)
	_print("实验完成：%s, 指标：%s" % [current_experiment.id, str(metrics)])

## 记录中间结果
func record_intermediate_result(key: String, value: Variant) -> void:
	if current_experiment:
		current_experiment.results[key] = value
		if auto_save:
			_save_experiment_results(current_experiment)

# ============ 批量实验 ============
## 运行批量实验
## parameter_sets: 参数集合数组
## experiment_func: 实验函数 Callable
func run_batch_experiments(parameter_sets: Array, experiment_func: Callable) -> Array:
	var results = []
	var total = parameter_sets.size()
	
	_print("开始批量实验，共 %d 组参数" % total)
	
	for i in range(total):
		var params = parameter_sets[i]
		
		# 创建实验
		var exp_name = "Batch_%03d" % (i + 1)
		var exp_id = create_experiment(exp_name, "Batch experiment %d/%d" % [i + 1, total])
		
		# 更新进度
		batch_experiment_progress.emit(i + 1, total, exp_id)
		
		# 设置参数
		if params.has("scan"):
			set_scan_parameters(params.scan)
		if params.has("reconstruction"):
			set_reconstruction_parameters(params.reconstruction)
		if params.has("recognition"):
			set_recognition_parameters(params.recognition)
		
		# 执行实验
		var start_time = Time.get_ticks_msec()
		var exp_result = {}
		
		# 调用实验函数
		var result = experiment_func.call(params)
		
		var duration = Time.get_ticks_msec() - start_time
		
		# 记录结果
		record_results({
			"duration_ms": duration,
			"batch_index": i
		}, result)
		
		results.append({
			"experiment_id": exp_id,
			"parameters": params,
			"results": result,
			"duration_ms": duration
		})
	
	batch_experiment_completed.emit(results)
	_print("批量实验完成，共 %d 组" % total)
	
	return results

## 从 CSV 导入批量实验参数
func import_batch_parameters_from_csv(csv_path: String) -> Array:
	var file = FileAccess.open(csv_path, FileAccess.READ)
	if not file:
		push_error("无法打开 CSV 文件：%s" % csv_path)
		return []
	
	var parameter_sets = []
	var header = []
	var line_num = 0
	
	while not file.eof_reached():
		var line = file.get_line().strip_edges()
		if line.is_empty():
			continue
		
		var values = line.split(",")
		
		if line_num == 0:
			# 读取表头
			header = values
		else:
			# 解析参数
			var params = {}
			for i in range(header.size()):
				var key = header[i].strip_edges()
				var value = values[i].strip_edges() if i < values.size() else ""
				
				# 尝试转换为数字
				if value.is_valid_float():
					value = value.to_float()
				elif value.is_valid_int():
					value = value.to_int()
				
				# 解析嵌套键（如 scan.thickness）
				if "." in key:
					var parts = key.split(".")
					var category = parts[0]
					var param = parts[1]
					if not params.has(category):
						params[category] = {}
					params[category][param] = value
				else:
					params[key] = value
			
			parameter_sets.append(params)
		
		line_num += 1
	
	file.close()
	_print("从 CSV 导入 %d 组参数" % parameter_sets.size())
	
	return parameter_sets

# ============ 导出功能 ============
## 导出实验结果为 JSON
func export_results_to_json(experiment_id: String = "") -> String:
	var exp = current_experiment
	if experiment_id != "":
		exp = experiments.get(experiment_id)
	
	if not exp:
		return ""
	
	var json = JSON.stringify(exp.to_dict(), "  ")
	var file = FileAccess.open(exp.results_file, FileAccess.WRITE)
	if file:
		file.store_string(json)
		file.close()
		return exp.results_file
	
	return ""

## 导出实验结果为 CSV
func export_results_to_csv(output_path: String) -> String:
	var file = FileAccess.open(output_path, FileAccess.WRITE)
	if not file:
		return ""
	
	# 收集所有指标键
	var all_metric_keys = {}
	for exp in experiments.values():
		for key in exp.metrics.keys():
			all_metric_keys[key] = true
	
	var metric_keys = all_metric_keys.keys()
	
	# 写入表头
	var header = ["experiment_id", "name", "created_at", "status", "duration_ms"]
	header.append_array(metric_keys)
	file.store_line(",".join(header))
	
	# 写入数据
	for exp in experiments.values():
		var row = [
			exp.id,
			exp.name,
			_format_datetime(exp.created_at),
			str(exp.status),
			str(exp.metrics.get("duration_ms", 0))
		]
		
		for key in metric_keys:
			row.append(str(exp.metrics.get(key, "")))
		
		file.store_line(",".join(row))
	
	file.close()
	_print("结果已导出到 CSV: %s" % output_path)
	return output_path

## 导出实验日志
func export_experiment_log(experiment_id: String = "") -> String:
	var exp = current_experiment
	if experiment_id != "":
		exp = experiments.get(experiment_id)
	
	if not exp:
		return ""
	
	var log_content = ""
	log_content += "Experiment Log\n"
	log_content += "==============\n\n"
	log_content += "ID: %s\n" % exp.id
	log_content += "Name: %s\n" % exp.name
	log_content += "Description: %s\n" % exp.description
	log_content += "Created: %s\n\n" % _format_datetime(exp.created_at)
	
	log_content += "Scan Parameters:\n%s\n\n" % _format_dict(exp.scan_parameters)
	log_content += "Reconstruction Parameters:\n%s\n\n" % _format_dict(exp.reconstruction_parameters)
	log_content += "Recognition Parameters:\n%s\n\n" % _format_dict(exp.recognition_parameters)
	
	log_content += "Results:\n%s\n\n" % _format_dict(exp.results)
	log_content += "Metrics:\n%s\n\n" % _format_dict(exp.metrics)
	
	log_content += "Hardware Info:\n%s\n\n" % _format_dict(exp.hardware_info)
	log_content += "Software Versions:\n%s\n\n" % _format_dict(exp.software_versions)
	
	if exp.notes != "":
		log_content += "Notes:\n%s\n" % exp.notes
	
	var file = FileAccess.open(exp.log_file, FileAccess.WRITE)
	if file:
		file.store_string(log_content)
		file.close()
		return exp.log_file
	
	return ""

# ============ 统计与对比 ============
## 获取实验统计
func get_experiment_statistics() -> Dictionary:
	var stats = {
		"total_experiments": experiments.size(),
		"by_status": {},
		"avg_duration_ms": 0,
		"total_duration_ms": 0
	}
	
	var duration_sum = 0
	var duration_count = 0
	
	for exp in experiments.values():
		# 按状态统计
		var status_name = ExperimentStatus.keys()[exp.status]
		stats.by_status[status_name] = stats.by_status.get(status_name, 0) + 1
		
		# 计算平均时间
		if exp.metrics.has("duration_ms"):
			duration_sum += exp.metrics.duration_ms
			duration_count += 1
	
	if duration_count > 0:
		stats.avg_duration_ms = duration_sum / duration_count
	stats.total_duration_ms = duration_sum
	
	return stats

## 对比多个实验
func compare_experiments(experiment_ids: Array) -> Dictionary:
	var comparison = {
		"experiments": [],
		"metrics_comparison": {},
		"best_results": {}
	}
	
	var all_metrics = {}
	
	for exp_id in experiment_ids:
		var exp = experiments.get(exp_id)
		if not exp:
			continue
		
		comparison.experiments.append({
			"id": exp.id,
			"name": exp.name,
			"metrics": exp.metrics
		})
		
		# 收集所有指标
		for key in exp.metrics.keys():
			if not all_metrics.has(key):
				all_metrics[key] = []
			all_metrics[key].append({
				"experiment_id": exp_id,
				"value": exp.metrics[key]
			})
	
	comparison.metrics_comparison = all_metrics

	# 找出最佳结果
	for metric_name in all_metrics.keys():
		var values = all_metrics[metric_name]
		var best = values[0]
		for v in values:
			# 对于误差类指标（越小越好）
			if "error" in metric_name.to_lower() or "mse" in metric_name.to_lower():
				if v.value < best.value:
					best = v
			# 对于质量类指标（越大越好）
			else:
				if v.value > best.value:
					best = v
		
		comparison.best_results[metric_name] = best
	
	return comparison

# ============ 内部方法 ============
func _ensure_directories() -> void:
	var dir = DirAccess.open("user://")
	if dir:
		if not dir.dir_exists(base_data_dir):
			dir.make_dir(base_data_dir)

func _create_experiment_directory(path: String) -> void:
	var dir = DirAccess.open("user://")
	if dir and not dir.dir_exists(path):
		dir.make_dir_recursive(path)

func _delete_directory_recursive(path: String) -> void:
	var dir = DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if dir.current_is_dir():
				_delete_directory_recursive(path + "/" + file_name)
			else:
				dir.remove(file_name)
			file_name = dir.get_next()
		dir.remove(path)

func _collect_hardware_info() -> void:
	pass  # 在 _get_hardware_info 中实现

func _get_hardware_info() -> Dictionary:
	return {
		"platform": OS.get_name(),
		"processor_count": OS.get_processor_count()
	}

func _collect_software_versions() -> Dictionary:
	return {
		"godot_version": Engine.get_version_info(),
		"timestamp": Time.get_datetime_string_from_system()
	}

func _log_experiment(experiment: Experiment, message: String) -> void:
	if experiment.log_file.is_empty():
		return
	
	var timestamp = Time.get_datetime_string_from_system()
	var log_line = "[%s] %s\n" % [timestamp, message]
	
	var file = FileAccess.open(experiment.log_file, FileAccess.READ_WRITE)
	if file:
		file.seek_end()
		file.store_string(log_line)
		file.close()

func _save_experiment_results(experiment: Experiment) -> void:
	if experiment.results_file.is_empty():
		return
	
	var json = JSON.stringify(experiment.to_dict(), "  ")
	var file = FileAccess.open(experiment.results_file, FileAccess.WRITE)
	if file:
		file.store_string(json)
		file.close()

func _format_datetime(dt: Dictionary) -> String:
	if dt.is_empty():
		return ""
	return "%04d-%02d-%02d %02d:%02d:%02d" % [
		dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second
	]

func _format_dict(d: Dictionary) -> String:
	var lines = []
	for key in d.keys():
		lines.append("  %s: %s" % [key, str(d[key])])
	return "\n".join(lines)

func _print(message: String) -> void:
	print("[Experiment] %s" % message)

# ============ 工具方法 ============
## 获取当前实验
func get_current_experiment() -> Experiment:
	return current_experiment

## 获取所有实验
func get_all_experiments() -> Array:
	return experiments.values()

## 清空所有实验
func clear_all_experiments() -> void:
	experiments.clear()
	current_experiment = null
	experiment_counter = 0
