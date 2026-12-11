extends Node2D
## Rato com controle tanque: W/S anda, A/D gira. Engorda conforme come.

signal bit(mouth_pos: Vector2)

const TURN_SPEED := 3.2
const BASE_SPEED := 260.0
const BITE_INTERVAL := 0.17

var fat := 1.0 # escala atual (1 = magrinho)
var _squash := 1.0
var _bite_cd := 0.0
var _chew := 0.0
var moon: Node2D
# entrada touch (preenchida pelo joystick virtual): x = giro, y = frente(-)/trás(+)
var touch_move := Vector2.ZERO
var touch_bite := false


func _process(delta: float) -> void:
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_A): turn -= 1.0
	if Input.is_physical_key_pressed(KEY_D): turn += 1.0
	var move := 0.0
	if Input.is_physical_key_pressed(KEY_W): move += 1.0
	if Input.is_physical_key_pressed(KEY_S): move -= 0.6
	turn = clampf(turn + touch_move.x, -1.0, 1.0)
	move = clampf(move - touch_move.y, -0.6, 1.0)
	# gordo gira e anda mais devagar (graça + peso)
	var heavy := 1.0 / (1.0 + (fat - 1.0) * 0.45)
	rotation += turn * TURN_SPEED * heavy * delta
	position += Vector2.RIGHT.rotated(rotation) * move * BASE_SPEED * heavy * delta
	if moon:
		var to_c: Vector2 = position - moon.position
		var max_r: float = moon.radius - 20.0
		if to_c.length() > max_r:
			position = moon.position + to_c.normalized() * max_r

	_bite_cd -= delta
	if (Input.is_physical_key_pressed(KEY_SPACE) or touch_bite) and _bite_cd <= 0.0:
		_bite_cd = BITE_INTERVAL
		_squash = 0.7
		_chew = 1.0
		bit.emit(mouth_pos())

	_squash = lerpf(_squash, 1.0, 1.0 - exp(-14.0 * delta))
	_chew = maxf(0.0, _chew - delta * 5.0)
	scale = Vector2(fat * (2.0 - _squash), fat * _squash) # estica pra frente na mordida
	queue_redraw()


func mouth_pos() -> Vector2:
	return position + Vector2.RIGHT.rotated(rotation) * 34.0 * fat


func grow(grams: float) -> void:
	fat = minf(3.0, fat + grams * 0.0002)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var fur := Color(0.55, 0.53, 0.58)
	var pink := Color(0.95, 0.62, 0.68)
	# rabo
	var t := Time.get_ticks_msec() / 1000.0
	var tail := PackedVector2Array()
	for i in 8:
		var f := i / 7.0
		tail.append(Vector2(-22 - f * 34, sin(t * 4.0 + f * 3.0) * 6.0 * f))
	draw_polyline(tail, pink, 3.0, true)
	# corpo fica mais redondo: a escala global já engorda
	_ellipse(Vector2(-4, 0), Vector2(26, 18), fur)
	# orelhas
	_ellipse(Vector2(12, -14), Vector2(8, 8), fur.darkened(0.1))
	_ellipse(Vector2(12, 14), Vector2(8, 8), fur.darkened(0.1))
	_ellipse(Vector2(12, -14), Vector2(5, 5), pink)
	_ellipse(Vector2(12, 14), Vector2(5, 5), pink)
	# cabeça + boca abrindo/fechando
	var jaw := _chew * 4.0
	_ellipse(Vector2(20, 0), Vector2(14 + jaw, 11), fur.lightened(0.08))
	_ellipse(Vector2(33 + jaw, 0), Vector2(4, 4), pink) # nariz
	draw_circle(Vector2(24, -5), 2.2, Color.BLACK)
	draw_circle(Vector2(24, 5), 2.2, Color.BLACK)
	# bigodes
	for s in [-1.0, 1.0]:
		draw_line(Vector2(30, 2 * s), Vector2(42, 9 * s), Color(1, 1, 1, 0.6), 1.0)
		draw_line(Vector2(30, 2 * s), Vector2(43, 3 * s), Color(1, 1, 1, 0.6), 1.0)
