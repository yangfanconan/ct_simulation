extends Node
## 日志记录器
## 负责记录系统运行日志、算法结果、操作历史等

class_name LoggerService

# ============ 信号定义 ============
signal log_entry_added(entry: Dictionary)
signal log_exported(path: String)

# ============ 枚举定义 ============
enum LogLevel {
	DEBUG,
	INFO,
	WARNING,
	ERROR,
	CRITICAL
}

# ============ 常量定义 ============
const LOG_LEVEL_NAMES = ["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"]
const MAX_LOG_ENTRIES = 10000
const LOG_FILE_PREFIX = "ct_simulation_log_"

# ============ 成员变量 ============
var log_entries: Array[Dictionary] = []
var current_log_file: String = ""
var auto_save: bool = true
var log_directory: String = "user://logs/"

# ============ 初始化 ============
func _ready() -> void:
	_ensure_log_directory()
	_start_new_log_file()

# ============ 日志记录方法 ============
## 记录调试日志
func debug(message: String, context: String = "") -> void:
	_log(LogLevel.DEBUG, message, context)

## 记录信息日志
func info(message: String, context: String = "") -> void:
	_log(LogLevel.INFO, message, context)

## 记录警告日志
func warning(message: String, context: String = "") -> void:
	_log(LogLevel.WARNING, message, context)

## 记录错误日志
func error(message: String, context: String = "") -> void:
	_log(LogLevel.ERROR, message, context)

## 记录严重错误日志
func critical(message: String, context: String = "") -> void:
	_log(LogLevel.CRITICAL, message, context)

## 记录工作流日志
func log_workflow(step: String, data: Dictionary = {}) -> void:
	var entry = {
		"level": LogLevel.INFO,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "WORKFLOW",
		"step": step,
		"data": data,
		"message": "工作流步骤：%s" % step
	}
	_add_entry(entry)

## 记录算法日志
func log_algorithm(algorithm_name: String, parameters: Dictionary, result: Dictionary = {}, duration: float = 0.0) -> void:
	var entry = {
		"level": LogLevel.INFO,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "ALGORITHM",
		"algorithm": algorithm_name,
		"parameters": parameters,
		"result_summary": _summarize_result(result),
		"duration_ms": duration,
		"message": "算法执行：%s, 耗时：%.2fms" % [algorithm_name, duration]
	}
	_add_entry(entry)

## 记录扫描日志
func log_scan(parameters: Dictionary, num_slices: int) -> void:
	var entry = {
		"level": LogLevel.INFO,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "SCAN",
		"parameters": parameters,
		"num_slices": num_slices,
		"message": "CT 扫描完成，生成 %d 层切片" % num_slices
	}
	_add_entry(entry)

## 记录重建日志
func log_reconstruction(algorithm: String, parameters: Dictionary, success: bool, error_msg: String = "") -> void:
	var level = LogLevel.INFO if success else LogLevel.ERROR
	var entry = {
		"level": level,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "RECONSTRUCTION",
		"algorithm": algorithm,
		"parameters": parameters,
		"success": success,
		"error": error_msg,
		"message": "重建 %s: %s" % ["成功" if success else "失败", algorithm]
	}
	_add_entry(entry)

## 记录识别日志
func log_recognition(model_type: String, metrics: Dictionary) -> void:
	var entry = {
		"level": LogLevel.INFO,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "RECOGNITION",
		"model_type": model_type,
		"metrics": metrics,
		"message": "识别完成：%s" % model_type
	}
	_add_entry(entry)

## 记录评估日志
func log_evaluation(metrics: Dictionary, summary: String) -> void:
	var entry = {
		"level": LogLevel.INFO,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": "EVALUATION",
		"metrics": metrics,
		"summary": summary,
		"message": "评估结果：%s" % summary
	}
	_add_entry(entry)

# ============ 日志查询方法 ============
## 获取所有日志
func get_all_logs() -> Array[Dictionary]:
	return log_entries

## 按级别筛选日志
func get_logs_by_level(level: LogLevel) -> Array[Dictionary]:
	var filtered = []
	for entry in log_entries:
		if entry.level == level:
			filtered.append(entry)
	return filtered

## 按类别筛选日志
func get_logs_by_category(category: String) -> Array[Dictionary]:
	var filtered = []
	for entry in log_entries:
		if entry.get("category", "") == category:
			filtered.append(entry)
	return filtered

## 获取最近的日志
func get_recent_logs(count: int) -> Array[Dictionary]:
	var start = max(0, log_entries.size() - count)
	return log_entries.slice(start)

## 搜索日志
func search_logs(keyword: String) -> Array[Dictionary]:
	var filtered = []
	for entry in log_entries:
		if keyword.to_lower() in entry.message.to_lower():
			filtered.append(entry)
	return filtered

