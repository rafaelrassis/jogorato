extends Control
## Manchetes da Terra: faixa de jornal que desce do topo reagindo ao que o rato faz.

signal shown(id: String)

# Volume total da lua em "gramas" (todas as camadas comidas). Ver moon3d.bite().
const MOON_TOTAL_G := 106800.0

const PCT := [
	[0.05, "pct_005", "Astrônomos notam 'mordidinha' na Lua. 'Deve ser nada', diz agência espacial"],
	[0.5, "pct_05", "Lua minguante fora de época intriga cientistas"],
	[1.0, "pct_1", "Lua perde 1% do brilho; cientistas culpam roedor"],
	[2.0, "pct_2", "Preço do requeijão dispara após rumores lunares"],
	[5.0, "pct_5", "Marés ficam preguiçosas; surfistas protestam na praia"],
	[10.0, "pct_10", "ONU convoca reunião de emergência sobre 'o rato'"],
	[25.0, "pct_25", "Poetas não sabem mais o que rimar com 'luar'"],
	[50.0, "pct_50", "Meia-lua agora é permanente, confirma o IBGE"],
	[75.0, "pct_75", "Lobisomens pedem auxílio-desemprego"],
	[90.0, "pct_90", "Sobrou só o miolo. 'E parece delicioso', admite cientista"],
]
const TOOTH_NEWS := [
	"",
	"Dentista lunar relata caso inédito: roedor trocou dente de leite",
	"Telescópio flagra brilho afiado na boca do roedor lunar",
	"Siderúrgica denuncia sumiço de aço; suspeito tem bigodes",
	"Joalheria de luxo confirma: 'o diamante era pra ele'",
]
const MICE_NEWS := {
	1: "Rato lunar agora tem ajudante, alerta Interpol",
	4: "Fundado o Sindicato dos Ratinhos Lunares",
	8: "Ratinhos lunares já são mais numerosos que astronautas",
}
const LAYER_NEWS := [
	"",
	"Sonda confirma: por baixo da casca, a Lua é cremosa",
	"Cientistas detectam camada dourada na Lua. Cheiro: manteiga",
	"Lua tem recheio, confirma agência: 'é caramelo'",
]
const FILLER := [
	"Padaria lança pão de queijo 'sabor lua'; fila dobra o quarteirão",
	"Horóscopo de hoje: Lua em queijo, evite decisões cremosas",
	"Gatos do mundo inteiro olham pro céu ao mesmo tempo",
	"Venda de telescópios cresce 400% nesta semana",
	"Novela das nove ganha núcleo lunar às pressas",
]

var seen := {}
var _queue: Array[String] = []
var _panel: PanelContainer
var _label: Label
var _t := 0.0 # tempo da manchete atual
var _filler_t := 0.0
var _jingle: AudioStreamPlayer
const HOLD := 6.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.62, 0.08, 0.1, 0.92)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	var tag := Label.new()
	tag.text = "TERRA AGORA"
	tag.add_theme_font_size_override("font_size", 15)
	tag.modulate = Color(1, 0.85, 0.5)
	box.add_child(tag)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 24)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(540, 0)
	box.add_child(_label)
	_panel.visible = false
	_jingle = AudioStreamPlayer.new()
	_jingle.stream = preload("res://audio/news.wav")
	_jingle.volume_db = -6.0
	add_child(_jingle)


## Chamado pelo main a cada frame com o estado atual.
func check(eaten_g: float, tooth: int, mice: int, deepest_layer: int) -> void:
	var pct := eaten_g / MOON_TOTAL_G * 100.0
	for row in PCT:
		if pct >= row[0]:
			_push(row[1], row[2])
	for i in range(1, tooth + 1):
		_push("tooth_%d" % i, TOOTH_NEWS[i])
	for n in MICE_NEWS:
		if mice >= n:
			_push("mice_%d" % n, MICE_NEWS[n])
	for i in range(1, deepest_layer + 1):
		_push("layer_%d" % i, LAYER_NEWS[i])


func _push(id: String, text: String) -> void:
	if seen.has(id):
		return
	seen[id] = true
	_queue.append(text)


func _process(delta: float) -> void:
	var vw := get_viewport_rect().size.x
	# cabe entre o HUD da esquerda e os botões da direita; se a tela for estreita, desce
	var room := vw - 720.0
	var w := clampf(room, 380.0, 620.0)
	_panel.size = Vector2(w, 0)
	_label.custom_minimum_size.x = w - 36.0
	_panel.position.x = (vw - w) * 0.5
	var y_rest := 60.0 if room >= 380.0 else 165.0
	var hold := HOLD if _queue.is_empty() else 4.0
	if _panel.visible:
		_t += delta
		# desce, segura, sobe
		var y_in := minf(_t / 0.35, 1.0)
		var y_out := clampf((_t - hold) / 0.35, 0.0, 1.0)
		_panel.position.y = lerpf(-140.0, y_rest, ease(y_in, 0.4)) + lerpf(0.0, -330.0, ease(y_out, 2.0))
		if _t > hold + 0.4:
			_panel.visible = false
	elif not _queue.is_empty():
		_label.text = _queue.pop_front()
		_t = 0.0
		_panel.visible = true
		_jingle.play()
		_filler_t = 0.0
	else:
		_filler_t += delta
		if _filler_t > 75.0 and seen.size() > 1:
			_filler_t = 0.0
			_queue.append(FILLER.pick_random())
