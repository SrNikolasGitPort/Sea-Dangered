class_name Hud
extends Control
## HUD: barras de necessidades, bússola, posição, instrumentos do barco, sonar,
## mensagens e tela de fim de jogo. É tudo desenhado num único `_draw`.

var barco: Barco
var armas: Armas
var ilhas: IlhasMundo
var controles: ControlesToque
var painel_mapa: PainelMapa
var painel_oficina: PainelOficina

var _mensagens: Array = []   # sem tipo: `filter` devolve Array comum
var _dano_flash: float = 0.0
var _vinheta: ColorRect
var _mat_vinheta: ShaderMaterial
var _tempo: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_mat_vinheta = ShaderMaterial.new()
	_mat_vinheta.shader = load("res://shaders/vinheta.gdshader")
	_vinheta = ColorRect.new()
	_vinheta.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vinheta.material = _mat_vinheta
	add_child(_vinheta)

	EventBus.mensagem.connect(_on_mensagem)
	EventBus.dano_casco.connect(func(q: float, _c: String): _dano_flash = minf(_dano_flash + q / 20.0, 1.0))
	Entradas.acao.connect(_on_acao)


func _process(delta: float) -> void:
	_tempo = fposmod(_tempo + delta, 1000.0)
	_dano_flash = maxf(_dano_flash - delta * 1.6, 0.0)
	for m in _mensagens:
		m["restante"] -= delta
	_mensagens = _mensagens.filter(func(m): return m["restante"] > 0.0)

	_mat_vinheta.set_shader_parameter("medo", Sobrevivencia.medo)
	_mat_vinheta.set_shader_parameter("dano", _dano_flash)
	_mat_vinheta.set_shader_parameter("tempo", _tempo)
	queue_redraw()


func _on_mensagem(texto: String, duracao: float) -> void:
	_mensagens.append({"texto": texto, "restante": duracao})
	if _mensagens.size() > 5:
		_mensagens.pop_front()


func _on_acao(nome: StringName) -> void:
	match nome:
		&"mapa":
			_alternar_painel(painel_mapa)
		&"oficina":
			_alternar_painel(painel_oficina)


func _alternar_painel(painel: Control) -> void:
	if painel == null:
		return
	var abrir := not painel.visible
	painel_mapa.visible = false
	painel_oficina.visible = false
	painel.visible = abrir
	if controles != null:
		controles.bloqueado = abrir


func _input(evento: InputEvent) -> void:
	if Jogo.estado != Jogo.Estado.FIM:
		return
	var toque := evento as InputEventScreenTouch
	var clique := evento as InputEventMouseButton
	if (toque != null and toque.pressed) or (clique != null and clique.pressed):
		Mundo.reiniciar()
		Jogo.reiniciar()
		Inventario.reiniciar()
		Sobrevivencia.reiniciar()
		Clima.reiniciar()
		Navegacao.erro_estima = Vector2.ZERO
		Entradas.acelerador_toque = 0.0
		get_tree().reload_current_scene()


# --- Desenho ---------------------------------------------------------------

func _draw() -> void:
	if barco == null:
		return
	var fonte := ThemeDB.fallback_font
	_desenhar_barras(fonte)
	_desenhar_bussola(fonte)
	_desenhar_info(fonte)
	_desenhar_sonar(fonte)
	_desenhar_arma(fonte)
	_desenhar_mensagens(fonte)
	if Jogo.estado == Jogo.Estado.FIM:
		_desenhar_fim(fonte)


func _barra(fonte: Font, pos: Vector2, largura: float, rotulo: String, valor: float, cor: Color) -> void:
	draw_rect(Rect2(pos, Vector2(largura, 13.0)), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(pos, Vector2(largura * clampf(valor, 0.0, 1.0), 13.0)), cor)
	draw_string(fonte, pos + Vector2(largura + 8.0, 12.0), rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))


