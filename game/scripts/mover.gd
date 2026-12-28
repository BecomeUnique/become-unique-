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
## Where the block is. With sync_to_physics, reading `position` back lags behind a write.
var at: Vector3


func reset() -> void:
	open = false
	moving = false
	at = home
	position = at
	reset_physics_interpolation()


func step(delta: float) -> void:
	var goal := target if open else home
	if at.is_equal_approx(goal):
		if moving:
			moving = false
			settled.emit()
		return
	if not moving:
		moving = true
		started.emit()
	# Ease out near the end, so heavy blocks do not stop dead.
	var pace := clampf(at.distance_to(goal) * 3.5, 1.0, speed)
	at = at.move_toward(goal, pace * delta)
	position = at
