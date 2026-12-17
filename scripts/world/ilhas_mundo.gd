class_name IlhasMundo
extends Node3D
## Carrega e descarrega as ilhas da rota conforme o barco se aproxima
## (streaming simples). Também cuida de explorar ilhas e de detectar a chegada
## ao destino.

const RAIO_CARGA := 7500.0
const RAIO_DESCARGA := 9500.0
const INTERVALO := 1.0
const TEMPO_RENASCER_SAQUE := 1800.0   # segundos de jogo até poder saquear de novo

## O que cada lugar oferece. Quantidades são sorteadas perto do valor indicado.
const SAQUE := {
	&"noronha": {&"agua_garrafa": 4, &"madeira": 4, &"corda": 2, &"peixe_cru": 3},
	&"spsp": {&"sucata": 5, &"prego": 8, &"peixe_cru": 4},
	&"saovicente": {&"combustivel_galao": 2, &"enlatado": 4, &"agua_garrafa": 4, &"tecido": 3},
	&"canarias": {&"combustivel_galao": 3, &"enlatado": 5, &"kit_medico": 1, &"cartucho": 4, &"tabua": 3},
	&"madeira": {&"agua_garrafa": 4, &"enlatado": 3, &"tabua": 4, &"prego": 6, &"ponta_arpao": 3},
	&"natal": {},
	&"lisboa": {},
}

var alvo: Barco

var _carregadas: Dictionary = {}     # id -> Ilha
var _acumulado: float = INTERVALO    # força a primeira checagem imediata
var _ultimo_saque: Dictionary = {}   # id -> tempo de jogo
var _chegou: bool = false


func _process(delta: float) -> void:
	if alvo == null:
		return
	_acumulado += delta
	if _acumulado < INTERVALO:
		return
	_acumulado = 0.0
	_atualizar_streaming()
	_verificar_chegada()


func _atualizar_streaming() -> void:
	var pos_jogador := Mundo.posicao_global(alvo.global_position)
	for ponto in Navegacao.PONTOS:
		var id: StringName = ponto["id"]
		var centro := Navegacao.posicao_ponto(ponto)
		var dist := pos_jogador.distance_to(centro)
		if dist < RAIO_CARGA and not _carregadas.has(id):
			_carregar(ponto, centro)
		elif dist > RAIO_DESCARGA and _carregadas.has(id):
			_carregadas[id].queue_free()
			_carregadas.erase(id)


func _carregar(ponto: Dictionary, centro: Vector2) -> void:
	var ilha := Ilha.new()
	add_child(ilha)
	ilha.montar(ponto)
	# Posição local = posição verdadeira menos a origem atual do mundo.
	ilha.global_position = Vector3(centro.x - Mundo.origem_x, 0.0, centro.y - Mundo.origem_z)
	ilha.add_to_group("desloca_origem")
	_carregadas[ponto["id"]] = ilha


## Ponto de interesse mais próximo do barco, ou {} se estiver longe de todos.
func ponto_proximo(distancia_max: float) -> Dictionary:
	var pos := Mundo.posicao_global(alvo.global_position)
	var melhor: Dictionary = {}
	var menor := distancia_max
	for ponto in Navegacao.PONTOS:
		var d := pos.distance_to(Navegacao.posicao_ponto(ponto)) - float(ponto["raio"])
		if d < menor:
			menor = d
			melhor = ponto
	return melhor


## True se o barco está a menos de `margem` metros da costa de algum lugar seguro.
func em_zona_segura(pos_local: Vector3, margem: float = 350.0) -> bool:
	var pos := Mundo.posicao_global(pos_local)
	for ponto in Navegacao.PONTOS:
		if not bool(ponto.get("seguro", false)):
			continue
		var d := pos.distance_to(Navegacao.posicao_ponto(ponto)) - float(ponto["raio"])
		if d < margem:
			return true
	return false


## Distância (m de jogo) até a costa mais próxima, usada para calcular o "medo
## do mar aberto" no diretor de eventos.
func distancia_da_terra(pos_local: Vector3) -> float:
	var pos := Mundo.posicao_global(pos_local)
	var menor := INF
	for ponto in Navegacao.PONTOS:
		var d := pos.distance_to(Navegacao.posicao_ponto(ponto)) - float(ponto["raio"])
		menor = minf(menor, d)
	return maxf(menor, 0.0)


## Ação "interagir": vasculha a ilha que estiver ao alcance.
func explorar() -> void:
	var ponto := ponto_proximo(120.0)
	if ponto.is_empty():
		EventBus.mensagem.emit("Não há nada para explorar por aqui.", 2.0)
		return
	var id: StringName = ponto["id"]
	var tabela: Dictionary = SAQUE.get(id, {})
	if tabela.is_empty():
		EventBus.mensagem.emit("%s: nada para coletar." % ponto["nome"], 2.5)
		return
	var ultimo: float = _ultimo_saque.get(id, -INF)
	if Jogo.tempo_de_jogo - ultimo < TEMPO_RENASCER_SAQUE:
		EventBus.mensagem.emit("Você já vasculhou %s há pouco tempo." % ponto["nome"], 3.0)
		return
	_ultimo_saque[id] = Jogo.tempo_de_jogo

	var resumo: PackedStringArray = []
	for item in tabela:
		var qtd := maxi(1, int(round(float(tabela[item]) * randf_range(0.6, 1.3))))
		Inventario.adicionar(item, qtd)
		resumo.append("%dx %s" % [qtd, Itens.nome(item)])
	Sobrevivencia.gastar_energia(8.0)
	EventBus.mensagem.emit("Em %s você encontrou: %s." % [ponto["nome"], ", ".join(resumo)], 5.0)


func _verificar_chegada() -> void:
	if _chegou:
		return
	var destino := Navegacao.destino_mundo()
	var d := Mundo.posicao_global(alvo.global_position).distance_to(destino)
	if d < 1100.0 and alvo.linear_velocity.length() < 4.0:
		_chegou = true
		EventBus.chegou_ao_destino.emit()
