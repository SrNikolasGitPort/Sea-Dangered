class_name ControlesToque
extends Control
## Controles de toque do jogo, desenhados e tratados por um único nó.
##
## Por que não usar Button/TouchScreenButton: cada dedo precisa ser rastreado
## pelo seu `index`, para o jogador poder girar o leme com o polegar esquerdo,
## segurar o acelerador e apertar "atirar" ao mesmo tempo. Aqui cada toque é
## amarrado ao controle em que começou até o dedo levantar.
##
## Layout (paisagem):
##   esquerda  - roda do leme (arrastar na horizontal; volta ao centro)
##   direita   - alavanca do acelerador (fica onde você deixar) + botões de ação
##   resto     - arrastar gira a câmera

var bloqueado: bool = false   # true enquanto um painel (mapa/oficina) está aberto

var _centro_leme: Vector2
var _raio_leme: float = 120.0
var _alavanca_x: float
var _alavanca_topo: float
var _alavanca_fundo: float
var _botoes: Array[Dictionary] = []

var _dedos: Dictionary = {}          # index do dedo -> "leme" | "acel" | "olhar" | "btn:<id>"
var _pressionados: Dictionary = {}   # id do botão -> true
var _leme_visual: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_calcular_layout)
	_calcular_layout()


func _calcular_layout() -> void:
	var s := size
	_centro_leme = Vector2(190.0, s.y - 170.0)
	_alavanca_x = s.x - 62.0
	_alavanca_topo = s.y - 400.0
	_alavanca_fundo = s.y - 70.0

	var base := Vector2(s.x - 235.0, s.y - 150.0)
	_botoes = [
		{"id": &"atirar", "texto": "ATIRAR", "pos": base, "raio": 74.0},
		{"id": &"trocar_arma", "texto": "ARMA", "pos": base + Vector2(-112.0, 22.0), "raio": 44.0},
		{"id": &"interagir", "texto": "EXPLORAR", "pos": base + Vector2(-70.0, -112.0), "raio": 46.0},
		{"id": &"usar", "texto": "COMER", "pos": base + Vector2(42.0, -128.0), "raio": 42.0},
		{"id": &"bombear", "texto": "BOMBA", "pos": Vector2(70.0, s.y - 360.0), "raio": 40.0},
		{"id": &"vela", "texto": "VELA", "pos": Vector2(160.0, s.y - 372.0), "raio": 40.0},
		{"id": &"reparar", "texto": "REPARAR", "pos": Vector2(250.0, s.y - 372.0), "raio": 40.0},
		{"id": &"pescar", "texto": "PESCAR", "pos": Vector2(s.x * 0.5 - 100.0, s.y - 56.0), "raio": 38.0},
		{"id": &"astro", "texto": "SEXTANTE", "pos": Vector2(s.x * 0.5, s.y - 56.0), "raio": 38.0},
		{"id": &"mapa", "texto": "MAPA", "pos": Vector2(s.x - 70.0, 60.0), "raio": 36.0},
		{"id": &"oficina", "texto": "OFICINA", "pos": Vector2(s.x - 156.0, 60.0), "raio": 36.0},
	]


func _process(delta: float) -> void:
	_leme_visual = lerpf(_leme_visual, Entradas.leme(), 1.0 - exp(-delta * 14.0))
	queue_redraw()


# --- Entrada ---------------------------------------------------------------

func _input(evento: InputEvent) -> void:
	if bloqueado:
		return
	if evento is InputEventScreenTouch:
		var t := evento as InputEventScreenTouch
		if t.pressed:
			_toque_inicio(t.index, t.position)
		else:
			_toque_fim(t.index)
	elif evento is InputEventScreenDrag:
		var d := evento as InputEventScreenDrag
		_toque_move(d.index, d.position, d.relative)


func _toque_inicio(dedo: int, pos: Vector2) -> void:
	# Alavanca do acelerador
	if Rect2(_alavanca_x - 55.0, _alavanca_topo - 30.0, 110.0, _alavanca_fundo - _alavanca_topo + 60.0).has_point(pos):
		_dedos[dedo] = "acel"
		_atualizar_alavanca(pos)
		get_viewport().set_input_as_handled()
		return
	# Roda do leme
	if pos.distance_to(_centro_leme) < _raio_leme * 1.3:
		_dedos[dedo] = "leme"
		_atualizar_leme(pos)
		get_viewport().set_input_as_handled()
		return
	# Botões
	for b in _botoes:
		if pos.distance_to(b["pos"]) < float(b["raio"]) * 1.15:
			_dedos[dedo] = "btn:" + String(b["id"])
			_pressionados[b["id"]] = true
			Entradas.acao.emit(b["id"])
			get_viewport().set_input_as_handled()
			return
	# Qualquer outro lugar gira a câmera.
	_dedos[dedo] = "olhar"


