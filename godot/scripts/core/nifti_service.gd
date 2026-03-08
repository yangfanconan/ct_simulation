extends Node
## NIfTI 服务 - NIfTI-1 格式解析与生成
## NIfTI Service - NIfTI-1 format parsing and generation
##
## 兼容 FSL/SPM/AFNI 等科研工具
## 支持：NIfTI-1 (.nii), compressed (.nii.gz)
##
## NIfTI-1 头文件关键字段：
## - dim[8]: 各维度大小
## - datatype: 数据类型
## - pixdim[8]: 体素尺寸
## - sform/qform: 空间变换矩阵

class_name NIfTIService

# NIfTI 数据类型
const NIFTI_DATATYPES = {
	"UINT8": 2,
	"INT16": 4,
	"INT32": 8,
	"FLOAT32": 16,
	"FLOAT64": 64
}

# ============ NIfTI 读取 ============
## 读取 NIfTI 文件
## 返回：图像数据 + 头文件信息
func read_nifti(file_path: String) -> Dictionary:
	var result = {
		"success": false,
		"data": [],
		"header": {},
		"error": ""
	}
	
	# 通过 Python 服务读取（使用 nibabel）
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		result = python_service.call_nifti_read(file_path)
	else:
		result.error = "NIfTI reading requires Python service with nibabel"
	
	return result

## 读取 NIfTI 并转换为 Godot 数组
func read_nifti_to_array(file_path: String) -> Array:
	var result = read_nifti(file_path)
	if result.success:
		return result.data
	return []

# ============ NIfTI 写入 ============
## 写入 NIfTI 文件
## data: 3D 图像数组
## header: NIfTI 头文件信息
## output_path: 输出路径
func write_nifti(data: Array, header: Dictionary, output_path: String) -> bool:
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		return python_service.call_nifti_write(data, header, output_path)
	
	push_warning("NIfTI writing requires Python service with nibabel")
	return false

## 创建标准 NIfTI 头文件
func create_standard_nifti_header(image_size: Vector3i = Vector3i(256, 256, 256),
                                   voxel_size: Vector3 = Vector3(1.0, 1.0, 1.0)) -> Dictionary:
	return {
		# 维度信息
		"dim": [3, image_size.x, image_size.y, image_size.z, 1, 1, 1, 1],
		
		# 数据类型
		"datatype": NIFTI_DATATYPES.FLOAT32,
		"datatype_name": "FLOAT32",
		"bitpix": 32,
		
		# 体素尺寸 (mm)
		"pixdim": [1.0, voxel_size.x, voxel_size.y, voxel_size.z, 1.0, 1.0, 1.0, 1.0],
		
		# 空间变换
		"sform_code": 1,  # Scanner-based anatomical coordinates
		"qform_code": 1,
		
		# 描述信息
		"descrip": "CT SIMULATION",
		"aux_file": "",
		
		# 强度信息
		"cal_min": 0.0,
		"cal_max": 4095.0,
		
		# 时间信息（静态图像）
		"pixdim[0]": 1.0  # dt
	}

# ============ 格式转换 ============
## DICOM 转 NIfTI
func dicom_to_nifti(dicom_dir: String, output_path: String) -> bool:
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		return python_service.call_dicom_to_nifti(dicom_dir, output_path)
	return false

## NIfTI 转 DICOM
func nifti_to_dicom(nifti_path: String, dicom_output_dir: String, 
                    reference_dicom: String = "") -> bool:
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	if python_service:
		return python_service.call_nifti_to_dicom(nifti_path, dicom_output_dir, reference_dicom)
	return false

# ============ 工具方法 ============
## 检查 NIfTI 服务是否可用
func is_nifti_service_available() -> bool:
	var python_service = get_node_or_null("/root/GlobalState/PythonService")
	return python_service != null

## 获取 NIfTI 文件信息
func get_nifti_info(file_path: String) -> Dictionary:
	var header = read_nifti(file_path).header
	if header.is_empty():
		return {}
	
	return {
		"size": Vector3i(header.dim[1], header.dim[2], header.dim[3]),
		"voxel_size": Vector3(header.pixdim[1], header.pixdim[2], header.pixdim[3]),
		"datatype": header.get("datatype_name", "UNKNOWN"),
		"total_voxels": header.dim[1] * header.dim[2] * header.dim[3]
	}