func _desenhar_barras(fonte: Font) -> void:
	var x := 20.0
	var y := 20.0
	var passo := 21.0
	var l := 150.0
	_barra(fonte, Vector2(x, y), l, "Saúde", Sobrevivencia.saude / 100.0, Color(0.85, 0.2, 0.2))
	_barra(fonte, Vector2(x, y + passo), l, "Fome", Sobrevivencia.fome / 100.0, Color(0.9, 0.6, 0.2))
	_barra(fonte, Vector2(x, y + passo * 2.0), l, "Sede", Sobrevivencia.sede / 100.0, Color(0.25, 0.6, 0.95))
	_barra(fonte, Vector2(x, y + passo * 3.0), l, "Energia", Sobrevivencia.energia / 100.0, Color(0.85, 0.85, 0.3))
	_barra(fonte, Vector2(x, y + passo * 4.0), l, "Sanidade", Sobrevivencia.sanidade / 100.0, Color(0.7, 0.45, 0.95))

	var yb := y + passo * 5.0 + 10.0
	var capacidade := 120.0 + Jogo.bonus(&"tanque")
	_barra(fonte, Vector2(x, yb), l, "Casco", barco.integridade / 100.0, Color(0.7, 0.75, 0.8))
	_barra(fonte, Vector2(x, yb + passo), l, "Combustível", barco.combustivel / capacidade, Color(0.95, 0.5, 0.15))
	var cor_porao := Color(0.2, 0.7, 0.9) if barco.agua_porao < 600.0 else Color(1.0, 0.25, 0.2)
	_barra(fonte, Vector2(x, yb + passo * 2.0), l, "Porão" + (" (bombeando)" if barco.bombeando else ""), barco.agua_porao / Barco.LIMITE_AFUNDAR, cor_porao)


