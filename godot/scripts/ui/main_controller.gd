extends Control
## 主界面控制器 - 科研版

var current_mode: int = 0
var param_container: VBoxContainer
var log_text: TextEdit

func _ready() -> void:
	_setup_ui()
	_log("CT 扫描模拟系统（科研版）已启动")

func _setup_ui() -> void:
	var main_hbox = HBoxContainer.new()
	main_hbox.name = "MainHBox"
	main_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(main_hbox)
	
	# 左侧边栏
	var sidebar_vbox = VBoxContainer.new()
	sidebar_vbox.custom_minimum_size = Vector2(200, 0)
	main_hbox.add_child(sidebar_vbox)
	
	var title = Label.new()
	title.text = "🏥 CT 扫描模拟（科研版）"
	title.add_theme_font_size_override("font_size", 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_vbox.add_child(title)
	sidebar_vbox.add_child(HSeparator.new())
	
	# 导航按钮
	_create_nav_button("📐 设计", sidebar_vbox, 0)
	_create_nav_button("📷 扫描", sidebar_vbox, 1)
	_create_nav_button("🔄 重建", sidebar_vbox, 2)
	_create_nav_button("🎯 识别", sidebar_vbox, 3)
	_create_nav_button("📊 实验", sidebar_vbox, 4)
	
	sidebar_vbox.add_child(HSeparator.new())
	
	# 日志
	var log_panel = _create_log_panel()
	sidebar_vbox.add_child(log_panel)
	
	# 中间区域
	var center_vbox = VBoxContainer.new()
	center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_hbox.add_child(center_vbox)
	
	var welcome = Label.new()
	welcome.text = "欢迎使用 CT 扫描模拟系统（科研版）\n\n请选择左侧功能模块"
	welcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	welcome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	welcome.add_theme_font_size_override("font_size", 18)
	center_vbox.add_child(welcome)
	
	# 右侧参数面板
	var right_panel = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(300, 0)
	main_hbox.add_child(right_panel)
	
	var right_vbox = VBoxContainer.new()
	right_panel.add_child(right_vbox)
	
	var param_title = Label.new()
	param_title.text = "⚙️ 参数设置"
	param_title.add_theme_font_size_override("font_size", 14)
	right_vbox.add_child(param_title)
	right_vbox.add_child(HSeparator.new())
	
	param_container = VBoxContainer.new()
	right_vbox.add_child(param_container)
	
	var info = Label.new()
	info.text = "请选择功能模块"
	param_container.add_child(info)

func _create_nav_button(text: String, parent: Control, mode: int) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.toggle_mode = true
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.set_meta("mode", mode)
	btn.pressed.connect(_on_nav_button_pressed.bind(btn, mode))
	parent.add_child(btn)
	return btn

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

func _on_nav_button_pressed(_button: Button, mode: int) -> void:
	current_mode = mode
	var mode_names = ["设计", "扫描", "重建", "识别", "实验"]
	_log("切换到 %s 模式" % mode_names[mode])

func _log(message: String) -> void:
	if log_text:
		var time = Time.get_datetime_dict_from_system()
		var time_str = "%02d:%02d:%02d" % [time.hour, time.minute, time.second]
		log_text.text += "[%s] %s\n" % [time_str, message]
		log_text.scroll_vertical = log_text.get_line_count()
	print("[LOG] %s" % message)
