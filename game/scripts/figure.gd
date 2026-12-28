class_name Figure
extends Node3D
## A small person made of simple shapes, with a procedural walk.

var speed := 0.0
var _phase := 0.0
var _limbs: Array[Node3D] = []
var _body: Node3D


func _init(color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	_body = Node3D.new()
	add_child(_body)
	_part(_body, _capsule(0.21, 0.72), Vector3(0, 1.17, 0), mat, Vector3(1.15, 1, 0.8))
	_part(_body, _capsule(0.17, 0.42), Vector3(0, 0.9, 0), mat, Vector3(1.05, 1, 0.85))
	var head := SphereMesh.new()
	head.radius = 0.135
	head.height = 0.31
	_part(_body, head, Vector3(0, 1.68, -0.01), mat)
	for x: float in [-0.11, 0.11]:
		_limb(Vector3(x, 0.88, 0), 0.085, 0.88, mat, true)
	for x: float in [-0.29, 0.29]:
		_limb(Vector3(x, 1.42, 0), 0.06, 0.66, mat, false)


func _process(delta: float) -> void:
	_phase += delta * (3.0 + speed * 1.7)
	var amount := clampf(speed / 4.0, 0.0, 1.0)
	var swing := sin(_phase) * 0.62 * amount
	for i: int in 4:
		var side := 1.0 if i % 2 == 0 else -1.0
		var target := swing * side * (1.0 if i < 2 else -0.8)
		_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, target, minf(1.0, delta * 16.0))
	_body.position.y = absf(cos(_phase)) * 0.045 * amount + sin(_phase * 0.4) * 0.008
	_body.rotation.x = -0.09 * amount


func _limb(at: Vector3, radius: float, length: float, mat: Material, foot: bool) -> void:
	var pivot := Node3D.new()
	pivot.position = at
	_body.add_child(pivot)
	_part(pivot, _capsule(radius, length), Vector3(0, -length * 0.5, 0), mat)
	if foot:
		var shoe := BoxMesh.new()
		shoe.size = Vector3(0.12, 0.08, 0.27)
		_part(pivot, shoe, Vector3(0, -length + 0.04, -0.05), mat)
	_limbs.append(pivot)


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	return mesh


func _part(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, stretch := Vector3.ONE) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale = stretch
	node.material_override = mat
	parent.add_child(node)
