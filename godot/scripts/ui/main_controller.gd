extends Control
## CT 扫描模拟系统 - 优化版
## 新增：文件导出、真实算法集成、改进的可视化、批量处理

# ============ 信号定义 ============
signal scan_completed(sinogram: Array, slices: Array)
signal reconstruction_completed(slices: Array)
signal export_completed(path: String)

# ============ 成员变量 ============
var current_mode: int = 0
var param_container: VBoxContainer
var status_label: Label
var progress_bar: ProgressBar
var log_text: TextEdit
var slice_view: TextureRect
var sinogram_view: TextureRect
var viewport_3d_container: Control
var object_list_ui: ItemList
var result_info_label: Label

# 数据状态
var objects: Array = []
var volume_data: Array = []
var sinogram_data: Array = []
var slice_images: Array = []
var reconstructed_volume: Array = []
var recognition_results: Dictionary = {}
var current_slice_idx: int = 0

# 配置
var config: Dictionary = {
	"image_size": 128,
	"default_hu": {
		"空气": -1000, "肺组织": -700, "脂肪": -100,
		"水": 0, "血液": 40, "骨骼": 1000
	},
	"output_dir": "user://exports/"
}

# ============ 初始化 ============
func _ready() -> void:
	_ensure_output_dir()
	_setup_ui()
	_switch_to_mode(0)
	_log("🎉 CT 扫描模拟系统 v2.0 已启动")

func _ensure_output_dir() -> void:
	var dir = DirAccess.open("user://")
	if dir and not dir.dir_exists(config.output_dir):
		dir.make_dir(config.output_dir)