# ============ 导出方法 ============
## 导出日志到文件
func export_logs(format: String = "json") -> String:
	var timestamp = Time.get_datetime_string_from_system(false, true)
	var filename = LOG_FILE_PREFIX + timestamp + "." + format
	var filepath = log_directory + filename
	
	var content = ""
	if format == "json":
		content = JSON.stringify(log_entries, "  ")
	elif format == "csv":
		content = _export_to_csv()
	elif format == "txt":
		content = _export_to_txt()
	
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if file:
		file.store_string(content)
		file.close()
		log_exported.emit(filepath)
		info("日志已导出：%s" % filepath, "EXPORT")
		return filepath
	else:
		error("无法写入日志文件：%s" % filepath, "EXPORT")
		return ""

## 清空日志
func clear_logs() -> void:
	log_entries.clear()
	info("日志已清空", "SYSTEM")

# ============ 内部方法 ============
func _log(level: LogLevel, message: String, context: String) -> void:
	var entry = {
		"level": level,
		"timestamp": Time.get_datetime_dict_from_system(),
		"category": context if context != "" else "GENERAL",
		"message": message
	}
	_add_entry(entry)
	
	# 打印到控制台
	var level_name = LOG_LEVEL_NAMES[level]
	var timestamp = entry.timestamp
	var time_str = "%02d:%02d:%02d" % [timestamp.hour, timestamp.minute, timestamp.second]
	print("[%s] [%s] %s" % [time_str, level_name, message])

func _add_entry(entry: Dictionary) -> void:
	log_entries.append(entry)
	log_entry_added.emit(entry)
	
	# 限制日志数量
	if log_entries.size() > MAX_LOG_ENTRIES:
		log_entries.remove_at(0)
	
	# 自动保存
	if auto_save:
		_periodic_save()

func _summarize_result(result: Dictionary) -> Dictionary:
	var summary = {}
	if result.has("success"):
		summary.success = result.success
	if result.has("num_slices"):
		summary.num_slices = result.num_slices
	if result.has("metrics"):
		summary.metrics = result.metrics
	return summary

func _ensure_log_directory() -> void:
	var dir = DirAccess.open("user://")
	if dir and not dir.dir_exists(log_directory):
		dir.make_dir(log_directory)

func _start_new_log_file() -> void:
	var timestamp = Time.get_datetime_string_from_system(false, true)
	current_log_file = log_directory + LOG_FILE_PREFIX + timestamp + ".json"

func _periodic_save() -> void:
	# 每 100 条日志保存一次
	if log_entries.size() % 100 == 0:
		_save_current_log()

func _save_current_log() -> void:
	var file = FileAccess.open(current_log_file, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(log_entries, "  "))
		file.close()

func _export_to_csv() -> String:
	var csv = "Timestamp,Level,Category,Message\n"
	for entry in log_entries:
		var ts = entry.timestamp
		var time_str = "%04d-%02d-%02d %02d:%02d:%02d" % [ts.year, ts.month, ts.day, ts.hour, ts.minute, ts.second]
		var level = LOG_LEVEL_NAMES[entry.level]
		var category = entry.get("category", "GENERAL")
		var message = entry.message.replace("\"", "\"\"")
		csv += "\"%s\",\"%s\",\"%s\",\"%s\"\n" % [time_str, level, category, message]
	return csv

func _export_to_txt() -> String:
	var txt = ""
	for entry in log_entries:
		var ts = entry.timestamp
		var time_str = "%04d-%02d-%02d %02d:%02d:%02d" % [ts.year, ts.month, ts.day, ts.hour, ts.minute, ts.second]
		var level = LOG_LEVEL_NAMES[entry.level]
		var category = entry.get("category", "GENERAL")
		txt += "[%s] [%s] [%s] %s\n" % [time_str, level, category, entry.message]
	return txt

# ============ 工具方法 ============
## 获取日志统计
func get_log_statistics() -> Dictionary:
	var stats = {
		"total": log_entries.size(),
		"by_level": {},
		"by_category": {},
		"first_entry": null,
		"last_entry": null
	}
	
	for entry in log_entries:
		# 按级别统计
		var level_name = LOG_LEVEL_NAMES[entry.level]
		stats.by_level[level_name] = stats.by_level.get(level_name, 0) + 1
		
		# 按类别统计
		var category = entry.get("category", "GENERAL")
		stats.by_category[category] = stats.by_category.get(category, 0) + 1
	
	if log_entries.size() > 0:
		stats.first_entry = log_entries[0].timestamp
		stats.last_entry = log_entries[-1].timestamp
	
	return stats
