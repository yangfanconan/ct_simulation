extends Node
## 资源管理器
## 负责管理 3D 模型、材质、保存/加载等

class_name ResourceManagerService

# ============ 信号定义 ============
signal resource_loaded(path: String, resource: Resource)
signal resource_saved(path: String)
signal resource_deleted(path: String)

# ============ 常量定义 ============
const SAVE_DIRECTORY := "user://saves/"
const MODELS_DIRECTORY := "res://resources/models/"
const MATERIALS_DIRECTORY := "res://resources/materials/"
const SUPPORTED_FORMATS := ["glb", "gltf", "obj", "ctproj"]  # ctproj 是自定义格式

# ============ 成员变量 ============
var loaded_models: Dictionary = {}  # path -> MeshInstance3D
var loaded_materials: Dictionary = {}  # name -> Material
var custom_hu_library: Dictionary = {}

# ============ 初始化 ============
func _ready() -> void:
	_ensure_directories()
	_load_default_materials()

# ============ 3D 对象管理 ============
## 创建基础几何体
func create_primitive(type: String, params: Dictionary = {}) -> MeshInstance3D:
	var mesh_instance = MeshInstance3D.new()
	var mesh: Mesh
	
	match type:
		"box":
			mesh = _create_box_mesh(params)
		"sphere":
			mesh = _create_sphere_mesh(params)
		"cylinder":
			mesh = _create_cylinder_mesh(params)
		"cone":
			mesh = _create_cone_mesh(params)
		"torus":
			mesh = _create_torus_mesh(params)
		_:
			push_error("未知的几何体类型：%s" % type)
			return null
	
	mesh_instance.mesh = mesh
	return mesh_instance

## 创建长方体网格
func _create_box_mesh(params: Dictionary) -> BoxMesh:
	var mesh = BoxMesh.new()
	mesh.size = params.get("size", Vector3(10, 10, 10))
	return mesh

## 创建球体网格
func _create_sphere_mesh(params: Dictionary) -> SphereMesh:
	var mesh = SphereMesh.new()
	mesh.radius = params.get("radius", 5.0)
	mesh.height = params.get("height", mesh.radius * 2)
	mesh.radial_segments = params.get("radial_segments", 32)
	mesh.rings = params.get("rings", 16)
	return mesh

## 创建圆柱体网格
func _create_cylinder_mesh(params: Dictionary) -> CylinderMesh:
	var mesh = CylinderMesh.new()
	mesh.radius = params.get("radius", 5.0)
	mesh.height = params.get("height", 10.0)
	mesh.radial_segments = params.get("radial_segments", 32)
	mesh.rings = params.get("rings", 8)
	return mesh

## 创建圆锥体网格
func _create_cone_mesh(params: Dictionary) -> CylinderMesh:
	var mesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = params.get("radius", 5.0)
	mesh.height = params.get("height", 10.0)
	mesh.radial_segments = params.get("radial_segments", 32)
	mesh.rings = params.get("rings", 8)
	return mesh

## 创建圆环网格
func _create_torus_mesh(params: Dictionary) -> TorusMesh:
	var mesh = TorusMesh.new()
	mesh.ring_radius = params.get("ring_radius", 10.0)
	mesh.tube_radius = params.get("tube_radius", 3.0)
	mesh.ring_segments = params.get("ring_segments", 32)
	mesh.tube_segments = params.get("tube_segments", 16)
	return mesh

# ============ 布尔运算 ============
## 注意：Godot 原生不支持网格布尔运算，这里提供接口定义
## 实际实现需要借助 CSGMesh3D 或外部库

## 并集运算
func boolean_union(mesh_a: Mesh, mesh_b: Mesh) -> Mesh:
	# 使用 CSG 实现
	var csg_a = CSGMesh3D.new()
	csg_a.mesh = mesh_a
	var csg_b = CSGMesh3D.new()
	csg_b.mesh = mesh_b
	csg_b.operation = CSGMesh3D.OPERATION_UNION
	
	csg_a.add_child(csg_b)
	var result = csg_a.create_mesh()
	
	csg_a.queue_free()
	return result

## 差集运算
func boolean_difference(mesh_a: Mesh, mesh_b: Mesh) -> Mesh:
	var csg_a = CSGMesh3D.new()
	csg_a.mesh = mesh_a
	var csg_b = CSGMesh3D.new()
	csg_b.mesh = mesh_b
	csg_b.operation = CSGMesh3D.OPERATION_SUBTRACTION
	
	csg_a.add_child(csg_b)
	var result = csg_a.create_mesh()
	
	csg_a.queue_free()
	return result