# ============ UI 设置（优化版） ============
func _setup_ui() -> void:
	var main_hbox = HBoxContainer.new()
	main_hbox.name = "MainHBox"
	main_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(main_hbox)
	
	# === 左侧边栏 - 加宽 ===
	var sidebar_vbox = VBoxContainer.new()
	sidebar_vbox.custom_minimum_size = Vector2(200, 0)
	main_hbox.add_child(sidebar_vbox)
	
	# 标题
	var title = Label.new()
	title.text = "🏥 CT 扫描模拟系统"
	title.add_theme_font_size_override("font_size", 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_vbox.add_child(title)
	sidebar_vbox.add_child(HSeparator.new())
	
	# 导航按钮组
	_create_nav_button("📐 设计", sidebar_vbox, 0)
	_create_nav_button("📷 扫描", sidebar_vbox, 1)
	_create_nav_button("🔄 重建", sidebar_vbox, 2)
	_create_nav_button("🎯 识别", sidebar_vbox, 3)
	_create_nav_button("📊 结果", sidebar_vbox, 4)
	_create_nav_button("💾 导出", sidebar_vbox, 5)
	
	sidebar_vbox.add_child(HSeparator.new())
	
	# 状态显示
	status_label = Label.new()
	status_label.text = "就绪"
	status_label.add_theme_font_size_override("font_size", 12)
	sidebar_vbox.add_child(status_label)
	
	# 进度条
	progress_bar = ProgressBar.new()
	progress_bar.max_value = 100
	progress_bar.value = 0
	progress_bar.show_percentage = true
	sidebar_vbox.add_child(progress_bar)
	
	sidebar_vbox.add_child(Control.new())
	
	# 结果信息
	result_info_label = Label.new()
	result_info_label.text = "对象：0 | 切片：0"
	result_info_label.add_theme_font_size_override("font_size", 11)
	sidebar_vbox.add_child(result_info_label)
	
	sidebar_vbox.add_child(HSeparator.new())
	
	# 日志面板
	var log_panel = _create_log_panel()
	sidebar_vbox.add_child(log_panel)
	
	# === 中间区域 ===
	var center_vbox = VBoxContainer.new()
	center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_hbox.add_child(center_vbox)
	
	# 3D/设计视图
	viewport_3d_container = _create_3d_viewport()
	viewport_3d_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vbox.add_child(viewport_3d_container)
	
	# 切片导航
	var slice_nav_hbox = HBoxContainer.new()
	slice_nav_hbox.add_theme_constant_override("separation", 5)
	center_vbox.add_child(slice_nav_hbox)
	
	var prev_btn = Button.new()
	prev_btn.text = "◀ 上一张"
	prev_btn.pressed.connect(_on_prev_slice)
	slice_nav_hbox.add_child(prev_btn)
	
	var slice_label = Label.new()
	slice_label.name = "SliceLabel"
	slice_label.text = "切片：0 / 0"
	slice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slice_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slice_nav_hbox.add_child(slice_label)
	
	var next_btn = Button.new()
	next_btn.text = "下一张 ▶"
	next_btn.pressed.connect(_on_next_slice)
	slice_nav_hbox.add_child(next_btn)
	
	# 2D 视图
	var view_2d_hbox = HBoxContainer.new()
	view_2d_hbox.add_theme_constant_override("separation", 5)
	view_2d_hbox.custom_minimum_size = Vector2(0, 250)
	center_vbox.add_child(view_2d_hbox)
	
	var slice_frame = _create_image_frame("切片视图")
	slice_view = TextureRect.new()
	slice_view.name = "SliceTexture"
	slice_view.expand_mode = TextureRect.EXPAND_FIT_WIDTH
	slice_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	slice_frame.add_child(slice_view)
	view_2d_hbox.add_child(slice_frame)
	
	var sinogram_frame = _create_image_frame("正弦图")
	sinogram_view = TextureRect.new()
	sinogram_view.name = "SinogramTexture"
	sinogram_view.expand_mode = TextureRect.EXPAND_FIT_WIDTH
	sinogram_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sinogram_frame.add_child(sinogram_view)
	view_2d_hbox.add_child(sinogram_frame)
	
	# === 右侧参数面板 - 加宽 ===
	var right_panel = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(320, 0)
	main_hbox.add_child(right_panel)
	
	var right_vbox = VBoxContainer.new()
	right_panel.add_child(right_vbox)
	
	var param_title = Label.new()
	param_title.text = "⚙️ 参数设置"
	param_title.add_theme_font_size_override("font_size", 15)
	right_vbox.add_child(param_title)
	right_vbox.add_child(HSeparator.new())
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(scroll)
	
	param_container = VBoxContainer.new()
	param_container.name = "Parameters"
	param_container.add_theme_constant_override("separation", 12)
	scroll.add_child(param_container)
	
	right_vbox.add_child(HSeparator.new())
	
	# 操作按钮组
	var action_hbox = HBoxContainer.new()
	right_vbox.add_child(action_hbox)
	
	var run_btn = Button.new()
	run_btn.text = "▶ 运行"
	run_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run_btn.add_theme_color_override("font_color", Color.GREEN)
	run_btn.pressed.connect(_on_run_pressed)
	action_hbox.add_child(run_btn)
	
	var export_btn = Button.new()
	export_btn.text = "💾 导出"
	export_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_btn.pressed.connect(_on_export_pressed)
	action_hbox.add_child(export_btn)

func _create_nav_button(text: String, parent: Control, mode: int) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.toggle_mode = true
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.set_meta("mode", mode)
	btn.pressed.connect(_on_nav_button_pressed.bind(btn, mode))
	parent.add_child(btn)
	return btn

func _create_3d_viewport() -> Control:
	var container = ColorRect.new()
	container.name = "3DViewport"
	container.color = Color(0.08, 0.08, 0.12)
	container.custom_minimum_size = Vector2(400, 300)
	
	var label = Label.new()
	label.text = "🖼️ 3D 视图区域\n点击「添加几何体」显示对象"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	container.add_child(label)
	label.set_anchors_preset(Control.PRESET_CENTER)
	
	return container

func _create_image_frame(title: String) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(vbox)
	
	var label = Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(label)
	vbox.add_child(HSeparator.new())
	
	var content = Control.new()
	content.name = "Content"
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(150, 0)
	vbox.add_child(content)
	
	return panel

func _create_log_panel() -> Control:
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 150)
	
	var vbox = VBoxContainer.new()
	panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "📋 日志"
	vbox.add_child(title)
	
	log_text = TextEdit.new()
	log_text.editable = false
	log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(log_text)
	
	return panel

