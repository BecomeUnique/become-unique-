class_name Echo
extends Node3D
## Repeats a recorded run. It dissolves if the ground it walked on is gone.

signal dissolved(at: Vector3)

var track: PackedVector3Array
var alive := true
var figure: Figure
var _misses := 0


func _init(recording: PackedVector3Array) -> void:
	track = recording
	figure = Figure.new(Color(0.34, 0.35, 0.4))
	add_child(figure)


func reset() -> void:
	alive = true
	visible = true
	_misses = 0
	position = track[0]
	figure.speed = 0.0
	reset_physics_interpolation()


func step(tick: int, delta: float) -> void:
	if not alive:
		return
	var next := track[mini(tick, track.size() - 1)]
	var shift := Vector2(next.x - position.x, next.z - position.z)
	# Horizontal movement comes from the recording, height from the block underfoot.
	var space := get_world_3d().direct_space_state
	var from := Vector3(next.x, position.y + 0.8, next.z)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.8, 1))
	var ground := position.y
	if hit.is_empty():
		_misses += 1
	else:
		_misses = 0
		ground = hit.position.y
	# A few empty ticks are only the joint between two blocks.
	if _misses > 8:
		alive = false
		visible = false
		dissolved.emit(position)
		return
	position = Vector3(next.x, ground, next.z)
	figure.speed = shift.length() / delta
	if shift.length() > 0.004:
		figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-shift.x, -shift.y), minf(1.0, delta * 12.0))