func _toque_move(dedo: int, pos: Vector2, relativo: Vector2) -> void:
	match _dedos.get(dedo, ""):
		"acel":
			_atualizar_alavanca(pos)
		"leme":
			_atualizar_leme(pos)
		"olhar":
			Entradas.olhar_delta += relativo


func _toque_fim(dedo: int) -> void:
	var alvo: String = _dedos.get(dedo, "")
	_dedos.erase(dedo)
	if alvo == "leme":
		Entradas.leme_toque = 0.0   # a roda volta ao centro; o acelerador NÃO
	elif alvo.begins_with("btn:"):
		_pressionados.erase(StringName(alvo.substr(4)))


func _atualizar_leme(pos: Vector2) -> void:
	Entradas.leme_toque = clampf((pos.x - _centro_leme.x) / (_raio_leme * 0.85), -1.0, 1.0)


func _atualizar_alavanca(pos: Vector2) -> void:
	# Topo = toda força (1.0), base = ré (-0.4). Há um "ponto morto" no meio.
	var t := clampf((pos.y - _alavanca_topo) / (_alavanca_fundo - _alavanca_topo), 0.0, 1.0)
	var valor := lerpf(1.0, -0.4, t)
	if absf(valor) < 0.07:
		valor = 0.0
	Entradas.acelerador_toque = valor


# --- Desenho ---------------------------------------------------------------

func _draw() -> void:
	if bloqueado:
		return
	var fonte := ThemeDB.fallback_font

	# Roda do leme
	draw_circle(_centro_leme, _raio_leme, Color(1, 1, 1, 0.07))
	draw_arc(_centro_leme, _raio_leme, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
	var ang := -PI * 0.5 + _leme_visual * deg_to_rad(110.0)
	var ponta := _centro_leme + Vector2.from_angle(ang) * (_raio_leme - 22.0)
	draw_line(_centro_leme, ponta, Color(1, 1, 1, 0.55), 5.0, true)
	draw_circle(ponta, 18.0, Color(0.9, 0.95, 1.0, 0.75))
	draw_string(fonte, _centro_leme + Vector2(-40.0, 8.0), "LEME", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 18, Color(1, 1, 1, 0.5))

	# Alavanca do acelerador
	var trilho_a := Vector2(_alavanca_x, _alavanca_topo)
	var trilho_b := Vector2(_alavanca_x, _alavanca_fundo)
	draw_line(trilho_a, trilho_b, Color(1, 1, 1, 0.25), 18.0, true)
	var zero_y := lerpf(_alavanca_topo, _alavanca_fundo, 1.0 / 1.4)
	draw_line(Vector2(_alavanca_x - 22.0, zero_y), Vector2(_alavanca_x + 22.0, zero_y), Color(1, 1, 1, 0.5), 3.0)
	var ac := Entradas.acelerador()
	var y := lerpf(_alavanca_topo, _alavanca_fundo, (1.0 - ac) / 1.4)
	var cor_pomo := Color(1.0, 0.55, 0.25, 0.9) if ac > 0.01 else (Color(0.5, 0.7, 1.0, 0.9) if ac < -0.01 else Color(0.85, 0.85, 0.85, 0.8))
	draw_circle(Vector2(_alavanca_x, y), 30.0, cor_pomo)
	draw_string(fonte, Vector2(_alavanca_x - 40.0, _alavanca_topo - 40.0), "MOTOR", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 16, Color(1, 1, 1, 0.55))

	# Botões
	for b in _botoes:
		var pressionado: bool = _pressionados.has(b["id"])
		var raio: float = b["raio"]
		var fundo := Color(1, 1, 1, 0.34) if pressionado else Color(1, 1, 1, 0.14)
		if b["id"] == &"atirar":
			fundo = Color(1.0, 0.25, 0.2, 0.55 if pressionado else 0.32)
		draw_circle(b["pos"], raio, fundo)
		draw_arc(b["pos"], raio, 0.0, TAU, 32, Color(1, 1, 1, 0.45), 2.0, true)
		var tamanho := 20 if raio > 60.0 else 13
		draw_string(fonte, b["pos"] + Vector2(-raio, tamanho * 0.35), b["texto"], HORIZONTAL_ALIGNMENT_CENTER, raio * 2.0, tamanho, Color(1, 1, 1, 0.9))
