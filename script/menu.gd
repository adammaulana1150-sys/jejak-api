extends Control

@export_file("*.tscn") var start_scene_path: String = "res://scenes/game_3d.tscn"
@export var camera_settings_offset: Vector2 = Vector2(400.0, 0.0)
@export var tween_duration: float = 0.4

@onready var camera: Camera2D = get_node_or_null("Camera2D") as Camera2D
@onready var settings_panel: Control = get_node_or_null("settings_panel") as Control
@onready var volume_slider: HSlider = _find_first_hslider("volume slider", "HSlider", "volume")
@onready var brightness_slider: HSlider = _find_first_hslider("brightness slider", "brightness", "Brightness")
@onready var start_button: Control = _find_first_control("start", "play")
@onready var settings_button: Control = _find_first_control("settings")
@onready var quit_button: Control = _find_first_control("quit")
@onready var back_button: Control = _find_first_control("back")

var settings_open: bool = false
var camera_home_position: Vector2
var active_tween: Tween
var brightness_overlay: ColorRect

func _ready() -> void:
	if camera == null:
		camera = Camera2D.new()
		camera.name = "Camera2D"
		camera.position = get_viewport_rect().size * 0.5
		add_child(camera)
	camera.make_current()
	camera_home_position = camera.global_position
	if settings_panel != null:
		settings_panel.visible = false

	var old_tween_node: Node = get_node_or_null("Tween")
	if old_tween_node != null:
		old_tween_node.queue_free()

	_connect_action(start_button, _on_start_pressed)
	_connect_action(settings_button, _on_settings_pressed)
	_connect_action(quit_button, _on_quit_pressed)
	_connect_action(back_button, _on_back_pressed)

	if volume_slider != null:
		volume_slider.value_changed.connect(_on_volume_changed)
		volume_slider.min_value = 0.0
		volume_slider.max_value = 1.0
		volume_slider.step = 0.01

		var master_bus: int = AudioServer.get_bus_index("Master")
		if master_bus >= 0:
			volume_slider.value = db_to_linear(AudioServer.get_bus_volume_db(master_bus))

	_setup_brightness_overlay()
	if brightness_slider != null:
		brightness_slider.min_value = 0.0
		brightness_slider.max_value = 100.0
		brightness_slider.step = 1.0
		brightness_slider.value = 100.0
		brightness_slider.value_changed.connect(_on_brightness_changed)
		_on_brightness_changed(brightness_slider.value)

func _on_start_pressed() -> void:
	if start_scene_path.is_empty():
		push_warning("Start scene is not assigned. Set the 'start scene path' export in the Inspector.")
		return

	get_tree().change_scene_to_file(start_scene_path)

func _on_settings_pressed() -> void:
	if settings_open:
		return

	settings_open = true
	if settings_panel != null:
		settings_panel.visible = true
	kill_active_tween()

	if camera == null:
		return

	active_tween = create_tween()
	active_tween.set_ease(Tween.EASE_IN_OUT)
	active_tween.set_trans(Tween.TRANS_CUBIC)
	active_tween.tween_property(
		camera,
		"global_position",
		camera_home_position + camera_settings_offset,
		tween_duration
	)

func _on_back_pressed() -> void:
	if not settings_open:
		return

	settings_open = false
	kill_active_tween()

	if camera == null:
		if settings_panel != null:
			settings_panel.visible = false
		return

	active_tween = create_tween()
	active_tween.set_ease(Tween.EASE_IN_OUT)
	active_tween.set_trans(Tween.TRANS_CUBIC)
	active_tween.tween_property(
		camera,
		"global_position",
		camera_home_position,
		tween_duration
	)
	active_tween.finished.connect(_on_back_tween_finished)

func _on_back_tween_finished() -> void:
	if not settings_open:
		if settings_panel != null:
			settings_panel.visible = false
	active_tween = null

func _on_volume_changed(value: float) -> void:
	var master_bus: int = AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(value))

func _on_brightness_changed(value: float) -> void:
	if brightness_overlay == null:
		return

	var brightness: float = clampf(value / 100.0, 0.0, 1.0)
	brightness_overlay.color.a = (1.0 - brightness) * 0.75

func _on_quit_pressed() -> void:
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return

	var mouse_event: InputEventMouseButton = event
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return

	_check_label_click(start_button, _on_start_pressed, mouse_event.position)
	_check_label_click(settings_button, _on_settings_pressed, mouse_event.position)
	_check_label_click(quit_button, _on_quit_pressed, mouse_event.position)
	_check_label_click(back_button, _on_back_pressed, mouse_event.position)

func _check_label_click(action_node: Control, action: Callable, position: Vector2) -> void:
	if action_node != null and action_node is not BaseButton:
		var local_position: Vector2 = action_node.get_global_transform_with_canvas().affine_inverse() * position
		if Rect2(Vector2.ZERO, action_node.size).has_point(local_position):
			action.call()

func kill_active_tween() -> void:
	if active_tween != null and active_tween.is_valid():
		active_tween.kill()
	active_tween = null

func _setup_brightness_overlay() -> void:
	var existing_overlay: CanvasLayer = get_node_or_null("BrightnessOverlay") as CanvasLayer
	if existing_overlay != null:
		brightness_overlay = existing_overlay.get_node_or_null("Overlay") as ColorRect
		if brightness_overlay == null:
			return
	else:
		existing_overlay = CanvasLayer.new()
		existing_overlay.name = "BrightnessOverlay"
		existing_overlay.layer = 100
		add_child(existing_overlay)

		brightness_overlay = ColorRect.new()
		brightness_overlay.name = "Overlay"
		brightness_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
		brightness_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		brightness_overlay.anchor_right = 1.0
		brightness_overlay.anchor_bottom = 1.0
		brightness_overlay.offset_left = 0.0
		brightness_overlay.offset_top = 0.0
		brightness_overlay.offset_right = 0.0
		brightness_overlay.offset_bottom = 0.0
		existing_overlay.add_child(brightness_overlay)

func _find_first_hslider(first_name: String, second_name: String, third_name: String = "") -> HSlider:
	for node_name: String in [first_name, second_name, third_name]:
		if node_name.is_empty():
			continue
		var node: Node = get_node_or_null(node_name)
		if node is HSlider:
			return node

	var found: Node = find_child(first_name, true, false)
	if found is HSlider:
		return found
	found = find_child(second_name, true, false)
	if found is HSlider:
		return found
	return null

func _find_first_control(first_name: String, second_name: String = "") -> Control:
	for node_name: String in [first_name, second_name]:
		if node_name.is_empty():
			continue
		var node: Node = get_node_or_null(node_name)
		if node is Control:
			return node

	for node_name: String in [first_name, second_name]:
		if node_name.is_empty():
			continue
		var found: Node = find_child(node_name, true, false)
		if found is Control:
			return found
	return null

func _connect_action(action_node: Control, action: Callable) -> void:
	if action_node == null:
		return

	if action_node is BaseButton:
		action_node.pressed.connect(action)
	else:
		action_node.mouse_filter = Control.MOUSE_FILTER_STOP
