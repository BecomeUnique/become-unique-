extends Node3D
## Game flow: camera, light, input, and the slab that wipes between levels.

const SAVE := "user://monolite.cfg"
const CAMERA_PITCH := 0.36
const CAMERA_YAW := -0.2

var level: Level
var index := 0
var playing := false
var player: Player
var hud: Hud
var sfx: Sfx
var _camera: Camera3D
var _slab: MeshInstance3D
var _focus := Vector3.ZERO
var _busy := false
var _marker: MeshInstance3D
var _step_distance := 0.0
var _last_position := Vector3.ZERO
var _time := 0.0
var _burst: CPUParticles3D
var _motes: CPUParticles3D


func _ready() -> void:
	_build_world()
	player = Player.new()
	player.camera_yaw = CAMERA_YAW
	add_child(player)
	sfx = Sfx.new()
	add_child(sfx)
	hud = Hud.new()
	add_child(hud)
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	hud.begin_pressed.connect(_begin)
	hud.split_pressed.connect(split)
	hud.undo_pressed.connect(undo)
	hud.restart_pressed.connect(reset_level)
	var config := ConfigFile.new()
	if config.load(SAVE) == OK:
		index = clampi(config.get_value("game", "level", 0), 0, Levels.ALL.size() - 1)
	load_level(index)
	hud.fade(0.0, 1.8)


## Keeps buttons finger-sized on phones, and spares their GPU the full pixel density.
func _fit_window() -> void:
	var window := get_window()
	var density := maxf(1.0, DisplayServer.screen_get_scale()) if OS.has_feature("web") else 1.0
	var area := Vector2(window.size) / density
	var zoom := 1.0
	if area.x < 500.0:
		zoom = area.x / 500.0
	elif area.y > 800.0:
		zoom = area.y / 800.0
	window.content_scale_size = Vector2i((area / zoom).round())
	window.scaling_3d_scale = clampf(1.6 / density, 0.5, 1.0)
	hud.set_narrow(area.x < area.y)


func load_level(which: int) -> void:
	index = which
	if level:
		level.queue_free()
		remove_child(level)
	level = Level.new(Levels.ALL[which], player)
	level.finished.connect(_on_finished)
	level.echo_lost.connect(func(at: Vector3) -> void:
		_puff(at + Vector3.UP)
		sfx.play("lost")
		hud.toast("Un eco ha perso la strada"))
	level.block_started.connect(func() -> void: sfx.play("block"))
	level.plate_pressed.connect(func() -> void: sfx.play("plate"))
	add_child(level)
	_focus = _focus_target()
	_update_hud()


func split() -> void:
	if not _can_act():
		return
	var at := player.position
	if level.split():
		sfx.play("split")
		_puff(at + Vector3.UP)
		_focus = _focus.lerp(_focus_target(), 0.3)
	elif level.echoes_left() > 0:
		hud.toast("Prima cammina: l'eco ripete i tuoi passi")
	_update_hud()


func undo() -> void:
	if _can_act():
		level.undo_echo()
		_update_hud()


func reset_level() -> void:
	if _can_act():
		level.clear_echoes()
		_update_hud()


func _can_act() -> bool:
	return playing and not _busy and not level.done


func _begin() -> void:
	if _busy:
		return
	playing = true
	player.active = true
	hud.hide_title()
	sfx.play("drone")
	_update_hud()


func _on_finished() -> void:
	sfx.play("exit")
	_busy = true
	var last := index == Levels.ALL.size() - 1
	var next := 0 if last else index + 1
	var config := ConfigFile.new()
	config.set_value("game", "level", next)
	config.save(SAVE)
	await get_tree().create_timer(0.7).timeout
	sfx.play("block")
	# A dark monolith crosses right in front of the lens and hides the change of level.
	_slab.visible = true
	_slab.position = Vector3(16, 0, -6)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_slab, "position:x", 0.0, 1.3)
	await tween.finished
	load_level(next)
	if last:
		playing = false
		player.active = false
		hud.show_title("ERI SEMPRE TU", "Tocca per ricominciare")
	await get_tree().create_timer(0.35).timeout
	tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_slab, "position:x", -16.0, 1.3)
	await tween.finished
	_slab.visible = false
	_busy = false
	player.active = playing


func _update_hud() -> void:
	hud.update_echoes(level.echoes_left(), level.echoes.size(), level.data.echoes)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if not playing:
			_begin()
			return
		match event.physical_keycode:
			KEY_E, KEY_SPACE:
				split()
			KEY_Q:
				undo()
			KEY_R:
				reset_level()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _can_act():
		_tap(event.position)


