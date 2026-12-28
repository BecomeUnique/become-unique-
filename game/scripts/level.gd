class_name Level
extends Node3D
## Builds one level from data and runs its simulation, one physics tick at a time.

signal finished
signal echo_lost(at: Vector3)
signal block_started
signal plate_pressed

const INK := Color(0.93, 0.94, 0.97)

var data: Dictionary
var player: Player
var echoes: Array[Echo] = []
var movers: Array[Mover] = []
var tick := 0
## The recording and the echoes start with the player's first step.
var running := false
var done := false
var _recording := PackedVector3Array()
var _plates: Array[Dictionary] = []
var _region: NavigationRegion3D
var _solids: Array[Node3D] = []


func _init(level_data: Dictionary, who: Player) -> void:
	data = level_data
	player = who


func _ready() -> void:
	for i: int in data.boxes.size():
		var body := StaticBody3D.new()
		_build_block(body, data.boxes[i], i)
	for i: int in data.movers.size():
		_build_mover(data.movers[i], i)
	for spec: Dictionary in data.plates:
		_build_plate(spec)
	_build_exit()
	_build_text()
	_build_scenery()
	_region = NavigationRegion3D.new()
	add_child(_region)
	# Use a new mesh on the next physics frame, not whenever a thread finishes.
	NavigationServer3D.map_set_use_async_iterations(get_world_3d().navigation_map, false)
	NavigationServer3D.region_set_use_async_iterations(_region.get_rid(), false)
	restart()


func echoes_left() -> int:
	return data.echoes - echoes.size()


## The run so far becomes an echo, and the level starts again.
func split() -> bool:
	if done or echoes_left() <= 0 or _recording.size() < 30:
		return false
	var echo := Echo.new(_recording.duplicate())
	echo.dissolved.connect(func(at: Vector3) -> void: echo_lost.emit(at))
	echoes.append(echo)
	add_child(echo)
	restart()
	return true


func undo_echo() -> void:
	if not echoes.is_empty():
		echoes.pop_back().queue_free()
	restart()


func clear_echoes() -> void:
	for echo: Echo in echoes:
		echo.queue_free()
	echoes.clear()
	restart()


func restart() -> void:
	tick = 0
	running = false
	_recording.clear()
	for mover: Mover in movers:
		mover.reset()
	for plate: Dictionary in _plates:
		plate.down = false
	for echo: Echo in echoes:
		echo.reset()
	player.place(data.spawn)
	bake()


func _physics_process(delta: float) -> void:
	if done:
		player.step(delta)
		return
	if not running and player.active and player.is_walking():
		running = true
	if running:
		for echo: Echo in echoes:
			echo.step(tick, delta)
		_recording.append(player.position)
		tick += 1
	_update_plates(delta)
	for mover: Mover in movers:
		mover.open = mover.plates.all(func(i: int) -> bool: return _plates[i].down)
		mover.step(delta)
	player.step(delta)
	if player.position.y < data.spawn.y - 14.0:
		restart()
	elif player.position.distance_to(data.exit) < 1.0:
		done = true
		player.active = false
		player.stop()
		finished.emit()


func _update_plates(delta: float) -> void:
	for plate: Dictionary in _plates:
		var down: bool = plate.latch and plate.down
		down = down or _stands_on(player.position, plate.at)
		for echo: Echo in echoes:
			down = down or (echo.alive and running and _stands_on(echo.position, plate.at))
		if down and not plate.down:
			plate_pressed.emit()
		plate.down = down
		plate.glow = move_toward(plate.glow, 1.0 if down else 0.0, delta * 3.0)
		(plate.node as Node3D).position.y = plate.at.y - 0.05 * plate.glow
		(plate.material as StandardMaterial3D).emission_energy_multiplier = lerpf(0.0, 2.2, plate.glow)
		(plate.light as OmniLight3D).light_energy = plate.glow * 1.6


func _stands_on(at: Vector3, plate: Vector3) -> bool:
	return absf(at.x - plate.x) < 1.15 and absf(at.z - plate.z) < 1.15 and absf(at.y - plate.y) < 0.5


## Recast bake from the current block positions. The level is small, so it runs synchronously.
func bake() -> void:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	var source := NavigationMeshSourceGeometryData3D.new()
	for solid: Node3D in _solids:
		if solid is Mover and (solid as Mover).moving:
			continue
		var at := (solid as Mover).at if solid is Mover else solid.position
		var box := BoxMesh.new()
		var size: Vector3 = solid.get_meta("size")
		# Only the top slab matters for walking.
		box.size = Vector3(size.x, 3.0, size.z)
		source.add_faces(box.get_faces(), Transform3D(Basis.IDENTITY, at + Vector3.UP * (size.y * 0.5 - 1.5)))
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	_region.navigation_mesh = mesh
	_repath_later()


func _repath_later() -> void:
	# The navigation map picks up the new mesh on the next physics frames.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(player) and is_inside_tree():
		player.repath()