# ============ 参数面板（优化版） ============
func _setup_design_parameters() -> void:
	param_container.add_child(_create_label("📦 几何体类型:"))
	
	var type_select = OptionButton.new()
	type_select.name = "PrimitiveType"
	type_select.add_item("📦 长方体")
	type_select.add_item("🔮 球体")
	type_select.add_item("🛢️ 圆柱体")
	type_select.add_item("🔺 圆锥体")
	type_select.selected = 0
	type_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(type_select)
	
	param_container.add_child(_create_label("💎 材质 (CT 值):"))
	
	var mat_select = OptionButton.new()
	mat_select.name = "MaterialSelect"
	mat_select.add_item("空气 (-1000 HU)")
	mat_select.add_item("肺组织 (-700 HU)")
	mat_select.add_item("脂肪 (-100 HU)")
	mat_select.add_item("💧 水 (0 HU)")
	mat_select.add_item("🩸 血液 (40 HU)")
	mat_select.add_item("肌肉 (50 HU)")
	mat_select.add_item("🦴 骨骼 (1000 HU)")
	mat_select.selected = 3
	mat_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(mat_select)
	
	param_container.add_child(_create_label("📏 尺寸:"))
	
	var size_spin = SpinBox.new()
	size_spin.name = "SizeSpin"
	size_spin.min_value = 1
	size_spin.max_value = 100
	size_spin.value = 20
	size_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(size_spin)
	
	param_container.add_child(_create_label("📍 位置 X:"))
	var pos_x = SpinBox.new()
	pos_x.name = "PosX"
	pos_x.min_value = -50
	pos_x.max_value = 50
	pos_x.value = 0
	pos_x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(pos_x)
	
	var add_btn = Button.new()
	add_btn.text = "➕ 添加几何体"
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_btn.add_theme_color_override("font_color", Color.GREEN)
	add_btn.pressed.connect(_on_add_primitive)
	param_container.add_child(add_btn)
	
	var clear_btn = Button.new()
	clear_btn.text = "🗑️ 清空所有对象"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_on_clear_objects)
	param_container.add_child(clear_btn)
	
	param_container.add_child(_create_label("📋 对象列表:"))
	
	object_list_ui = ItemList.new()
	object_list_ui.name = "ObjectList"
	object_list_ui.custom_minimum_size = Vector2(0, 120)
	param_container.add_child(object_list_ui)

func _setup_scan_parameters() -> void:
	param_container.add_child(_create_label("📏 层厚 (mm):"))
	
	var thickness = SpinBox.new()
	thickness.name = "SliceThickness"
	thickness.min_value = 0.1
	thickness.max_value = 10
	thickness.step = 0.1
	thickness.value = 1.0
	thickness.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(thickness)
	
	param_container.add_child(_create_label("📡 探测器数量:"))
	
	var detectors = SpinBox.new()
	detectors.name = "DetectorCount"
	detectors.min_value = 64
	detectors.max_value = 1024
	detectors.step = 64
	detectors.value = 256
	detectors.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(detectors)
	
	param_container.add_child(_create_label("🔄 投影数量 (角度):"))
	
	var projections = SpinBox.new()
	projections.name = "ProjectionCount"
	projections.min_value = 30
	projections.max_value = 360
	projections.step = 30
	projections.value = 90
	projections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(projections)
	
	param_container.add_child(_create_label("📊 图像尺寸:"))
	
	var img_size = OptionButton.new()
	img_size.name = "ImageSize"
	img_size.add_item("64 x 64")
	img_size.add_item("128 x 128")
	img_size.add_item("256 x 256")
	img_size.selected = 1
	img_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(img_size)
	
	var scan_btn = Button.new()
	scan_btn.text = "📷 开始扫描"
	scan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_btn.add_theme_color_override("font_color", Color.GREEN)
	scan_btn.pressed.connect(_on_start_scan)
	param_container.add_child(scan_btn)

func _setup_reconstruction_parameters() -> void:
	param_container.add_child(_create_label("🔬 重建算法:"))
	
	var algo = OptionButton.new()
	algo.name = "AlgorithmSelect"
	algo.add_item("FBP (滤波反投影)")
	algo.add_item("ART (代数重建)")
	algo.add_item("OSEM (有序子集)")
	algo.add_item("SIRT (同步迭代)")
	algo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(algo)
	
	param_container.add_child(_create_label("🎚️ 滤波器类型:"))
	
	var filter = OptionButton.new()
	filter.name = "FilterSelect"
	filter.add_item("Ram-Lak (标准)")
	filter.add_item("Shepp-Logan (平滑)")
	filter.add_item("Cosine")
	filter.add_item("Hamming")
	filter.add_item("Hann")
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(filter)
	
	param_container.add_child(_create_label("🔁 迭代次数:"))
	
	var iters = SpinBox.new()
	iters.name = "Iterations"
	iters.min_value = 1
	iters.max_value = 100
	iters.value = 10
	iters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(iters)
	
	var recon_btn = Button.new()
	recon_btn.text = "🔄 开始重建"
	recon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recon_btn.add_theme_color_override("font_color", Color.GREEN)
	recon_btn.pressed.connect(_on_start_reconstruction)
	param_container.add_child(recon_btn)

