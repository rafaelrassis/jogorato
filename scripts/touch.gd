extends Control
## Controle touch: metade esquerda = joystick (cima anda, lados giram), metade direita = MORDER.

const STICK_R := 90.0

var rat: Node
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _bite_ids := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		visible = true
		var left: bool = event.position.x < get_viewport_rect().size.x * 0.5
		if event.pressed:
			if left and _stick_id == -1:
				_stick_id = event.index
				_stick_origin = event.position
				_stick_pos = event.position
			elif not left and event.position.y > 160.0: # topo direito = botões de dente e ratinho
				_bite_ids[event.index] = true
		else:
			if event.index == _stick_id:
				_stick_id = -1
			_bite_ids.erase(event.index)
		_sync()
	elif event is InputEventScreenDrag and event.index == _stick_id:
		_stick_pos = _stick_origin + (event.position - _stick_origin).limit_length(STICK_R)
		_sync()


func _sync() -> void:
	if rat:
		rat.touch_move = (_stick_pos - _stick_origin) / STICK_R if _stick_id != -1 else Vector2.ZERO
		rat.touch_bite = not _bite_ids.is_empty()
	queue_redraw()


func _draw() -> void:
	var sz := get_viewport_rect().size
	var o := _stick_origin if _stick_id != -1 else Vector2(170, sz.y - 170)
	var p := _stick_pos if _stick_id != -1 else o
	draw_circle(o, STICK_R, Color(1, 1, 1, 0.12))
	draw_circle(p, 38.0, Color(1, 1, 1, 0.35))
	var b := Vector2(sz.x - 170, sz.y - 170)
	var pressed := not _bite_ids.is_empty()
	draw_circle(b, 80.0 if not pressed else 72.0, Color(1, 0.85, 0.4, 0.55 if pressed else 0.3))
	draw_string(ThemeDB.fallback_font, b + Vector2(-46, 10), "NHAC", HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
