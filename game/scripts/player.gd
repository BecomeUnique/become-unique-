class_name Player
extends CharacterBody3D
## Walks with the keyboard, or along a navigation path to a tapped point.

const SPEED := 4.2
const ACCELERATION := 26.0

var figure: Figure
var active := false
var stick := Vector2.ZERO
var camera_yaw := 0.0
var _path := PackedVector3Array()
var _index := 0
var _goal := Vector3.INF
var _stuck := 0.0


func _init() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.5
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position.y = 0.85
	add_child(node)
	figure = Figure.new(Color(0.025, 0.026, 0.035))
	add_child(figure)


func place(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	stop()
	reset_physics_interpolation()


func stop() -> void:
	_path.clear()
	_goal = Vector3.INF


func walk_to(point: Vector3) -> void:
	_goal = point
	_stuck = 0.0
	repath()


func repath() -> void:
	if _goal == Vector3.INF:
		return
	_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, _goal, true)
	_index = 0


func is_walking() -> bool:
	return _goal != Vector3.INF or stick != Vector2.ZERO


func step(delta: float) -> void:
	var direction := Vector3.ZERO
	if active:
		if stick != Vector2.ZERO:
			stop()
			direction = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, camera_yaw).limit_length()
		else:
			direction = _follow(delta)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * SPEED, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	if direction != Vector3.ZERO:
		figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 12.0))
	figure.speed = Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0


func _follow(delta: float) -> Vector3:
	while _index < _path.size():
		var offset := _path[_index] - global_position
		offset.y = 0.0
		if offset.length() > 0.14:
			# Give up on a spot we are pushing against.
			_stuck = _stuck + delta if Vector2(velocity.x, velocity.z).length() < 0.4 else 0.0
			if _stuck > 0.7:
				stop()
				return Vector3.ZERO
			var last := _index == _path.size() - 1
			return offset.normalized() * (clampf(offset.length() * 2.5, 0.25, 1.0) if last else 1.0)
		_index += 1
	_goal = Vector3.INF
	return Vector3.ZERO