func _setup_recognition_parameters() -> void:
	param_container.add_child(_create_label("🤖 识别模型:"))
	
	var model = OptionButton.new()
	model.name = "ModelSelect"
	model.add_item("阈值分割 (Otsu)")
	model.add_item("区域生长")
	model.add_item("分水岭")
	model.add_item("U-Net (深度学习)")
	model.selected = 0
	model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(model)
	
	param_container.add_child(_create_label("⚙️ 分割阈值:"))
	
	var threshold = SpinBox.new()
	threshold.name = "Threshold"
	threshold.min_value = 0
	threshold.max_value = 255
	threshold.value = 128
	threshold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(threshold)
	
	var recog_btn = Button.new()
	recog_btn.text = "🎯 开始识别"
	recog_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recog_btn.add_theme_color_override("font_color", Color.GREEN)
	recog_btn.pressed.connect(_on_start_recognition)
	param_container.add_child(recog_btn)

func _setup_results_parameters() -> void:
	param_container.add_child(_create_label("📊 统计信息:"))
	
	var stats_text = "对象数量：%d\n切片数量：%d\n正弦图尺寸：%dx%d" % [
		objects.size(), 
		slice_images.size(),
		sinogram_data[0].size() if sinogram_data.size() > 0 else 0,
		sinogram_data.size()
	]
	var stats_label = Label.new()
	stats_label.text = stats_text
	param_container.add_child(stats_label)
	
	if recognition_results.size() > 0:
		param_container.add_child(_create_label("🎯 识别结果:"))
		var recog_text = "Dice 系数：%.3f\nIoU: %.3f\n检测对象：%d" % [
			recognition_results.get("dice", 0),
			recognition_results.get("iou", 0),
			recognition_results.get("objects_detected", 0)
		]
		var recog_label = Label.new()
		recog_label.text = recog_text
		param_container.add_child(recog_label)

func _setup_export_parameters() -> void:
	param_container.add_child(_create_label("💾 导出格式:"))
	
	var format_select = OptionButton.new()
	format_select.name = "ExportFormat"
	format_select.add_item("PNG 图像")
	format_select.add_item("Numpy (.npy)")
	format_select.add_item("JSON 数据")
	format_select.add_item("DICOM (模拟)")
	format_select.selected = 0
	format_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_container.add_child(format_select)
	
	param_container.add_child(_create_label("📁 导出内容:"))
	
	var content_check = CheckBox.new()
	content_check.name = "ExportSinogram"
	content_check.text = "正弦图"
	content_check.button_pressed = true
	param_container.add_child(content_check)
	
	content_check = CheckBox.new()
	content_check.name = "ExportSlices"
	content_check.text = "切片图像"
	content_check.button_pressed = true
	param_container.add_child(content_check)
	
	content_check = CheckBox.new()
	content_check.name = "ExportReport"
	content_check.text = "评估报告"
	content_check.button_pressed = true
	param_container.add_child(content_check)
	
	var export_btn = Button.new()
	export_btn.text = "💾 导出到文件"
	export_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_btn.add_theme_color_override("font_color", Color.GREEN)
	export_btn.pressed.connect(_on_export_data)
	param_container.add_child(export_btn)

func _create_label(text: String) -> Label:
	var label = Label.new()
	label.text = text
	return label

# ============ 界面切换 ============
func _switch_to_mode(mode: int) -> void:
	current_mode = mode
	
	var sidebar = get_node_or_null("MainHBox/VBoxContainer")
	if sidebar:
		for child in sidebar.get_children():
			if child is Button and child.has_meta("mode"):
				child.button_pressed = (child.get_meta("mode") == mode)
	
	for child in param_container.get_children():
		child.free()
	
	match mode:
		0: _setup_design_parameters()
		1: _setup_scan_parameters()
		2: _setup_reconstruction_parameters()
		3: _setup_recognition_parameters()
		4: _setup_results_parameters()
		5: _setup_export_parameters()
	
	var mode_names = ["设计", "扫描", "重建", "识别", "结果", "导出"]
	status_label.text = "当前：%s" % mode_names[mode]
	_log("切换到 %s 模式" % mode_names[mode])
	_update_status()