func _desenhar_bussola(fonte: Font) -> void:
	var largura := 520.0
	var x0 := size.x * 0.5 - largura * 0.5
	var y0 := 18.0
	var alcance := 60.0  # graus visíveis para cada lado
	draw_rect(Rect2(x0, y0, largura, 30.0), Color(0, 0, 0, 0.4))

	var rumo := barco.rumo_graus()
	var nomes := {0: "N", 45: "NE", 90: "L", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
	# Marcas de 5 em 5 graus; k pode ficar negativo ou passar de 72, por isso o fposmod.
	var k_ini := int(floor((rumo - alcance) / 5.0))
	var k_fim := int(ceil((rumo + alcance) / 5.0))
	for k in range(k_ini, k_fim + 1):
		var angulo := float(k) * 5.0
		var px := x0 + largura * 0.5 + (angulo - rumo) / alcance * (largura * 0.5)
		if px < x0 or px > x0 + largura:
			continue
		var gi := int(fposmod(angulo, 360.0))
		var alto := 10.0 if gi % 15 == 0 else 5.0
		draw_line(Vector2(px, y0 + 30.0), Vector2(px, y0 + 30.0 - alto), Color(1, 1, 1, 0.7), 1.5)
		if nomes.has(gi):
			draw_string(fonte, Vector2(px - 15.0, y0 + 17.0), nomes[gi], HORIZONTAL_ALIGNMENT_CENTER, 30.0, 15, Color(1, 0.9, 0.6))

	# Marca do destino
	var rd := Navegacao.rumo_e_distancia(Navegacao.posicao_estimada(), Navegacao.destino_mundo())
	var dif := angle_difference(deg_to_rad(rumo), deg_to_rad(rd["rumo"]))
	var dpx := x0 + largura * 0.5 + rad_to_deg(dif) / alcance * (largura * 0.5)
	dpx = clampf(dpx, x0 + 6.0, x0 + largura - 6.0)
	draw_colored_polygon(PackedVector2Array([Vector2(dpx, y0 + 33.0), Vector2(dpx - 7.0, y0 + 46.0), Vector2(dpx + 7.0, y0 + 46.0)]), Color(0.3, 0.9, 0.5))
	# Agulha central
	draw_line(Vector2(x0 + largura * 0.5, y0), Vector2(x0 + largura * 0.5, y0 + 30.0), Color(1, 0.3, 0.3), 2.0)
	draw_string(fonte, Vector2(x0 + largura * 0.5 - 30.0, y0 + 60.0), "%03d°" % int(rumo), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 15, Color(1, 1, 1, 0.9))


func _formatar_coord(valor: float, pos: String, neg: String) -> String:
	var hemisferio := pos if valor >= 0.0 else neg
	var v := absf(valor)
	var graus := int(v)
	var minutos := int((v - graus) * 60.0)
	return "%d°%02d'%s" % [graus, minutos, hemisferio]


func _desenhar_info(fonte: Font) -> void:
	var ll := Navegacao.latlon_estimada()
	var origem := "GPS" if Navegacao.tem_instrumento_preciso() else "estima"
	var linha1 := "%s   %.1f nós   %s %s (%s)" % [Clima.hora_formatada(), barco.velocidade_nos(), _formatar_coord(ll.x, "N", "S"), _formatar_coord(ll.y, "L", "O"), origem]
	var rd := Navegacao.rumo_e_distancia(Navegacao.posicao_estimada(), Navegacao.destino_mundo())
	var linha2 := "%s: %d km  ·  rumo %03d°" % [Navegacao.DESTINO["nome"], int(rd["km"]), int(rd["rumo"])]
	var cx := size.x * 0.5
	draw_string(fonte, Vector2(cx - 300.0, 92.0), linha1, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 15, Color(1, 1, 1, 0.9))
	draw_string(fonte, Vector2(cx - 300.0, 112.0), linha2, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 14, Color(0.6, 1.0, 0.75, 0.9))
	var vento := "Vento %.0f m/s · Mar %d%%" % [Clima.vento_vel, int(Mar.estado_mar * 100.0)]
	draw_string(fonte, Vector2(cx - 300.0, 130.0), vento, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 13, Color(0.8, 0.9, 1.0, 0.7))


func _desenhar_sonar(fonte: Font) -> void:
	if not Jogo.tem_melhoria(&"sonar"):
		return
	var c := Vector2(size.x - 110.0, 205.0)
	var r := 78.0
	var alcance := 140.0
	draw_circle(c, r, Color(0.0, 0.12, 0.08, 0.55))
	draw_arc(c, r, 0.0, TAU, 40, Color(0.3, 1.0, 0.6, 0.6), 2.0)
	draw_arc(c, r * 0.5, 0.0, TAU, 28, Color(0.3, 1.0, 0.6, 0.25), 1.0)
	var rumo_rad := deg_to_rad(barco.rumo_graus())
	for no in get_tree().get_nodes_in_group("monstros"):
		var m := no as Monstro
		if m == null:
			continue
		var rel := m.global_position - barco.global_position
		var ang := atan2(rel.x, -rel.z) - rumo_rad   # 0 = para a frente do barco
		var dist := minf(Vector2(rel.x, rel.z).length() / alcance, 1.0) * r
		var p := c + Vector2(sin(ang), -cos(ang)) * dist
		draw_circle(p, 5.0 if m.esta_exposto() else 7.0, Color(1.0, 0.3, 0.2, 0.9))
	draw_circle(c, 4.0, Color(1, 1, 1))
	draw_string(fonte, c + Vector2(-30.0, r + 16.0), "SONAR", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 12, Color(0.3, 1.0, 0.6, 0.8))


func _desenhar_arma(fonte: Font) -> void:
	if armas == null:
		return
	var def: Dictionary = Armas.ARMAS.get(armas.atual, {})
	if def.is_empty():
		return
	var texto := "%s  ×%d" % [def["nome"], armas.municao_atual()]
	draw_string(fonte, Vector2(size.x - 330.0, 118.0), texto, HORIZONTAL_ALIGNMENT_RIGHT, 220.0, 15, Color(1.0, 0.85, 0.6))


func _desenhar_mensagens(fonte: Font) -> void:
	var y := size.y - 215.0
	for i in range(_mensagens.size() - 1, -1, -1):
		var m: Dictionary = _mensagens[i]
		var alfa := clampf(m["restante"], 0.0, 1.0)
		var texto: String = m["texto"]
		draw_string(fonte, Vector2(size.x * 0.5 - 380.0 + 1.0, y + 1.0), texto, HORIZONTAL_ALIGNMENT_CENTER, 760.0, 17, Color(0, 0, 0, alfa * 0.8))
		draw_string(fonte, Vector2(size.x * 0.5 - 380.0, y), texto, HORIZONTAL_ALIGNMENT_CENTER, 760.0, 17, Color(1, 1, 1, alfa))
		y -= 26.0


func _desenhar_fim(fonte: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.72))
	var venceu := Jogo.motivo_fim.begins_with("Você chegou")
	var titulo := "VOCÊ CHEGOU" if venceu else "FIM DA VIAGEM"
	var cor := Color(0.4, 1.0, 0.6) if venceu else Color(0.9, 0.2, 0.2)
	draw_string(fonte, Vector2(0.0, size.y * 0.4), titulo, HORIZONTAL_ALIGNMENT_CENTER, size.x, 54, cor)
	draw_string(fonte, Vector2(0.0, size.y * 0.4 + 50.0), Jogo.motivo_fim, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(1, 1, 1, 0.9))
	var minutos := int(Jogo.tempo_de_jogo / 60.0)
	draw_string(fonte, Vector2(0.0, size.y * 0.4 + 86.0), "Tempo de viagem: %d min" % minutos, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(1, 1, 1, 0.7))
	draw_string(fonte, Vector2(0.0, size.y * 0.4 + 140.0), "Toque para tentar de novo", HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(1, 1, 1, 0.55 + 0.4 * sin(_tempo * 3.0)))
