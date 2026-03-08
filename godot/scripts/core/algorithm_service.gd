extends Node
## 算法服务管理
## 负责与 Python 算法后端通信，调用重建、识别等算法

class_name AlgorithmServiceManager

# ============ 信号定义 ============
signal algorithm_request_started(request_id: String)
signal algorithm_request_completed(request_id: String, result: Dictionary)
signal algorithm_request_failed(request_id: String, error: String)
signal algorithm_progress_updated(request_id: String, progress: float)

# ============ 常量定义 ============
const DEFAULT_API_URL := "http://localhost:8000"
const REQUEST_TIMEOUT := 300.0  # 300 秒超时 (重建算法可能较慢)

# ============ 成员变量 ============
var http_request: HTTPRequest
var api_url: String = DEFAULT_API_URL
var pending_requests: Dictionary = {}  # request_id -> RequestData
var request_counter: int = 0

class RequestData:
	var id: String
	var type: String
	var start_time: float
	var callback: Callable

# ============ 初始化 ============
func _ready() -> void:
	http_request = HTTPRequest.new()
	http_request.name = "AlgorithmHTTP"
	http_request.timeout = REQUEST_TIMEOUT
	http_request.request_completed.connect(_on_request_completed)
	add_child(http_request)

# ============ API 调用方法 ============
## 调用重建算法
## algorithm: "fbp", "art", "osem"
## projection_data: 投影数据 (正弦图)
## parameters: 算法参数
func call_reconstruction_algorithm(algorithm: String, projection_data: Array, parameters: Dictionary) -> String:
	var request_id = _generate_request_id()
	var payload = {
		"algorithm": algorithm,
		"projection_data": projection_data,
		"parameters": parameters,
		"request_id": request_id
	}
	
	var endpoint = "/api/v1/reconstruct"
	_make_post_request(endpoint, payload, request_id, "reconstruction")
	return request_id

## 调用识别算法
## model_type: "unet", "yolo", etc.
## image_data: 图像数据
## model_path: 模型路径 (可选)
func call_recognition_algorithm(model_type: String, image_data: Array, model_path: String = "") -> String:
	var request_id = _generate_request_id()
	var payload = {
		"model_type": model_type,
		"image_data": image_data,
		"model_path": model_path,
		"request_id": request_id
	}
	
	var endpoint = "/api/v1/recognize"
	_make_post_request(endpoint, payload, request_id, "recognition")
	return request_id

## 调用评估算法
## prediction: 预测结果
## ground_truth: 真实标注
## metrics: 评估指标列表
func call_evaluation_algorithm(prediction: Array, ground_truth: Array, metrics: Array = ["dice", "iou", "accuracy"]) -> String:
	var request_id = _generate_request_id()
	var payload = {
		"prediction": prediction,
		"ground_truth": ground_truth,
		"metrics": metrics,
		"request_id": request_id
	}
	
	var endpoint = "/api/v1/evaluate"
	_make_post_request(endpoint, payload, request_id, "evaluation")
	return request_id

## 生成投影数据 (正弦图)
## volume_data: 3D 体数据
## scan_params: 扫描参数
func generate_sinogram(volume_data: Array, scan_params: Dictionary) -> String:
	var request_id = _generate_request_id()
	var payload = {
		"volume_data": volume_data,
		"scan_params": scan_params,
		"request_id": request_id
	}
	
	var endpoint = "/api/v1/sinogram"
	_make_post_request(endpoint, payload, request_id, "sinogram")
	return request_id

## 健康检查
func health_check() -> String:
	var request_id = _generate_request_id()
	var endpoint = "/api/v1/health"
	_make_get_request(endpoint, request_id)
	return request_id

# ============ 内部方法 ============
func _generate_request_id() -> String:
	request_counter += 1
	return "req_%d_%d" % [Time.get_unix_time_from_system() * 1000, request_counter]