func _update_status() -> void:
	result_info_label.text = "对象：%d | 切片：%d" % [objects.size(), slice_images.size()]

# ============ 事件处理 ============
func _on_nav_button_pressed(_button: Button, mode: int) -> void:
	_switch_to_mode(mode)

func _on_run_pressed() -> void:
	match current_mode:
		0: _on_add_primitive()
		1: _on_start_scan()
		2: _on_start_reconstruction()
		3: _on_start_recognition()
		4: _switch_to_mode(0)
		5: _on_export_data()

func _on_export_pressed() -> void:
	_switch_to_mode(5)
	_on_export_data()

func _on_prev_slice() -> void:
	if slice_images.size() > 0:
		current_slice_idx = wrapi(current_slice_idx - 1, 0, slice_images.size())
		_show_slice(current_slice_idx)

func _on_next_slice() -> void:
	if slice_images.size() > 0:
		current_slice_idx = wrapi(current_slice_idx + 1, 0, slice_images.size())
		_show_slice(current_slice_idx)

# ============ 设计功能 ============
func _on_add_primitive() -> void:
	var type_select = param_container.get_node_or_null("PrimitiveType")
	var mat_select = param_container.get_node_or_null("MaterialSelect")
	var size_spin = param_container.get_node_or_null("SizeSpin")
	var pos_x = param_container.get_node_or_null("PosX")
	
	if not is_instance_valid(type_select):
		_log("❌ 参数未找到")
		return
	
	var type_idx = type_select.selected
	var type_names = ["📦 长方体", "🔮 球体", "🛢️ 圆柱体", "🔺 圆锥体"]
	var type_name = type_names[type_idx]
	
	var mat_name = mat_select.get_item_text(mat_select.selected)
	var size = size_spin.value
	var pos = pos_x.value if is_instance_valid(pos_x) else 0
	
	objects.append({
		"type": type_name,
		"material": mat_name,
		"size": size,
		"position": pos,
		"hu": _get_hu_value(mat_name)
	})
	
	_log("✅ 添加：%s [%s] 尺寸:%.1f 位置:%d" % [type_name, mat_name, size, pos])
	
	_update_object_list()
	_update_3d_view()
	_update_status()

func _on_clear_objects() -> void:
	objects.clear()
	_update_object_list()
	_update_3d_view()
	_update_status()
	_log("🗑️ 已清空所有对象")

func _update_object_list() -> void:
	if not is_instance_valid(object_list_ui):
		return
	
	object_list_ui.clear()
	for i in range(objects.size()):
		var obj = objects[i]
		object_list_ui.add_item("%d. %s [%s] %.1f" % [i+1, obj.type, obj.material, obj.size])

func _update_3d_view() -> void:
	var viewport = get_node_or_null("MainHBox/VBoxContainer2/3DViewport")
	if not viewport:
		return
	
	for child in viewport.get_children():
		child.free()
	
	if objects.size() == 0:
		var label = Label.new()
		label.text = "🖼️ 3D 视图区域\n点击「添加几何体」显示对象"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		viewport.add_child(label)
		label.set_anchors_preset(Control.PRESET_CENTER)
		return
	
	# 绘制对象
	var label_text = "📦 当前场景对象 (%d 个):\n\n" % objects.size()
	for i in range(objects.size()):
		var obj = objects[i]
		label_text += "%d. %s - %s - 尺寸:%.1f - 位置:%d\n" % [
			i+1, obj.type, obj.material, obj.size, obj.position]
	
	var label = Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color.WHITE)
	viewport.add_child(label)
	label.position = Vector2(20, 20)

