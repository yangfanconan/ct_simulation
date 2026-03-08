extends Node
## 全局状态管理
## 负责管理整个系统的状态、配置和共享数据

class_name GlobalStateManager

# ============ 信号定义 ============
signal state_changed(key: String, value: Variant)
signal workflow_step_completed(step: String)
signal workflow_progress_updated(current: int, total: int)

# ============ 枚举定义 ============
## 工作流阶段
enum WorkflowStage {
	DESIGN,      # 设计阶段
	SCAN,        # 扫描阶段
	RECONSTRUCT, # 重建阶段
	RECOGNIZE,   # 识别阶段
	VERIFY       # 验证阶段
}

## 重建算法类型
enum ReconstructionAlgorithm {
	FBP,   # 滤波反投影 (Filtered Back Projection)
	ART,   # 代数重建技术 (Algebraic Reconstruction Technique)
	OSEM   # 有序子集期望最大化 (Ordered Subset Expectation Maximization)
}

## 滤波器类型 (用于 FBP)
enum FilterType {
	RAM_LAK,       # Ram-Lak 滤波器 (标准斜坡滤波器)
	SHEPP_LOGAN,   # Shepp-Logan 滤波器 (sinc 加权)
	COSINE,        # Cosine 滤波器
	HAMMING,       # Hamming 滤波器
	HANN           # Hann 滤波器
}

# ============ 单例模式 ============
static var instance: GlobalStateManager

func _ready() -> void:
	instance = self
	_initialize_default_state()

# ============ 状态存储 ============
## 当前工作流阶段
var current_stage: WorkflowStage = WorkflowStage.DESIGN

## 设计子系统状态
var design_state: Dictionary = {
	"objects": [],           # 3D 对象列表
	"selected_object": null, # 当前选中的对象
	"material_library": {}   # 材质库 (HU 值映射)
}

## 扫描子系统状态
var scan_state: Dictionary = {
	"slice_thickness": 1.0,        # 层厚 (mm)
	"slice_spacing": 1.0,          # 层间距 (mm)
	"scan_range_start": -50.0,     # 扫描范围起始 (mm)
	"scan_range_end": 50.0,        # 扫描范围结束 (mm)
	"detector_count": 512,         # 探测器数量
	"rotation_angle": 360.0,       # 旋转角度 (度)
	"projection_data": null,       # 投影数据 (正弦图)
	"sinogram": null               # 正弦图数据
}

## 重建子系统状态
var reconstruction_state: Dictionary = {
	"algorithm": ReconstructionAlgorithm.FBP,
	"filter_type": FilterType.RAM_LAK,
	"iterations": 10,              # 迭代次数 (ART/OSEM)
	"regularization": 0.01,        # 正则化系数
	"reconstructed_slices": [],    # 重建后的切片数据
	"volume_data": null,           # 3D 体数据
	"algorithm_results": {}        # 算法对比结果
}

## 识别子系统状态
var recognition_state: Dictionary = {
	"model_path": "",              # 模型路径
	"model_type": "",              # 模型类型 (UNet, YOLO 等)
	"detection_results": [],       # 检测结果
	"segmentation_masks": [],      # 分割掩码
	"evaluation_metrics": {}       # 评估指标
}

## 验证子系统状态
var verification_state: Dictionary = {
	"log_entries": [],             # 日志条目
	"comparison_results": [],      # 对比结果
	"report_data": {}              # 报告数据
}

## 默认 HU 值库 (CT 值，单位：Hounsfield Unit)
var default_hu_values: Dictionary = {
	"air": -1000,           # 空气
	"lung": -700,           # 肺组织
	"fat": -100,            # 脂肪
	"water": 0,             # 水
	"blood": 40,            # 血液
	"muscle": 50,           # 肌肉
	"liver": 60,            # 肝脏
	"bone_soft": 300,       # 松质骨
	"bone_dense": 1000,     # 密质骨
	"metal": 3000           # 金属
}

# ============ 初始化 ============
func _initialize_default_state() -> void:
	# 初始化材质库
	design_state.material_library = default_hu_values.duplicate()