func _make_post_request(endpoint: String, payload: Dictionary, request_id: String, request_type: String) -> void:
	var url = api_url + endpoint
	var headers = ["Content-Type: application/json"]
	var json = JSON.stringify(payload)
	
	pending_requests[request_id] = RequestData.new()
	pending_requests[request_id].id = request_id
	pending_requests[request_id].type = request_type
	pending_requests[request_id].start_time = Time.get_unix_time_from_system()
	
	http_request.request(url, headers, HTTPClient.METHOD_POST, json)
	algorithm_request_started.emit(request_id)
	print("[AlgorithmService] POST 请求已发送：%s, ID: %s" % [endpoint, request_id])

func _make_get_request(endpoint: String, request_id: String) -> void:
	var url = api_url + endpoint
	var headers = ["Content-Type: application/json"]
	
	pending_requests[request_id] = RequestData.new()
	pending_requests[request_id].id = request_id
	pending_requests[request_id].type = "health"
	pending_requests[request_id].start_time = Time.get_unix_time_from_system()
	
	http_request.request(url, headers, HTTPClient.METHOD_GET)
	algorithm_request_started.emit(request_id)

func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var response_text = body.get_string_from_utf8()

	# 解析响应
	var json = JSON.new()
	var parse_error = json.parse(response_text)

	if parse_error != OK:
		algorithm_request_failed.emit("", "JSON 解析错误：%s" % response_text)
		return

	var response = json.get_data()
	
	# 获取请求 ID
	var request_id = ""
	if response is Dictionary and response.has("request_id"):
		request_id = response.request_id
	elif pending_requests.size() > 0:
		# 使用最早的请求 ID
		request_id = pending_requests.keys()[0]
	
	# 清理请求记录
	if pending_requests.has(request_id):
		pending_requests.erase(request_id)
	
	# 处理响应
	if response_code == 200:
		algorithm_request_completed.emit(request_id, response)
		print("[AlgorithmService] 请求完成：%s" % request_id)
	else:
		var error_msg = response.get("error", "未知错误") if response is Dictionary else "HTTP 错误：%d" % response_code
		algorithm_request_failed.emit(request_id, error_msg)
		print("[AlgorithmService] 请求失败：%s, 错误：%s" % [request_id, error_msg])

# ============ 工具方法 ============
## 设置 API 地址
func set_api_url(url: String) -> void:
	api_url = url
	print("[AlgorithmService] API 地址已更新：%s" % api_url)

## 获取 API 地址
func get_api_url() -> String:
	return api_url

## 检查服务是否可用
func is_service_available() -> bool:
	# 简单检查是否有待处理请求
	return http_request.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED

## 取消所有待处理请求
func cancel_all_requests() -> void:
	http_request.cancel_request()
	pending_requests.clear()
	print("[AlgorithmService] 已取消所有待处理请求")

# ============ 本地算法回退 ============
## 当 Python 服务不可用时，使用本地 GDScript 实现的简单算法
## 这里提供 FBP 的简化版本作为回退

class FBPReconstructor:
	## 简化版 FBP 重建 (仅用于演示/回退)
	## 数学原理：
	## 1. 对每个角度的投影进行 1D FFT
	## 2. 应用斜坡滤波器 |ω|
	## 3. 进行 1D IFFT 得到滤波后的投影
	## 4. 反投影：将滤波后的投影沿原路径累加
	
	var filter_cache: Array = []
	
	func reconstruct(sinogram: Array, num_angles: int, num_detectors: int) -> Array:
		var size = num_detectors
		var image = []
		
		# 初始化图像
		for i in range(size):
			var row = []
			for j in range(size):
				row.append(0.0)
			image.append(row)
		
		# 反投影 (简化版，未包含滤波步骤)
		for angle_idx in range(num_angles):
			var angle = float(angle_idx) / num_angles * PI * 2.0
			var cos_a = cos(angle)
			var sin_a = sin(angle)
			
			for x in range(size):
				for y in range(size):
					# 计算该点在当前角度下的投影位置
					var t = x * cos_a + y * sin_a
					var t_idx = int((t + size / 2.0))
					t_idx = clamp(t_idx, 0, num_detectors - 1)
					
					if angle_idx < sinogram.size() and t_idx < sinogram[angle_idx].size():
						image[x][y] += sinogram[angle_idx][t_idx]
		
		# 归一化
		var scale = PI / (2.0 * num_angles)
		for i in range(size):
			for j in range(size):
				image[i][j] *= scale
		
		return image
