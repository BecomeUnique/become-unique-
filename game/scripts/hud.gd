class_name Hud
extends CanvasLayer
## Film overlay, title, and the three controls.

signal split_pressed
signal undo_pressed
signal restart_pressed
signal begin_pressed

const Type := preload("res://scripts/type.gd")

var _title: Control
var _heading: Label
var _sub: Label
var _bar: HBoxContainer
var _split: Button
var _undo: Button
var _fade: ColorRect
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	var film := ColorRect.new()
	film.material = ShaderMaterial.new()
	film.material.shader = preload("res://shaders/film.gdshader")
	_fill(film)
	_title = Control.new()
	_fill(_title)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.anchor_top = 0.24
	box.anchor_bottom = 0.24
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(box)
	_heading = _label(box, 64, 600)
	_sub = _label(box, 22, 400)
	_title.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			begin_pressed.emit())

	_bar = HBoxContainer.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -26
	_bar.add_theme_constant_override("separation", 12)
	add_child(_bar)
	_undo = _button("Togli eco", undo_pressed)
	_split = _button("Sdoppiati", split_pressed, true)
	_button("Da capo", restart_pressed)

	_toast = _label(self, 22, 400)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 40
	_toast.modulate.a = 0.0

	_fade = ColorRect.new()
	_fade.color = Color(0.035, 0.038, 0.06)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(_fade)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_title("MONOLITE", "Tocca per entrare" if DisplayServer.is_touchscreen_available() else "Clicca per entrare.  WASD o clic per camminare")


func show_title(heading: String, sub: String) -> void:
	_heading.text = heading
	_sub.text = sub
	_title.visible = true
	_bar.visible = false


func set_narrow(narrow: bool) -> void:
	_heading.add_theme_font_size_override("font_size", 46 if narrow else 64)


func hide_title() -> void:
	_title.visible = false
	_bar.visible = true


func update_echoes(left: int, used: int, total: int) -> void:
	_split.visible = total > 0
	_undo.visible = total > 0
	_split.disabled = left <= 0
	_split.text = "Sdoppiati  ×%d" % left
	_undo.disabled = used == 0


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.3)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func fade(to: float, time: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", to, time)
	return tween


func _fill(node: Control) -> void:
	add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if node is ColorRect:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _label(parent: Node, size: int, weight: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Type.wide(weight, size / 8 if weight > 400 else 1))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(text: String, pressed: Signal, main := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 58)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		var level: float = {"normal": 0.0, "hover": 0.08, "pressed": 0.16, "disabled": -0.04}[state]
		style.bg_color = Color(0.9 - level, 0.9 - level, 0.93 - level) if main else Color(0.1 + level, 0.105 + level, 0.15 + level, 0.88)
		if state == "disabled":
			style.bg_color = Color(0.1, 0.105, 0.15, 0.5)
		style.set_corner_radius_all(2)
		style.content_margin_left = 22
		style.content_margin_right = 22
		button.add_theme_stylebox_override(state, style)
	var ink := Color(0.06, 0.065, 0.1) if main else Color(0.93, 0.94, 0.97)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", Color(0.6, 0.61, 0.68))
	button.pressed.connect(func() -> void: pressed.emit())
	_bar.add_child(button)
	return button