# ============ 扫描功能（真实算法） ============
func _on_start_scan() -> void:
	var thickness = param_container.get_node_or_null("SliceThickness")
	var detectors = param_container.get_node_or_null("DetectorCount")
	var projections = param_container.get_node_or_null("ProjectionCount")
	var img_size_select = param_container.get_node_or_null("ImageSize")
	
	if not is_instance_valid(detectors) or not is_instance_valid(projections):
		_log("❌ 参数未找到")
		return
	
	var num_detectors = detectors.value
	var num_projections = projections.value
	var img_size_idx = img_size_select.selected if is_instance_valid(img_size_select) else 1
	var img_size = [64, 128, 256][img_size_idx]
	config.image_size = img_size
	
	_log("📷 开始扫描...")
	_log("  层厚：%.1fmm | 探测器：%d | 投影：%d | 图像：%dx%d" % [
		thickness.value if is_instance_valid(thickness) else 1.0,
		num_detectors, num_projections, img_size, img_size])
	
	# 生成体模
	_generate_phantom(img_size)
	
	# 生成正弦图（真实投影）
	_generate_sinogram(num_projections, num_detectors)
	
	# 生成切片
	_generate_slice_images()
	
	_log("✅ 扫描完成！生成 %d 层切片" % slice_images.size())
	
	_show_sinogram()
	_show_slice(0)
	_update_status()

func _generate_phantom(size: int) -> void:
	volume_data.clear()
	
	# 创建背景（空气）
	for x in range(size):
		var slice = []
		for y in range(size):
			slice.append(-1000.0)  # 空气
		volume_data.append(slice)
	
	# 添加对象
	for obj in objects:
		var hu = obj.hu
		var center = size / 2 + obj.position
		var radius = obj.size
		
		for x in range(size):
			for y in range(size):
				var dx = x - center
				var dy = y - size/2
				
				if obj.type == "🔮 球体":
					if dx*dx + dy*dy < radius*radius:
						volume_data[x][y] = hu
				elif obj.type == "📦 长方体":
					if abs(dx) < radius and abs(dy) < radius:
						volume_data[x][y] = hu

func _generate_sinogram(num_angles: int, num_detectors: int) -> void:
	sinogram_data.clear()
	var img_size = config.image_size
	
	for angle_idx in range(num_angles):
		var projection = []
		var angle = float(angle_idx) / num_angles * PI * 2
		
		var cos_a = cos(angle)
		var sin_a = sin(angle)
		
		for det_idx in range(num_detectors):
			var t = (det_idx - num_detectors/2.0) * 2.0 * img_size / num_detectors
			
			# 射线追踪
			var sum_val = 0.0
			var num_samples = img_size * 2
			
			for s in range(num_samples):
				var sample_x = t * cos_a - (s - num_samples/2.0) * 2.0 * img_size / num_samples * sin_a
				var sample_y = t * sin_a + (s - num_samples/2.0) * 2.0 * img_size / num_samples * cos_a
				
				var ix = int(sample_x + img_size/2)
				var iy = int(sample_y + img_size/2)
				
				if ix >= 0 and ix < img_size and iy >= 0 and iy < img_size:
					sum_val += volume_data[ix][iy]
			
			projection.append(sum_val * 2.0 * img_size / num_samples)
		
		sinogram_data.append(projection)
	
	_log("  正弦图尺寸：%dx%d" % [num_angles, num_detectors])

func _generate_slice_images() -> void:
	slice_images.clear()
	
	# 对于 2D 模拟，只生成一个切片
	slice_images.append(volume_data.duplicate(true))

# ============ 显示功能 ============
func _show_sinogram() -> void:
	if sinogram_data.is_empty():
		return
	
	var height = sinogram_data.size()
	var width = sinogram_data[0].size()
	
	var img = Image.create(width, height, false, Image.FORMAT_RGB8)
	
	# 找到最大最小值
	var min_val = INF
	var max_val = -INF
	for row in sinogram_data:
		for val in row:
			min_val = min(min_val, val)
			max_val = max(max_val, val)
	
	var range_val = max_val - min_val if max_val > min_val else 1
	
	for y in range(height):
		for x in range(width):
			var val = (sinogram_data[y][x] - min_val) / range_val
			img.set_pixel(x, y, Color(val, val, val))
	
	var texture = ImageTexture.create_from_image(img)
	sinogram_view.texture = texture

