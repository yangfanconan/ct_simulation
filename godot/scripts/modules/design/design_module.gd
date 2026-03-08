class_name DesignModule
extends Node
## 3D 模拟物设计子系统
## 功能：基础几何体编辑器、材质参数配置、保存/加载

# ============ 信号定义 ============
signal object_added(object: MeshInstance3D)
signal object_removed(object: MeshInstance3D)
signal object_selected(object: MeshInstance3D)
signal object_modified(object: MeshInstance3D)
signal material_changed(material_name: String, hu_value: float)
signal scene_saved(path: String)
signal scene_loaded(path: String)

# ============ 成员变量 ============
var objects: Array[MeshInstance3D] = []
var selected_object: MeshInstance3D = null
var object_counter: int = 0

#  Gizmo 相关
var gizmo: Node3D = null
var gizmo_mode: int = 0  # 0: 移动，1: 旋转，2: 缩放

# 当前编辑参数
var current_primitive_type: String = "box"
var current_material_name: String = "water"
var snap_to_grid: bool = false
var grid_size: float = 1.0

# ============ 初始化 ============
func _ready() -> void:
	pass

# ============ 几何体创建 ============
## 添加基础几何体
func add_primitive(type: String, position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var resource_manager = get_node_or_null("/root/GlobalState/ResourceManager")
	if not resource_manager:
		resource_manager = _get_resource_manager()
	
	var obj = resource_manager.create_primitive(type, {})
	if not obj:
		return null
	
	object_counter += 1
	obj.name = "%s_%d" % [type, object_counter]
	obj.position = position
	obj.set_meta("object_id", object_counter)
	obj.set_meta("object_type", type)
	
	# 应用当前材质
	_apply_current_material(obj)
	
	# 添加到场景
	_register_object(obj)
	
	object_added.emit(obj)
	print("INFO:", "添加几何体：%s, 位置：%s" % [type, str(position)], "DESIGN")
	
	return obj

## 添加长方体
func add_box(size: Vector3 = Vector3(10, 10, 10), position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var obj = add_primitive("box", position)
	if obj and obj.mesh is BoxMesh:
		obj.mesh.size = size
		obj.set_meta("size", size)
	return obj

## 添加球体
func add_sphere(radius: float = 5.0, position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var obj = add_primitive("sphere", position)
	if obj and obj.mesh is SphereMesh:
		obj.mesh.radius = radius
		obj.mesh.height = radius * 2
		obj.set_meta("radius", radius)
	return obj

## 添加圆柱体
func add_cylinder(radius: float = 5.0, height: float = 10.0, position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var obj = add_primitive("cylinder", position)
	if obj and obj.mesh is CylinderMesh:
		obj.mesh.radius = radius
		obj.mesh.height = height
		obj.set_meta("radius", radius)
		obj.set_meta("height", height)
	return obj

## 添加圆锥体
func add_cone(radius: float = 5.0, height: float = 10.0, position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var obj = add_primitive("cone", position)
	if obj and obj.mesh is CylinderMesh:
		obj.mesh.top_radius = 0.0
		obj.mesh.bottom_radius = radius
		obj.mesh.height = height
		obj.set_meta("radius", radius)
		obj.set_meta("height", height)
	return obj

# ============ 对象选择 ============
## 选择对象
func select_object(obj: MeshInstance3D) -> void:
	if selected_object == obj:
		return
	
	selected_object = obj
	object_selected.emit(obj)
	
	# 更新 Gizmo
	_update_gizmo()
	
	if obj:
		print("DEBUG:", "选择对象：%s" % obj.name, "DESIGN")

## 取消选择
func deselect_object() -> void:
	selected_object = null
	object_selected.emit(null)
	_hide_gizmo()

## 获取选中的对象
func get_selected_object() -> MeshInstance3D:
	return selected_object

# ============ 对象变换 ============
## 移动对象
func move_object(obj: MeshInstance3D, delta: Vector3) -> void:
	if not obj:
		return
	obj.position += delta
	if snap_to_grid:
		obj.position = _snap_to_grid_vector(obj.position)
	_object_modified(obj)

## 旋转对象
func rotate_object(obj: MeshInstance3D, delta: Vector3) -> void:
	if not obj:
		return
	obj.rotation += delta
	obj.rotation = _normalize_rotation(obj.rotation)
	_object_modified(obj)

## 缩放对象
func scale_object(obj: MeshInstance3D, delta: Vector3) -> void:
	if not obj:
		return
	obj.scale += delta
	obj.scale = obj.scale.max(Vector3.ONE * 0.1)  # 最小缩放
	_object_modified(obj)

## 设置对象位置
func set_object_position(obj: MeshInstance3D, position: Vector3) -> void:
	if not obj:
		return
	obj.position = position
	if snap_to_grid:
		obj.position = _snap_to_grid_vector(obj.position)
	_object_modified(obj)

## 设置对象旋转
func set_object_rotation(obj: MeshInstance3D, rotation: Vector3) -> void:
	if not obj:
		return
	obj.rotation = rotation
	_object_modified(obj)

## 设置对象缩放
func set_object_scale(obj: MeshInstance3D, scale: Vector3) -> void:
	if not obj:
		return
	obj.scale = scale.max(Vector3.ONE * 0.1)
	_object_modified(obj)

# ============ 材质管理 ============
## 设置当前材质
func set_current_material(material_name: String) -> void:
	current_material_name = material_name
	var hu = GlobalState.get_material_hu(material_name)
	print("DEBUG:", "设置当前材质：%s (HU: %d)" % [material_name, hu], "DESIGN")

## 应用材质到对象
func apply_material_to_object(obj: MeshInstance3D, material_name: String) -> void:
	if not obj:
		return
	
	var resource_manager = _get_resource_manager()
	var material = resource_manager.loaded_materials.get(material_name)
	
	if not material:
		material = resource_manager.create_ct_material(material_name, 
			GlobalState.get_material_hu(material_name))
	
	obj.set_surface_override_material(0, material)
	obj.set_meta("material_name", material_name)
	
	material_changed.emit(material_name, GlobalState.get_material_hu(material_name))
	_object_modified(obj)

## 获取对象 HU 值
func get_object_hu(obj: MeshInstance3D) -> float:
	var mat = obj.get_surface_override_material(0)
	if mat and mat.has_meta("hu_value"):
		return mat.get_meta("hu_value")
	return 0.0

## 设置对象 HU 值
func set_object_hu(obj: MeshInstance3D, hu_value: float) -> void:
	if not obj:
		return
	
	var mat = obj.get_surface_override_material(0)
	if not mat:
		mat = StandardMaterial3D.new()
		obj.set_surface_override_material(0, mat)
	
	var resource_manager = _get_resource_manager()
	resource_manager.set_material_hu(mat, hu_value)
	
	# 根据 HU 值更新颜色
	mat.albedo_color = _hu_to_color(hu_value)
	
	_object_modified(obj)

# ============ 布尔运算 ============
## 并集运算
func boolean_union(obj_a: MeshInstance3D, obj_b: MeshInstance3D) -> MeshInstance3D:
	if not obj_a or not obj_b:
		return null
	
	var resource_manager = _get_resource_manager()
	var result_mesh = resource_manager.boolean_union(obj_a.mesh, obj_b.mesh)
	
	var result = MeshInstance3D.new()
	result.mesh = result_mesh
	result.position = obj_a.position
	result.name = "Union_%d" % object_counter
	
	_register_object(result)
	return result

## 差集运算
func boolean_difference(obj_a: MeshInstance3D, obj_b: MeshInstance3D) -> MeshInstance3D:
	if not obj_a or not obj_b:
		return null
	
	var resource_manager = _get_resource_manager()
	var result_mesh = resource_manager.boolean_difference(obj_a.mesh, obj_b.mesh)
	
	var result = MeshInstance3D.new()
	result.mesh = result_mesh
	result.position = obj_a.position
	result.name = "Difference_%d" % object_counter
	
	_register_object(result)
	return result

## 交集运算
func boolean_intersection(obj_a: MeshInstance3D, obj_b: MeshInstance3D) -> MeshInstance3D:
	if not obj_a or not obj_b:
		return null
	
	var resource_manager = _get_resource_manager()
	var result_mesh = resource_manager.boolean_intersection(obj_a.mesh, obj_b.mesh)
	
	var result = MeshInstance3D.new()
	result.mesh = result_mesh
	result.position = obj_a.position
	result.name = "Intersection_%d" % object_counter
	
	_register_object(result)
	return result

# ============ 场景管理 ============
## 保存场景
func save_scene(filepath: String) -> Error:
	var resource_manager = _get_resource_manager()
	var error = resource_manager.save_scene(objects, filepath)
	
	if error == OK:
		scene_saved.emit(filepath)
		print("INFO:", "场景已保存：%s" % filepath, "DESIGN")
	else:
		print("ERROR:", "场景保存失败：%s" % filepath, "DESIGN")
	
	return error

## 加载场景
func load_scene(filepath: String) -> Array:
	var resource_manager = _get_resource_manager()
	
	# 清空当前场景
	clear_scene()
	
	# 加载新场景
	var loaded_objects = resource_manager.load_scene(filepath)
	
	for obj in loaded_objects:
		_register_object(obj)
	
	if loaded_objects.size() > 0:
		scene_loaded.emit(filepath)
		print("INFO:", "场景已加载：%s, 对象数：%d" % [filepath, loaded_objects.size()], "DESIGN")
	
	return loaded_objects

## 导出为 GLB
func export_to_glb(filepath: String) -> Error:
	var resource_manager = _get_resource_manager()
	return resource_manager.export_to_glb(objects, filepath)

## 清空场景
func clear_scene() -> void:
	for obj in objects:
		if is_instance_valid(obj):
			obj.queue_free()
	objects.clear()
	selected_object = null
	print("INFO:", "场景已清空", "DESIGN")

## 删除选中的对象
func delete_selected_object() -> void:
	if selected_object:
		delete_object(selected_object)

## 删除对象
func delete_object(obj: MeshInstance3D) -> void:
	if not obj in objects:
		return
	
	objects.erase(obj)
	if selected_object == obj:
		selected_object = null
	
	if is_instance_valid(obj):
		obj.queue_free()
	
	object_removed.emit(obj)
	print("DEBUG:", "删除对象：%s" % obj.name, "DESIGN")

# ============ 体数据转换 ============
## 将当前场景转换为体数据 (用于 CT 扫描)
func convert_to_volume_data(volume_size: Vector3i = Vector3i(256, 256, 256), 
						   bounds: AABB = AABB()) -> Array:
	var resource_manager = _get_resource_manager()
	
	# 如果没有指定边界，自动计算
	if bounds.size == Vector3.ZERO:
		bounds = _calculate_scene_bounds()
	
	var volume = resource_manager.rasterize_to_volume(objects, volume_size, bounds)
	
	print("INFO:", "体数据生成完成，尺寸：%s" % str(volume_size), "DESIGN")
	return volume

# ============ Gizmo 管理 ============
## 设置 Gizmo 模式
func set_gizmo_mode(mode: int) -> void:
	gizmo_mode = mode
	_update_gizmo()

## 获取 Gizmo 模式
func get_gizmo_mode() -> int:
	return gizmo_mode

## 切换网格吸附
func toggle_snap_to_grid() -> void:
	snap_to_grid = not snap_to_grid
	print("DEBUG:", "网格吸附：%s" % ("开启" if snap_to_grid else "关闭"), "DESIGN")

## 设置网格大小
func set_grid_size(size: float) -> void:
	grid_size = size

# ============ 内部方法 ============
func _register_object(obj: MeshInstance3D) -> void:
	objects.append(obj)
	
	# 添加到场景树
	var viewport = get_viewport()
	if viewport:
		var root = viewport.get_tree().root
		if root:
			root.add_child(obj)
			obj.owner = root

func _object_modified(obj: MeshInstance3D) -> void:
	object_modified.emit(obj)
	GlobalState.set_design_state("objects_modified", true)

func _apply_current_material(obj: MeshInstance3D) -> void:
	apply_material_to_object(obj, current_material_name)

func _update_gizmo() -> void:
	# Gizmo 实现在 UI 模块中
	pass

func _hide_gizmo() -> void:
	pass

func _snap_to_grid(value: float) -> float:
	return round(value / grid_size) * grid_size

func _snap_to_grid_vector(value: Vector3) -> Vector3:
	return Vector3(
		_snap_to_grid(value.x),
		_snap_to_grid(value.y),
		_snap_to_grid(value.z)
	)

func _normalize_rotation(rotation: Vector3) -> Vector3:
	return Vector3(
		fposmod(rotation.x, TAU),
		fposmod(rotation.y, TAU),
		fposmod(rotation.z, TAU)
	)

func _calculate_scene_bounds() -> AABB:
	var bounds = AABB()
	
	for obj in objects:
		if is_instance_valid(obj):
			var aabb = obj.get_aabb()
			aabb = aabb * obj.global_transform
			bounds = bounds.merge(aabb)
	
	# 确保有最小尺寸
	if bounds.size == Vector3.ZERO:
		bounds = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
	
	# 添加边距
	bounds = bounds.grow(10)
	
	return bounds

func _hu_to_color(hu: float) -> Color:
	# 根据 HU 值映射到颜色 (可视化用)
	if hu <= -1000:
		return Color(0.1, 0.1, 0.15)  # 空气
	elif hu <= -700:
		return Color(0.2, 0.15, 0.2)  # 肺
	elif hu <= -100:
		return Color(0.5, 0.4, 0.3)  # 脂肪
	elif hu <= 0:
		return Color(0.5, 0.6, 0.8)  # 水
	elif hu <= 100:
		return Color(0.7, 0.5, 0.5)  # 软组织
	elif hu <= 500:
		return Color(0.8, 0.7, 0.6)  # 骨
	else:
		return Color(0.95, 0.9, 0.85)  # 密质骨/金属

func _get_resource_manager() -> Node:
	var rm = get_node_or_null("/root/GlobalState/ResourceManager")
	if not rm:
		rm = Node.new()
		rm.name = "ResourceManager"
		add_child(rm)
	return rm

# ============ 工具方法 ============
## 获取所有对象
func get_all_objects() -> Array[MeshInstance3D]:
	return objects

## 获取对象数量
func get_object_count() -> int:
	return objects.size()

## 检查场景是否为空
func is_scene_empty() -> bool:
	return objects.size() == 0

## 获取场景统计
func get_scene_statistics() -> Dictionary:
	var stats = {
		"total_objects": objects.size(),
		"by_type": {},
		"bounds": _calculate_scene_bounds() if objects.size() > 0 else AABB()
	}
	
	for obj in objects:
		var type = obj.get_meta("object_type") if obj.has_meta("object_type") else "unknown"
		stats.by_type[type] = stats.by_type.get(type, 0) + 1
	
	return stats
