extends Node
## DICOM 服务 - DICOM 文件解析与生成
## DICOM Service - DICOM file parsing and generation
##
## 遵循 DICOM 3.0 标准
## 支持：CT Image, RT Projection, SR (Structured Report)
##
## HU 值映射公式（符合 DICOM）：
## HU = (pixel_value * RescaleSlope) + RescaleIntercept
##
## 复杂度分析：
## - 读取：O(n) n 为像素数
## - 写入：O(n)

class_name DICOMService

# DICOM 标签（简化版）
const DICOM_TAGS = {
	"PatientName": "0010,0010",
	"PatientID": "0010,0020",
	"StudyDate": "0008,0020",
	"Modality": "0008,0060",
	"Manufacturer": "0008,0070",
	"Rows": "0028,0010",
	"Columns": "0028,0011",
	"BitsAllocated": "0028,0100",
	"BitsStored": "0028,0101",
	"HighBit": "0028,0102",
	"PixelRepresentation": "0028,0106",
	"RescaleIntercept": "0028,1052",
	"RescaleSlope": "0028,1053",
	"WindowCenter": "0028,1050",
	"WindowWidth": "0028,1051",
	"SliceThickness": "0018,0050",
	"KVP": "0018,0060",
	"ConvolutionKernel": "0018,1210"
}

# CT 设备模板
var ct_scanner_templates: Dictionary = {
	"siemens_somatom": {
		"manufacturer": "SIEMENS",
		"model": "SOMATOM Definition Flash",
		"max_detector_rows": 128,
		"detector_width": 0.6,  # mm
		"typical_kvp": [80, 100, 120, 140]
	},
	"ge_discovery": {
		"manufacturer": "GE MEDICAL SYSTEMS",
		"model": "Discovery CT750 HD",
		"max_detector_rows": 64,
		"detector_width": 0.625,
		"typical_kvp": [80, 100, 120, 140]
	},
	"philips_ict": {
		"manufacturer": "Philips",
		"model": "iCT Spectral",
		"max_detector_rows": 256,
		"detector_width": 0.625,
		"typical_kvp": [80, 100, 120, 140]
	}
}

# ============ DICOM 读取 ============
## 读取 DICOM CT 图像
## 返回：图像数据 + 元数据
func read_dicom_ct(file_path: String) -> Dictionary:
	var result = {
		"success": false,
		"image_data": [],
		"metadata": {},
		"error": ""
	}
	
	# 检查文件是否存在
	if not FileAccess.file_exists(file_path):
		result.error = "File not found: " + file_path
		return result
	
	# 通过 Python 服务读取（使用 pydicom）
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		var py_result = python_service.call_dicom_read(file_path)
		result = py_result
	else:
		# 简化实现：读取原始数据
		result = _read_dicom_simple(file_path)
	
	return result

## 读取 DICOM RT 投影
func read_dicom_rt_projection(file_path: String) -> Dictionary:
	var result = {
		"success": false,
		"projection_data": [],
		"metadata": {},
		"error": ""
	}
	
	# RT Projection 包含正弦图数据
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		result = python_service.call_dicom_read_rt(file_path)
	
	return result

# ============ DICOM 写入 ============
## 写入 DICOM CT 图像
## image_data: 图像数组
## metadata: DICOM 元数据
## output_path: 输出路径
func write_dicom_ct(image_data: Array, metadata: Dictionary, output_path: String) -> bool:
	# 通过 Python 服务写入（使用 pydicom）
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		return python_service.call_dicom_write_ct(image_data, metadata, output_path)
	
	# 简化实现
	return _write_dicom_ct_simple(image_data, metadata, output_path)

## 生成标准 DICOM 元数据
func create_standard_dicom_metadata(patient_info: Dictionary = {}) -> Dictionary:
	var metadata = {
		# Patient
		"PatientName": patient_info.get("name", "Anonymous"),
		"PatientID": patient_info.get("id", _generate_patient_id()),
		"PatientBirthDate": patient_info.get("birth_date", ""),
		"PatientSex": patient_info.get("sex", ""),
		
		# Study
		"StudyDate": Time.get_date_string_from_system(false, true),
		"StudyTime": Time.get_time_string_from_system(false, true),
		"StudyDescription": "CT SIMULATION",
		"StudyInstanceUID": _generate_uid("STUDY"),
		
		# Series
		"SeriesDescription": "CT SIMULATION SERIES",
		"SeriesInstanceUID": _generate_uid("SERIES"),
		"SeriesNumber": 1,
		
		# Image
		"Modality": "CT",
		"Manufacturer": "CT SIMULATION SOFTWARE",
		"InstitutionName": "RESEARCH",
		
		# CT Specific
		"RescaleIntercept": -1000.0,  # HU = pixel * 1 + (-1000)
		"RescaleSlope": 1.0,
		"WindowCenter": 40.0,
		"WindowWidth": 400.0,
		
		# Acquisition
		"KVP": 120,
		"SliceThickness": 1.0,
		"ConvolutionKernel": "STANDARD"
	}
	
	return metadata

# ============ HU 值转换 ============
## 像素值转 HU 值（符合 DICOM 标准）
func pixel_to_hu(pixel_value: float, rescale_slope: float = 1.0, rescale_intercept: float = -1000.0) -> float:
	"""
	HU 值计算公式：
	HU = (pixel_value × RescaleSlope) + RescaleIntercept
	
	其中：
	- RescaleSlope: 通常为 1.0
	- RescaleIntercept: CT 通常为 -1000.0（使空气 = -1000 HU）
	"""
	return (pixel_value * rescale_slope) + rescale_intercept

## HU 值转像素值
func hu_to_pixel(hu_value: float, rescale_slope: float = 1.0, rescale_intercept: float = -1000.0) -> float:
	"""
	逆公式：
	pixel_value = (HU - RescaleIntercept) / RescaleSlope
	"""
	return (hu_value - rescale_intercept) / rescale_slope

# ============ 设备模板 ============
## 获取 CT 设备模板
func get_ct_scanner_template(scanner_name: String) -> Dictionary:
	return ct_scanner_templates.get(scanner_name.to_lower(), {})

## 应用设备模板参数
func apply_scanner_template(scan_params: Dictionary, scanner_name: String) -> Dictionary:
	var template = get_ct_scanner_template(scanner_name)
	if template.is_empty():
		return scan_params
	
	var result = scan_params.duplicate()
	result.scanner_manufacturer = template.manufacturer
	result.scanner_model = template.model
	result.detector_width = template.detector_width
	
	return result

# ============ 内部方法 ============
func _generate_patient_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system())
	return "PT_" + timestamp.substr(-8)

func _generate_uid(prefix: String) -> String:
	# DICOM UID 格式：2.25.<hash>
	var hash_val = hash(prefix + str(Time.get_unix_time_from_system()))
	return "2.25." + str(abs(hash_val))

func _read_dicom_simple(file_path: String) -> Dictionary:
	# 简化实现，实际应使用 pydicom
	return {
		"success": false,
		"error": "DICOM reading requires Python service with pydicom"
	}

func _write_dicom_ct_simple(image_data: Array, metadata: Dictionary, output_path: String) -> bool:
	# 简化实现
	push_warning("DICOM writing requires Python service with pydicom")
	return false

# ============ 工具方法 ============
## 检查 Python DICOM 服务是否可用
func is_dicom_service_available() -> bool:
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	return python_service != null

## 获取支持的 DICOM 功能列表
func get_supported_features() -> Array:
	return [
		"read_ct",
		"write_ct",
		"read_rt_projection",
		"hu_conversion",
		"scanner_templates"
	]
