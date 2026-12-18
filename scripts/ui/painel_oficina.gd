class_name PainelOficina
extends Control
## Oficina do barco: inventário, crafting e melhorias. A lista é montada em
## código e reconstruída quando o painel abre ou o inventário muda.

var _conteudo: VBoxContainer
var _inventario: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var fundo := ColorRect.new()
	fundo.color = Color(0.04, 0.06, 0.08, 0.97)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)

	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 20)
	add_child(margem)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 20)
	margem.add_child(linha)

	# Coluna esquerda: inventário
	var esquerda := VBoxContainer.new()
	esquerda.custom_minimum_size = Vector2(300.0, 0.0)
	linha.add_child(esquerda)
	var titulo_inv := Label.new()
	titulo_inv.text = "INVENTÁRIO"
	titulo_inv.add_theme_font_size_override("font_size", 22)
	esquerda.add_child(titulo_inv)
	var rolagem_inv := ScrollContainer.new()
	rolagem_inv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	esquerda.add_child(rolagem_inv)
	_inventario = Label.new()
	_inventario.add_theme_font_size_override("font_size", 17)
	rolagem_inv.add_child(_inventario)

	# Coluna direita: crafting e melhorias
	var direita := VBoxContainer.new()
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(direita)
	var topo := HBoxContainer.new()
	direita.add_child(topo)
	var titulo := Label.new()
	titulo.text = "OFICINA"
	titulo.add_theme_font_size_override("font_size", 22)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(titulo)
	var fechar := Button.new()
	fechar.text = "Fechar"
	fechar.custom_minimum_size = Vector2(150.0, 60.0)
	fechar.pressed.connect(func(): Entradas.acao.emit(&"oficina"))
	topo.add_child(fechar)

	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	direita.add_child(rolagem)
	_conteudo = VBoxContainer.new()
	_conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_conteudo.add_theme_constant_override("separation", 8)
	rolagem.add_child(_conteudo)

	visibility_changed.connect(_reconstruir)
	EventBus.inventario_mudou.connect(_reconstruir)
	EventBus.melhoria_comprada.connect(func(_id): _reconstruir())


func _reconstruir() -> void:
	if not visible or _conteudo == null:
		return

	# Inventário
	var linhas: PackedStringArray = []
	var ids := Inventario.itens.keys()
	ids.sort()
	for id in ids:
		linhas.append("%dx %s" % [Inventario.itens[id], Itens.nome(id)])
	_inventario.text = "\n".join(linhas) if not linhas.is_empty() else "(vazio)"

	for filho in _conteudo.get_children():
		filho.queue_free()

	_adicionar_titulo("FABRICAR")
	for id in Receitas.DADOS:
		var r: Dictionary = Receitas.DADOS[id]
		var botao := Button.new()
		botao.text = "%s\n%s" % [r["nome"], Receitas.descrever(r["ingredientes"])]
		botao.custom_minimum_size = Vector2(0.0, 70.0)
		botao.alignment = HORIZONTAL_ALIGNMENT_LEFT
		botao.disabled = not Inventario.pode_fabricar(id)
		botao.pressed.connect(Inventario.fabricar.bind(id))
		_conteudo.add_child(botao)

	_adicionar_titulo("MELHORIAS DO BARCO")
	for id in Melhorias.DADOS:
		var m: Dictionary = Melhorias.DADOS[id]
		var feita := Jogo.tem_melhoria(id)
		var botao2 := Button.new()
		var estado := "  [INSTALADA]" if feita else ""
		botao2.text = "%s%s\n%s\nCusto: %s" % [m["nome"], estado, m["descricao"], Receitas.descrever(m["custo"])]
		botao2.custom_minimum_size = Vector2(0.0, 96.0)
		botao2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		botao2.disabled = feita
		botao2.pressed.connect(Melhorias.comprar.bind(id))
		_conteudo.add_child(botao2)


func _adicionar_titulo(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	_conteudo.add_child(l)