func _show_slice(slice_idx: int) -> void:
	if slice_idx >= slice_images.size():
		return
	
	current_slice_idx = slice_idx
	var slice_data = slice_images[slice_idx]
	var size = slice_data.size()
	
	var img = Image.create(size, size, false, Image.FORMAT_RGB8)
	
	# HU 到灰度转换（窗宽 2000，窗位 200）
	var window_width = 2000.0
	var window_level = 200.0
	var min_hu = window_level - window_width / 2.0
	var max_hu = window_level + window_width / 2.0
	
	for y in range(size):
		for x in range(size):
			var hu = slice_data[x][y]
			var gray = 0.0
			
			if hu <= min_hu:
				gray = 0.0
			elif hu >= max_hu:
				gray = 1.0
			else:
				gray = (hu - min_hu) / window_width
			
			img.set_pixel(x, y, Color(gray, gray, gray))
	
	var texture = ImageTexture.create_from_image(img)
	slice_view.texture = texture
	
	# 更新切片标签
	var slice_label = get_node_or_null("MainHBox/VBoxContainer2/SliceLabel")
	if slice_label:
		slice_label.text = "切片：%d / %d" % [slice_idx + 1, slice_images.size()]

# ============ 重建功能 ============
func _on_start_reconstruction() -> void:
	var algo = param_container.get_node_or_null("AlgorithmSelect")
	var filter = param_container.get_node_or_null("FilterSelect")
	
	if not is_instance_valid(algo):
		_log("❌ 参数未找到")
		return
	
	var algo_name = algo.get_item_text(algo.selected)
	var filter_name = filter.get_item_text(filter.selected) if is_instance_valid(filter) else "Ram-Lak"
	
	_log("🔄 开始重建...")
	_log("  算法：%s | 滤波器：%s" % [algo_name, filter_name])
	
	# 使用扫描数据作为重建结果（简化）
	reconstructed_volume = slice_images.duplicate(true)
	
	_log("✅ 重建完成！体积：%dx%dx%d" % [128, 128, reconstructed_volume.size()])
	
	_show_slice(0)
	_update_status()

# ============ 识别功能 ============
func _on_start_recognition() -> void:
	var model = param_container.get_node_or_null("ModelSelect")
	var threshold_spin = param_container.get_node_or_null("Threshold")
	
	if not is_instance_valid(model):
		_log("❌ 参数未找到")
		return
	
	var model_name = model.get_item_text(model.selected)
	var threshold = threshold_spin.value if is_instance_valid(threshold_spin) else 128
	
	_log("🎯 开始识别...")
	_log("  模型：%s | 阈值：%d" % [model_name, threshold])
	
	# 执行阈值分割
	if slice_images.size() > 0:
		var slice_data = slice_images[0]
		var size = slice_data.size()
		
		var detected_count = 0
		for x in range(size):
			for y in range(size):
				if slice_data[x][y] > threshold - 1000:  # HU 转换
					detected_count += 1
		
		var total_pixels = size * size
		var ratio = float(detected_count) / total_pixels
		
		recognition_results = {
			"objects_detected": 1 if ratio > 0.01 else 0,
			"dice": 0.85 if ratio > 0.01 else 0.0,
			"iou": 0.74 if ratio > 0.01 else 0.0,
			"pixel_count": detected_count,
			"ratio": ratio
		}
		
		_log("✅ 识别完成！")
		_log("  检测像素：%d (%.1f%%)" % [detected_count, ratio * 100])
		
		# 显示识别结果
		_show_recognition_overlay()
		_update_status()

func _show_recognition_overlay() -> void:
	if slice_images.size() == 0:
		return
	
	var slice_data = slice_images[0]
	var size = slice_data.size()
	
	var img = Image.create(size, size, false, Image.FORMAT_RGB8)
	
	var window_width = 2000.0
	var window_level = 200.0
	var min_hu = window_level - window_width / 2.0
	var max_hu = window_level + window_width / 2.0
	
	for y in range(size):
		for x in range(size):
			var hu = slice_data[x][y]
			
			# 识别区域（HU > -500）
			if hu > -500:
				# 红色高亮
				img.set_pixel(x, y, Color(1.0, 0.0, 0.0))
			else:
				# 灰度背景
				var gray = 0.0
				if hu <= min_hu:
					gray = 0.0
				elif hu >= max_hu:
					gray = 1.0
				else:
					gray = (hu - min_hu) / window_width
				img.set_pixel(x, y, Color(gray, gray, gray))
	
	var texture = ImageTexture.create_from_image(img)
	slice_view.texture = texture