## 交集运算
func boolean_intersection(mesh_a: Mesh, mesh_b: Mesh) -> Mesh:
	var csg_a = CSGMesh3D.new()
	csg_a.mesh = mesh_a
	var csg_b = CSGMesh3D.new()
	csg_b.mesh = mesh_b
	csg_b.operation = CSGMesh3D.OPERATION_INTERSECTION
	
	csg_a.add_child(csg_b)
	var result = csg_a.create_mesh()
	
	csg_a.queue_free()
	return result

# ============ 材质管理 ============
## 创建 CT 材质 (带 HU 值属性)
func create_ct_material(name: String, hu_value: float, color: Color = Color.WHITE) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.set_meta("hu_value", hu_value)
	material.set_meta("material_name", name)
	loaded_materials[name] = material
	return material

## 获取材质 HU 值
func get_material_hu(material: Material) -> float:
	if material.has_meta("hu_value"):
		return material.get_meta("hu_value")
	return 0.0

## 设置材质 HU 值
func set_material_hu(material: Material, hu_value: float) -> void:
	material.set_meta("hu_value", hu_value)

## 加载默认材质库
func _load_default_materials() -> void:
	var hu_presets = {
		"air": [-1000, Color(0.1, 0.1, 0.15)],
		"lung": [-700, Color(0.2, 0.15, 0.2)],
		"fat": [-100, Color(0.9, 0.85, 0.6)],
		"water": [0, Color(0.5, 0.6, 0.8)],
		"blood": [40, Color(0.8, 0.2, 0.2)],
		"muscle": [50, Color(0.7, 0.4, 0.4)],
		"liver": [60, Color(0.6, 0.35, 0.3)],
		"bone_soft": [300, Color(0.8, 0.7, 0.6)],
		"bone_dense": [1000, Color(0.95, 0.9, 0.85)],
		"metal": [3000, Color(0.9, 0.9, 0.95)]
	}
	
	for mat_name in hu_presets:
		var data = hu_presets[mat_name]
		create_ct_material(mat_name, data[0], data[1])

# ============ 保存/加载 ============
## 保存场景到自定义格式
func save_scene(objects: Array, filepath: String) -> Error:
	var data = {
		"version": "1.0",
		"timestamp": Time.get_datetime_dict_from_system(),
		"objects": []
	}
	
	for obj in objects:
		if obj is MeshInstance3D:
			var obj_data = _serialize_object(obj)
			data.objects.append(obj_data)
	
	var json = JSON.stringify(data, "  ")
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	
	file.store_string(json)
	file.close()
	resource_saved.emit(filepath)
	return OK

## 加载场景
func load_scene(filepath: String) -> Array:
	var file = FileAccess.open(filepath, FileAccess.READ)
	if not file:
		push_error("无法打开文件：%s" % filepath)
		return []
	
	var json = file.get_as_text()
	file.close()
	
	var parse_result = JSON.parse_string(json)
	if not parse_result is Dictionary:
		push_error("无效的 JSON 格式：%s" % filepath)
		return []
	
	var data = parse_result
	var objects = []
	
	if data.has("objects"):
		for obj_data in data.objects:
			var obj = _deserialize_object(obj_data)
			if obj:
				objects.append(obj)
	
	resource_loaded.emit(filepath, objects)
	return objects

## 导出为 GLB 格式
func export_to_glb(objects: Array, filepath: String) -> Error:
	# 创建临时节点
	var temp_node = Node3D.new()
	for obj in objects:
		if obj is MeshInstance3D:
			temp_node.add_child(obj.duplicate())
	
	# 使用 Godot 的 GLTF 导出
	var gltf_state = GLTFState.new()
	gltf_state.create_from_scene(temp_node)
	
	var gltf_document = GLTFDocument.new()
	var error = gltf_document.write_to_filesystem(gltf_state, filepath)
	
	temp_node.queue_free()
	
	if error == OK:
		resource_saved.emit(filepath)
	return error

## 导入 GLB/OBJ 文件
func import_model(filepath: String) -> Array:
	var scene: PackedScene = load(filepath)
	if not scene:
		push_error("无法加载模型：%s" % filepath)
		return []
	
	var instance = scene.instantiate()
	var objects = []
	
	# 提取所有 MeshInstance3D
	_collect_mesh_instances(instance, objects)
	
	resource_loaded.emit(filepath, objects)
	return objects

# ============ 体数据管理 ============
## 创建体数据 (用于 CT 重建)
func create_volume_data(size: Vector3i, fill_value: float = 0.0) -> Array:
	var volume = []
	for x in range(size.x):
		var slice = []
		for y in range(size.y):
			var row = []
			for z in range(size.z):
				row.append(fill_value)
			slice.append(row)
		volume.append(slice)
	return volume

## 将 3D 对象转换为体数据
func rasterize_to_volume(objects: Array, volume_size: Vector3i, bounds: AABB) -> Array:
	var volume = create_volume_data(volume_size, -1000.0)  # 默认为空气
	
	for obj in objects:
		if obj is MeshInstance3D:
			_rasterize_mesh(obj, volume, bounds)
	
	return volume

