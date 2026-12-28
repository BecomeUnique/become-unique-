class_name Mover
extends AnimatableBody3D
## A block that slides to `target` while all its plates are held.

signal settled
signal started

var home: Vector3
var target: Vector3
var plates: Array = []
var open := false
var speed := 5.0
var moving := false


func reset() -> void:
	open = false
	moving = false
	position = home
	reset_physics_interpolation()


func step(delta: float) -> void:
	var goal := target if open else home
	if position.is_equal_approx(goal):
		if moving:
			moving = false
			settled.emit()
		return
	if not moving:
		moving = true
		started.emit()
	# Ease out near the end, so heavy blocks do not stop dead.
	var pace := clampf(position.distance_to(goal) * 2.5, 0.6, speed)
	position = position.move_toward(goal, pace * delta)