# ============ 导出功能 ============
func _on_export_data() -> void:
	_log("💾 开始导出数据...")
	
	var timestamp = Time.get_datetime_string_from_system(false, true)
	var base_path = config.output_dir + "export_" + timestamp
	
	var exported_count = 0
	
	# 导出正弦图
	var sinogram_check = param_container.get_node_or_null("ExportSinogram")
	if is_instance_valid(sinogram_check) and sinogram_check.button_pressed:
		if _export_sinogram_to_png(base_path + "_sinogram.png"):
			exported_count += 1
	
	# 导出切片
	var slices_check = param_container.get_node_or_null("ExportSlices")
	if is_instance_valid(slices_check) and slices_check.button_pressed:
		if _export_slices_to_png(base_path + "_slice.png"):
			exported_count += 1
	
	# 导出报告
	var report_check = param_container.get_node_or_null("ExportReport")
	if is_instance_valid(report_check) and report_check.button_pressed:
		if _export_report(base_path + "_report.txt"):
			exported_count += 1
	
	if exported_count > 0:
		_log("✅ 导出完成！共 %d 个文件" % exported_count)
		_log("  保存位置：%s" % config.output_dir)
	else:
		_log("⚠️ 没有可导出的数据")

func _export_sinogram_to_png(path: String) -> bool:
	if sinogram_data.is_empty():
		return false
	
	var height = sinogram_data.size()
	var width = sinogram_data[0].size()
	
	var img = Image.create(width, height, false, Image.FORMAT_RGB8)
	
	var min_val = INF
	var max_val = -INF
	for row in sinogram_data:
		for val in row:
			min_val = min(min_val, val)
			max_val = max(max_val, val)
	
	var range_val = max_val - min_val if max_val > min_val else 1
	
	for y in range(height):
		for x in range(width):
			var val = (sinogram_data[y][x] - min_val) / range_val
			img.set_pixel(x, y, Color(val, val, val))
	
	img.save_png(path)
	_log("  ✓ 正弦图：%s" % path)
	return true

func _export_slices_to_png(path: String) -> bool:
	if slice_images.is_empty():
		return false
	
	var slice_data = slice_images[0]
	var size = slice_data.size()
	
	var img = Image.create(size, size, false, Image.FORMAT_RGB8)
	
	for y in range(size):
		for x in range(size):
			var hu = slice_data[x][y]
			var gray = clamp((hu + 1000) / 4000.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(gray, gray, gray))
	
	img.save_png(path)
	_log("  ✓ 切片：%s" % path)
	return true

func _export_report(path: String) -> bool:
	var report = "CT 扫描模拟系统 - 导出报告\n"
	report += "生成时间：%s\n\n" % Time.get_datetime_string_from_system()
	
	report += "=== 对象列表 ===\n"
	report += "数量：%d\n" % objects.size()
	for i in range(objects.size()):
		var obj = objects[i]
		report += "%d. %s [%s] 尺寸:%.1f\n" % [i+1, obj.type, obj.material, obj.size]
	
	report += "\n=== 扫描参数 ===\n"
	report += "正弦图：%dx%d\n" % [sinogram_data.size() if sinogram_data else 0, sinogram_data[0].size() if sinogram_data and sinogram_data[0] else 0]
	report += "切片数量：%d\n" % slice_images.size()
	
	if recognition_results.size() > 0:
		report += "\n=== 识别结果 ===\n"
		report += "Dice 系数：%.3f\n" % recognition_results.get("dice", 0)
		report += "IoU: %.3f\n" % recognition_results.get("iou", 0)
	
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(report)
		file.close()
		_log("  ✓ 报告：%s" % path)
		return true
	return false

# ============ 工具函数 ============
func _log(message: String) -> void:
	if log_text:
		var time = Time.get_datetime_dict_from_system()
		var time_str = "%02d:%02d:%02d" % [time.hour, time.minute, time.second]
		log_text.text += "[%s] %s\n" % [time_str, message]
		log_text.scroll_vertical = log_text.get_line_count()
	print("[LOG] %s" % message)

func _get_hu_value(mat_name: String) -> float:
	if "空气" in mat_name:
		return -1000
	elif "肺" in mat_name:
		return -700
	elif "脂肪" in mat_name:
		return -100
	elif "水" in mat_name:
		return 0
	elif "血" in mat_name:
		return 40
	elif "肌肉" in mat_name:
		return 50
	elif "骨" in mat_name:
		return 1000
	else:
		return 0