func _build_block(body: PhysicsBody3D, box: Array, index: int) -> void:
	var size := Vector3(box[3], box[4], box[5])
	body.position = Vector3(box[0], box[1] - size.y * 0.5, box[2])
	body.set_meta("size", size)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	body.add_child(node)
	body.add_child(_mesh(size, index * 31 + 5, Color(0.5, 0.5, 0.52)))
	add_child(body)
	_solids.append(body)


func _build_mover(spec: Dictionary, index: int) -> void:
	var mover := Mover.new()
	mover.plates = spec.plates
	mover.speed = spec.get("speed", 8.0)
	_build_block(mover, spec.box, index + 40)
	mover.home = mover.position
	mover.target = spec.to - Vector3(0, spec.box[4] * 0.5, 0)
	mover.started.connect(func() -> void:
		block_started.emit()
		bake())
	mover.settled.connect(bake)
	movers.append(mover)


func _mesh(size: Vector3, seed_value: int, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Concrete.block(size, seed_value)
	node.material_override = Concrete.material(tint, Vector3(seed_value * 3.7, 0.0, seed_value * 1.9))
	return node


func _build_plate(spec: Dictionary) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.045)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.98, 0.93)
	var holder := Node3D.new()
	holder.position = spec.at
	# A thin frame reads as a plate from far away and leaves the figure visible.
	for side: Array in [[Vector3(0, 0, 1.05), Vector3(2.3, 0.14, 0.2)], [Vector3(0, 0, -1.05), Vector3(2.3, 0.14, 0.2)],
			[Vector3(1.05, 0, 0), Vector3(0.2, 0.14, 1.9)], [Vector3(-1.05, 0, 0), Vector3(0.2, 0.14, 1.9)]]:
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = side[1]
		bar.mesh = mesh
		bar.position = side[0]
		bar.material_override = mat
		holder.add_child(bar)
	var light := OmniLight3D.new()
	light.position.y = 0.9
	light.omni_range = 5.0
	light.light_energy = 0.0
	holder.add_child(light)
	add_child(holder)
	_plates.append({at = spec.at, latch = spec.get("latch", false), down = false, glow = 0.0, node = holder, material = mat, light = light})


func _build_exit() -> void:
	var frame := Color(0.5, 0.5, 0.52)
	for part: Array in [[Vector3(-1.35, 2.1, -0.9), Vector3(0.9, 4.2, 1.2)], [Vector3(1.35, 2.1, -0.9), Vector3(0.9, 4.2, 1.2)],
			[Vector3(0, 4.7, -0.9), Vector3(3.6, 1.0, 1.2)]]:
		var node := _mesh(part[1], int(part[0].x * 10.0) + 90, frame)
		node.position = data.exit + part[0]
		add_child(node)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.99, 0.96)
	var door := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 4.2)
	door.mesh = quad
	door.position = data.exit + Vector3(0, 2.1, -0.7)
	door.material_override = glow
	add_child(door)
	var light := OmniLight3D.new()
	light.position = data.exit + Vector3(0, 1.8, 0.8)
	light.omni_range = 8.0
	light.light_energy = 2.2
	add_child(light)


func _build_text() -> void:
	# Lettering set on the concrete, hidden and revealed as blocks move in front of it.
	var first: Array = data.boxes[0]
	var last: Array = data.boxes[-1]
	_label(data.text, Vector3(first[0], first[1] - 2.6, first[2] + first[5] * 0.5 + 0.06), 0.62)
	_label(data.name, Vector3(last[0], last[1] - 2.6, last[2] + last[5] * 0.5 + 0.06), 1.1)


func _label(text: String, at: Vector3, height: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = preload("res://scripts/type.gd").wide()
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = INK
	label.position = at
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.line_spacing = 8.0
	add_child(label)


func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(data.name)
	var tint := Color(0.42, 0.42, 0.46)
	var left: float = data.boxes[0][0] - 26.0
	var right: float = data.boxes[-1][0] + 26.0
	var x := left
	while x < right:
		var size := Vector3(rng.randf_range(7, 17), rng.randf_range(24, 62), rng.randf_range(8, 14))
		var node := _mesh(size, rng.randi_range(100, 999), tint)
		node.position = Vector3(x, rng.randf_range(-24, -4), rng.randf_range(-46, -30))
		add_child(node)
		x += size.x * rng.randf_range(0.85, 1.5)
	var wall := _mesh(Vector3(right - left + 60, 30, 6), 77, tint)
	wall.position = Vector3((left + right) * 0.5, -9, -56)
	add_child(wall)
	for i: int in 4:
		var low := _mesh(Vector3(rng.randf_range(10, 20), 16, rng.randf_range(6, 10)), 200 + i, tint)
		low.position = Vector3(lerpf(left, right, (i + 0.5) / 4.0), rng.randf_range(-27, -23), rng.randf_range(2, 14))
		add_child(low)