## 光栅化单个网格到体数据
func _rasterize_mesh(mesh_instance: MeshInstance3D, volume: Array, bounds: AABB) -> void:
	var mesh = mesh_instance.mesh
	if not mesh:
		return
	
	var hu_value = 0.0
	if mesh_instance.get_surface_override_material(0):
		hu_value = get_material_hu(mesh_instance.get_surface_override_material(0))
	elif mesh.has_meta("hu_value"):
		hu_value = mesh.get_meta("hu_value")
	
	# 简化的光栅化：采样网格内部点
	# 实际实现需要更复杂的体素化算法
	var transform = mesh_instance.global_transform
	var aabb = mesh.get_aabb()
	aabb = aabb * transform
	
	# 计算体素尺寸
	var voxel_size = Vector3(
		bounds.size.x / volume.size(),
		bounds.size.y / volume.size(),
		bounds.size.z / volume.size()
	)
	
	# 遍历体素，检查是否在网格内
	for x in range(volume.size()):
		for y in range(volume[0].size()):
			for z in range(volume[0][0].size()):
				var world_pos = bounds.position + Vector3(
					(x + 0.5) * voxel_size.x,
					(y + 0.5) * voxel_size.y,
					(z + 0.5) * voxel_size.z
				)
				
				if _point_in_mesh(world_pos, mesh_instance):
					volume[x][y][z] = hu_value

## 检查点是否在网格内 (简化版)
func _point_in_mesh(point: Vector3, mesh_instance: MeshInstance3D) -> bool:
	# 简化的包围盒检查
	var aabb = mesh_instance.get_aabb()
	aabb = aabb * mesh_instance.global_transform
	return aabb.has_point(point)

# ============ 内部方法 ============
func _serialize_object(obj: MeshInstance3D) -> Dictionary:
	var data = {
		"type": obj.class_name,
		"name": obj.name,
		"transform": {
			"origin": obj.position,
			"rotation": obj.rotation,
			"scale": obj.scale
		},
		"mesh_params": {},
		"material": {}
	}
	
	# 序列化网格参数
	if obj.mesh is BoxMesh:
		data.mesh_params = {"type": "box", "size": obj.mesh.size}
	elif obj.mesh is SphereMesh:
		data.mesh_params = {"type": "sphere", "radius": obj.mesh.radius, "height": obj.mesh.height}
	elif obj.mesh is CylinderMesh:
		data.mesh_params = {"type": "cylinder", "radius": obj.mesh.radius, "height": obj.mesh.height}
	
	# 序列化材质
	var mat = obj.get_surface_override_material(0)
	if mat and mat.has_meta("hu_value"):
		data.material = {
			"hu_value": mat.get_meta("hu_value"),
			"albedo": mat.albedo_color
		}
	
	return data

func _deserialize_object(data: Dictionary) -> MeshInstance3D:
	var obj = MeshInstance3D.new()
	obj.name = data.get("name", "Object")
	
	# 恢复变换
	if data.has("transform"):
		var t = data.transform
		obj.position = t.origin if t.has("origin") else Vector3.ZERO
		obj.rotation = t.rotation if t.has("rotation") else Vector3.ZERO
		obj.scale = t.scale if t.has("scale") else Vector3.ONE
	
	# 恢复网格
	if data.has("mesh_params"):
		var params = data.mesh_params
		match params.get("type"):
			"box":
				obj.mesh = BoxMesh.new()
				obj.mesh.size = params.get("size", Vector3(10, 10, 10))
			"sphere":
				obj.mesh = SphereMesh.new()
				obj.mesh.radius = params.get("radius", 5.0)
				obj.mesh.height = params.get("height", 10.0)
			"cylinder":
				obj.mesh = CylinderMesh.new()
				obj.mesh.radius = params.get("radius", 5.0)
				obj.mesh.height = params.get("height", 10.0)
	
	# 恢复材质
	if data.has("material"):
		var mat_data = data.material
		var mat = StandardMaterial3D.new()
		if mat_data.has("albedo"):
			mat.albedo_color = mat_data.albedo
		mat.set_meta("hu_value", mat_data.get("hu_value", 0.0))
		obj.set_surface_override_material(0, mat)
	
	return obj

func _collect_mesh_instances(node: Node, result: Array) -> void:
	if node is MeshInstance3D:
		result.append(node)
	for child in node.get_children():
		_collect_mesh_instances(child, result)

func _ensure_directories() -> void:
	var dir = DirAccess.open("user://")
	if dir:
		if not dir.dir_exists(SAVE_DIRECTORY):
			dir.make_dir(SAVE_DIRECTORY)
