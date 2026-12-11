extends Node3D
## Rato 3D que anda em volta da lua. Controle tanque: W/S anda, A/D gira.

signal bit(mouth_dir: Vector3)

const TURN_SPEED := 2.6
const BASE_SPEED := 2.2
const BITE_INTERVAL := 0.17

var moon: Node3D
var up := Vector3.UP # direção do centro da lua até o rato
var fwd := Vector3.FORWARD
var fat := 1.0
var touch_move := Vector2.ZERO
var touch_bite := false
# ratinho idle: anda e morde sozinho
var ai := false
var speed_now := 0.0 # 0..1, pra som de passinho
var fur_color := Color(0.55, 0.53, 0.58)
var _ai_phase := randf() * 100.0
var _bite_cd_init := false

var _h := 6.0
var _squash := 1.0
var _bite_cd := 0.0
var _chew := 0.0
var _lunge := 0.0
var _cheeks := 0.0
var _gulp := 0.0
var _model: Node3D
var _head: Node3D
var _tail: Node3D


func _ready() -> void:
	_build_model()


func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _build_model() -> void:
	var fur := _mat(fur_color)
	var fur2 := _mat(fur_color.lightened(0.12))
	var pink := _mat(Color(0.95, 0.62, 0.68), 0.5)
	var black := _mat(Color(0.02, 0.02, 0.02), 0.2)
	_model = Node3D.new()
	add_child(_model)
	# corpo (frente = -Z)
	_part(_sphere(0.28), fur, Vector3(0, 0.24, 0.05), _model, Vector3.ZERO, Vector3(0.85, 0.8, 1.25))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.3, -0.33)
	_model.add_child(_head)
	_part(_sphere(0.17), fur2, Vector3.ZERO, _head, Vector3.ZERO, Vector3(1, 0.95, 1.2))
	_part(_sphere(0.045), pink, Vector3(0, 0.0, -0.21), _head)
	_part(_sphere(0.03), black, Vector3(0.08, 0.07, -0.13), _head)
	_part(_sphere(0.03), black, Vector3(-0.08, 0.07, -0.13), _head)
	for s in [-1.0, 1.0]:
		_part(_sphere(0.09), fur, Vector3(0.13 * s, 0.16, 0.02), _head, Vector3.ZERO, Vector3(1, 1, 0.35))
		_part(_sphere(0.06), pink, Vector3(0.13 * s, 0.16, -0.01), _head, Vector3.ZERO, Vector3(1, 1, 0.3))
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.15, 0.38)
	_model.add_child(_tail)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.03
	cyl.height = 0.6
	cyl.radial_segments = 8
	_part(cyl, pink, Vector3(0, 0, 0.3), _tail, Vector3(PI / 2.0 - 0.3, 0, 0))


func place(start_up: Vector3, start_fwd: Vector3) -> void:
	up = start_up.normalized()
	fwd = (start_fwd - up * start_fwd.dot(up)).normalized()
	_h = float(moon.surface_r(up))
	_apply_transform()


func _process(delta: float) -> void:
	var turn := 0.0
	var move := 0.0
	var want_bite := false
	if ai:
		if not _bite_cd_init:
			_bite_cd_init = true
			_bite_cd = randf_range(0.3, 1.8)
		var tt := Time.get_ticks_msec() / 1000.0 + _ai_phase
		turn = sin(tt * 0.7) * 0.6 + sin(tt * 1.9) * 0.3
		move = 0.45
		want_bite = true
	else:
		if Input.is_physical_key_pressed(KEY_A): turn += 1.0
		if Input.is_physical_key_pressed(KEY_D): turn -= 1.0
		if Input.is_physical_key_pressed(KEY_W): move += 1.0
		if Input.is_physical_key_pressed(KEY_S): move -= 0.6
		turn = clampf(turn - touch_move.x, -1.0, 1.0)
		move = clampf(move - touch_move.y, -0.6, 1.0)
		want_bite = Input.is_physical_key_pressed(KEY_SPACE) or touch_bite

	var heavy := 1.0 / (1.0 + (fat - 1.0) * 0.45)
	if turn != 0.0:
		fwd = fwd.rotated(up, turn * TURN_SPEED * heavy * delta)
	speed_now = absf(move) * heavy
	if move != 0.0:
		var ang: float = move * BASE_SPEED * heavy * delta / moon.radius
		var axis := up.cross(fwd).normalized()
		up = up.rotated(axis, ang).normalized()
		fwd = fwd.rotated(axis, ang)
	fwd = (fwd - up * fwd.dot(up)).normalized()

	# desce nos buracos que ele mesmo cavou
	_h = lerpf(_h, float(moon.surface_r(up)), 1.0 - exp(-12.0 * delta))

	_bite_cd -= delta
	if want_bite and _bite_cd <= 0.0:
		_bite_cd = randf_range(1.1, 1.8) if ai else BITE_INTERVAL
		_squash = 0.7
		_chew = 1.0
		bit.emit(mouth_dir())

	_squash = lerpf(_squash, 1.0, 1.0 - exp(-14.0 * delta))
	_chew = maxf(0.0, _chew - delta * 5.0)
	_lunge = maxf(0.0, _lunge - delta * 6.0)
	_cheeks = maxf(0.0, _cheeks - delta * 1.2)
	_gulp = maxf(0.0, _gulp - delta * 3.0)
	var t := Time.get_ticks_msec() / 1000.0
	var g := 1.0 + sin(_gulp * PI) * 0.12 # inchada do glup
	_model.scale = Vector3(fat * g * (1.0 + (1.0 - _squash) * 0.3), fat * g * _squash, fat * (2.0 - _squash))
	# estocada: corpo vai pra frente e pra baixo, cara entra no queijo
	var l := sin(_lunge * PI)
	_model.position = Vector3(0, -0.12 * l, -0.22 * l)
	_head.rotation.x = -_chew * 0.5 - l * 0.6
	# bochecha cheia mastigando
	var chew_wobble := 1.0 + _cheeks * (0.18 + 0.06 * sin(t * 28.0))
	_head.scale = Vector3(chew_wobble, 1.0, 1.0)
	_tail.rotation.y = sin(t * 4.0) * 0.4
	_apply_transform()


func _apply_transform() -> void:
	var z := -fwd
	var x := up.cross(z).normalized()
	global_transform = Transform3D(Basis(x, up, z), moon.global_position + up * _h)


func mouth_dir() -> Vector3:
	var p := up * _h + fwd * 0.45 * fat
	return p.normalized()


func lunge() -> void:
	_lunge = 1.0
	_cheeks = minf(1.0, _cheeks + 0.35)


func gulp() -> void:
	_gulp = 1.0
	_cheeks = 0.0


func state() -> Dictionary:
	return {"up": [up.x, up.y, up.z], "fwd": [fwd.x, fwd.y, fwd.z], "fat": fat}


func grow(grams: float) -> void:
	fat = minf(3.0, fat + grams * 0.0002)
