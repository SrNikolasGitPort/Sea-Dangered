class_name PainelMapa
extends Control
## Carta náutica: mostra a rota Natal -> Lisboa, os pontos de apoio e a posição
## ESTIMADA do barco (sem GPS ela tem erro; com GPS fica exata).

var barco: Barco


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var fechar := Button.new()
	fechar.text = "Fechar"
	fechar.custom_minimum_size = Vector2(150.0, 64.0)
	fechar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fechar.position = Vector2(-170.0, 16.0)
	fechar.pressed.connect(func(): Entradas.acao.emit(&"mapa"))
	add_child(fechar)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var fonte := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.1, 0.96))
	draw_string(fonte, Vector2(24.0, 40.0), "CARTA NÁUTICA  -  " + String(Navegacao.INICIO["nome"]) + " > " + String(Navegacao.DESTINO["nome"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.9, 0.6))

	# Limites do mapa (em coordenadas de mundo).
	var minimo := Vector2(INF, INF)
	var maximo := Vector2(-INF, -INF)
	var pontos: Array[Vector2] = []
	for p in Navegacao.PONTOS:
		var w := Navegacao.posicao_ponto(p)
		pontos.append(w)
		minimo = Vector2(minf(minimo.x, w.x), minf(minimo.y, w.y))
		maximo = Vector2(maxf(maximo.x, w.x), maxf(maximo.y, w.y))
	var largura_mundo := maxf(maximo.x - minimo.x, 1.0) + 8000.0
	var altura_mundo := maxf(maximo.y - minimo.y, 1.0) + 8000.0
	var area := Rect2(Vector2(60.0, 80.0), size - Vector2(120.0, 120.0))
	var escala := minf(area.size.x / largura_mundo, area.size.y / altura_mundo)
	var origem := area.get_center() - Vector2((minimo.x + maximo.x) * 0.5, (minimo.y + maximo.y) * 0.5) * escala

	var para_tela := func(w: Vector2) -> Vector2: return origem + w * escala

	# Rota
	for i in range(pontos.size() - 1):
		draw_dashed_line(para_tela.call(pontos[i]), para_tela.call(pontos[i + 1]), Color(0.4, 0.8, 1.0, 0.6), 2.0, 10.0)

	# Pontos de interesse
	for i in Navegacao.PONTOS.size():
		var p: Dictionary = Navegacao.PONTOS[i]
		var t: Vector2 = para_tela.call(pontos[i])
		var destino := bool(p.get("destino", false))
		draw_circle(t, 9.0 if destino else 6.0, Color(0.3, 1.0, 0.5) if destino else Color(0.9, 0.85, 0.6))
		draw_string(fonte, t + Vector2(14.0, 5.0), p["nome"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))

	# Barco (posição estimada) com a proa
	if barco != null:
		var pos_est := Navegacao.posicao_estimada()
		var t: Vector2 = para_tela.call(pos_est)
		var rumo := deg_to_rad(barco.rumo_graus())
		var proa := Vector2(sin(rumo), -cos(rumo))
		var lado := Vector2(-proa.y, proa.x)
		draw_colored_polygon(PackedVector2Array([t + proa * 14.0, t - proa * 8.0 + lado * 8.0, t - proa * 8.0 - lado * 8.0]), Color(1.0, 0.4, 0.3))
		var precisao := "GPS: posição exata" if Navegacao.tem_instrumento_preciso() else "Estima: erro de ~%d km. Use o sextante." % int(maxf(Navegacao.erro_estima.length() * Mundo.ESCALA_DISTANCIA / 1000.0, 1.0))
		draw_string(fonte, Vector2(24.0, size.y - 20.0), precisao, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.9, 1.0, 0.9))