func _tap(at: Vector2) -> void:
	var from := _camera.project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(at) * 300.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var point := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, hit.position)
	player.walk_to(point)
	_marker.position = point + Vector3.UP * 0.06
	_marker.visible = true
	_marker.scale = Vector3.ONE * 1.6
	_marker.transparency = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_marker, "scale", Vector3.ONE * 0.6, 0.5)
	tween.tween_property(_marker, "transparency", 1.0, 0.5)


func _physics_process(_delta: float) -> void:
	player.stick = Vector2(
		float(_key(KEY_D, KEY_RIGHT)) - float(_key(KEY_A, KEY_LEFT)),
		float(_key(KEY_S, KEY_DOWN)) - float(_key(KEY_W, KEY_UP))) if _can_act() else Vector2.ZERO
	_step_distance += player.position.distance_to(_last_position) if player.is_on_floor() else 0.0
	_last_position = player.position
	if _step_distance > 1.5:
		_step_distance = 0.0
		if player.figure.speed > 1.0:
			sfx.play("step")


func _key(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


func _focus_target() -> Vector3:
	return player.position + Vector3(2.5, 0.6, 0)


func _process(delta: float) -> void:
	_time += delta
	var target := player.get_global_transform_interpolated().origin + Vector3(2.5, 0.6, 0)
	target.y = maxf(target.y, -3.0)
	_focus = _focus.lerp(target, 1.0 - exp(-delta * 1.8))
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / view.y
	# Keep about the same width in view on a narrow phone.
	var distance := 58.0 * clampf(1.45 / aspect, 0.9, 2.1)
	if not playing:
		distance *= 0.62
	var yaw := CAMERA_YAW + sin(_time * 0.11) * 0.05
	var pitch := CAMERA_PITCH + sin(_time * 0.08) * 0.015
	_camera.basis = Basis.from_euler(Vector3(-pitch, yaw, 0))
	var goal := _focus + _camera.basis.z * distance
	_camera.position = goal if _time < 0.1 else _camera.position.lerp(goal, 1.0 - exp(-delta * 4.0))
	_motes.position = _focus


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.27, 0.285, 0.39)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.66)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.27, 0.285, 0.39)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	env.fog_height = -13.0
	env.fog_height_density = 0.07
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.95, 1.0, -0.3), Vector3.ZERO)
	sun.light_color = Color(1.0, 0.985, 0.95)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.06
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)

	# A faint light from the lens side keeps some texture on the dark fronts.
	var fill := DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(-0.5, 0.35, 1.0), Vector3.ZERO)
	fill.light_color = Color(0.7, 0.76, 1.0)
	fill.light_energy = 0.13
	fill.light_specular = 0.0
	add_child(fill)

	_camera = Camera3D.new()
	_camera.fov = 24.0
	_camera.near = 1.0
	_camera.far = 260.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()

	_slab = MeshInstance3D.new()
	_slab.mesh = Concrete.block(Vector3(12, 12, 1.5), 11, 0.1)
	_slab.material_override = Concrete.material(Color(0.1, 0.1, 0.13), Vector3.ZERO)
	_slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slab.visible = false
	_camera.add_child(_slab)

	_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.52
	_marker.mesh = ring
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(0.2, 0.21, 0.3)
	_marker.material_override = glow
	_marker.visible = false
	_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_marker)

	_motes = _dust(110, 9.0, 0.05)
	_motes.emission_box_extents = Vector3(24, 10, 12)
	_motes.direction = Vector3(1, 0.2, 0)
	_motes.initial_velocity_min = 0.2
	_motes.initial_velocity_max = 0.7
	_motes.gravity = Vector3.ZERO
	_motes.preprocess = 9.0
	_motes.emitting = true
	_burst = _dust(70, 1.5, 0.11)
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.emission_box_extents = Vector3(0.2, 0.75, 0.15)
	_burst.spread = 180.0
	_burst.initial_velocity_min = 0.3
	_burst.initial_velocity_max = 1.7
	_burst.damping_min = 0.8
	_burst.damping_max = 1.6
	_burst.gravity = Vector3(0, 0.35, 0)


## CPU particles: the web build is a low-end target.
func _dust(amount: int, lifetime: float, size: float) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.emitting = false
	node.amount = amount
	node.lifetime = lifetime
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	node.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.9, 0.9, 1.0, 0.0))
	ramp.add_point(0.2, Color(0.9, 0.9, 1.0, 0.6))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.9, 0.9, 1.0, 0.0))
	node.color_ramp = ramp
	add_child(node)
	return node


func _puff(at: Vector3) -> void:
	_burst.position = at
	_burst.reset_physics_interpolation()
	_burst.restart()