# ============ 状态管理方法 ============
## 设置设计状态
func set_design_state(key: String, value: Variant) -> void:
	design_state[key] = value
	state_changed.emit("design." + key, value)

## 获取设计状态
func get_design_state(key: String) -> Variant:
	return design_state.get(key, null)

## 设置扫描参数
func set_scan_parameter(key: String, value: Variant) -> void:
	scan_state[key] = value
	state_changed.emit("scan." + key, value)

## 获取扫描参数
func get_scan_parameter(key: String) -> Variant:
	return scan_state.get(key, null)

## 设置重建参数
func set_reconstruction_parameter(key: String, value: Variant) -> void:
	reconstruction_state[key] = value
	state_changed.emit("reconstruction." + key, value)

## 获取重建参数
func get_reconstruction_parameter(key: String) -> Variant:
	return reconstruction_state.get(key, null)

## 设置识别状态
func set_recognition_state(key: String, value: Variant) -> void:
	recognition_state[key] = value
	state_changed.emit("recognition." + key, value)

## 获取识别状态
func get_recognition_state(key: String) -> Variant:
	return recognition_state.get(key, null)

## 设置验证状态
func set_verification_state(key: String, value: Variant) -> void:
	verification_state[key] = value
	state_changed.emit("verification." + key, value)

## 获取验证状态
func get_verification_state(key: String) -> Variant:
	return verification_state.get(key, null)

# ============ 工作流管理 ============
## 切换到指定工作流阶段
func switch_to_stage(stage: WorkflowStage) -> void:
	current_stage = stage
	var stage_names = ["DESIGN", "SCAN", "RECONSTRUCT", "RECOGNIZE", "VERIFY"]
	print("[GlobalState] 切换到阶段：%s" % stage_names[stage])

## 获取当前阶段名称
func get_current_stage_name() -> String:
	var stage_names = ["DESIGN", "SCAN", "RECONSTRUCT", "RECOGNIZE", "VERIFY"]
	return stage_names[current_stage]

## 标记工作流步骤完成
func mark_workflow_step_completed(step: String) -> void:
	workflow_step_completed.emit(step)

## 更新工作流进度
func update_workflow_progress(current: int, total: int) -> void:
	workflow_progress_updated.emit(current, total)

# ============ HU 值工具方法 ============
## HU 值到灰度值转换 (0-255)
## 默认窗宽 2000，窗位 200
func hu_to_grayscale(hu: float, window_width: float = 2000.0, window_level: float = 200.0) -> int:
	var min_hu = window_level - window_width / 2.0
	var max_hu = window_level + window_width / 2.0
	
	if hu <= min_hu:
		return 0
	elif hu >= max_hu:
		return 255
	else:
		return int(((hu - min_hu) / window_width) * 255.0)

## 灰度值到 HU 值转换
func grayscale_to_hu(grayscale: int, window_width: float = 2000.0, window_level: float = 200.0) -> float:
	var min_hu = window_level - window_width / 2.0
	return min_hu + (grayscale / 255.0) * window_width

## 获取材质 HU 值
func get_material_hu(material_name: String) -> float:
	return design_state.material_library.get(material_name.to_lower(), 0.0)

## 添加自定义材质
func add_custom_material(name: String, hu_value: float) -> void:
	design_state.material_library[name.to_lower()] = hu_value
	state_changed.emit("material_added", name)

# ============ 数据导出 ============
## 导出当前状态到字典
func export_state() -> Dictionary:
	return {
		"design": design_state.duplicate(true),
		"scan": scan_state.duplicate(true),
		"reconstruction": reconstruction_state.duplicate(true),
		"recognition": recognition_state.duplicate(true),
		"verification": verification_state.duplicate(true)
	}

## 从字典导入状态
func import_state(state: Dictionary) -> void:
	if state.has("design"):
		design_state = state.design
	if state.has("scan"):
		scan_state = state.scan
	if state.has("reconstruction"):
		reconstruction_state = state.reconstruction
	if state.has("recognition"):
		recognition_state = state.recognition
	if state.has("verification"):
		verification_state = state.verification
	state_changed.emit("state_imported", state)
