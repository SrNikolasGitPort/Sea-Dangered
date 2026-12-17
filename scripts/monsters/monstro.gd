class_name Monstro
extends Node3D
## Criatura marinha com máquina de estados.
##
## Fluxo geral:  EMERGINDO -> ESPREITANDO (rondando o barco) -> APROXIMANDO ->
## ATACANDO -> RECUANDO -> (volta a espreitar ou) AFUNDANDO.
## Cada espécie ajusta esse ciclo pelos números em `DADOS` e por pequenas
## diferenças de comportamento em `_atualizar_*`.

enum Estado { EMERGINDO, ESPREITANDO, APROXIMANDO, ATACANDO, RECUANDO, AFUNDANDO, MORTO }

const DISTANCIA_DESPAWN := 420.0

const DADOS := {
	&"tubarao": {
		"nome": "tubarão",
		"vida": 90.0, "velocidade": 6.5, "investida": 13.0, "giro": 2.6,
		"alcance": 4.2, "dano_casco": 9.0, "impulso": 5200.0, "susto": 5.0,
		"dist_espreita": 22.0, "ataques_max": 4, "raio_hit": 1.6,
		"profundidade_espreita": 0.5, "luz_assusta": true,
	},
	&"lula": {
		"nome": "lula-gigante",
		"vida": 320.0, "velocidade": 4.2, "investida": 5.5, "giro": 1.4,
		"alcance": 10.0, "dano_casco": 4.0, "impulso": 0.0, "susto": 7.0,
		"dist_espreita": 30.0, "ataques_max": 2, "raio_hit": 4.5,
		"profundidade_espreita": 2.5, "luz_assusta": true, "duracao_ataque": 18.0,
	},
	&"leviata": {
		"nome": "leviatã",
		"vida": 99999.0, "velocidade": 5.0, "investida": 16.0, "giro": 0.5,
		"alcance": 32.0, "dano_casco": 22.0, "impulso": 14000.0, "susto": 28.0,
		"dist_espreita": 30.0, "ataques_max": 1, "raio_hit": 14.0,
		"profundidade_espreita": 24.0, "luz_assusta": false,
	},
}

var tipo: StringName
var dados: Dictionary = {}
var alvo: Barco
var estado: Estado = Estado.EMERGINDO
var vida: float = 1.0

var _tempo_estado: float = 0.0
var _duracao_estado: float = 3.0
var _prof_atual: float = 8.0       # metros abaixo da superfície (negativo = fora d'água)
var _prof_alvo: float = 1.0
var _sentido_orbita: float = 1.0
var _ataques: int = 0
var _dano_recente: float = 0.0
var _acumulado_casco: float = 0.0
var _visual: Node3D
var _cauda: Node3D
var _tentaculos: Array = []
var _fase_anim: float = 0.0
var _impacto_feito: bool = false


## Cria e posiciona o monstro. Chamar depois de `add_child`.
func iniciar(tipo_monstro: StringName, barco: Barco, posicao_inicial: Vector3) -> void:
	tipo = tipo_monstro
	dados = DADOS[tipo]
	alvo = barco
	vida = dados["vida"]
	global_position = posicao_inicial
	_sentido_orbita = [-1.0, 1.0].pick_random()
	_prof_atual = float(dados["profundidade_espreita"]) + 6.0
	_prof_alvo = float(dados["profundidade_espreita"])

	add_to_group("monstros")
	add_to_group("desloca_origem")

	_visual = MonstroVisual.construir(tipo)
	add_child(_visual)
	if _visual.has_meta("cauda"):
		_cauda = _visual.get_meta("cauda")
	if _visual.has_meta("tentaculos"):
		_tentaculos = _visual.get_meta("tentaculos")

	# A "frente" dos modelos é -Z, o mesmo padrão do `look_at`.
	look_at(Vector3(barco.global_position.x, global_position.y, barco.global_position.z), Vector3.UP)
	_mudar(Estado.EMERGINDO, 3.0)
	EventBus.monstro_avistado.emit(self)


func _physics_process(delta: float) -> void:
	if estado == Estado.MORTO:
		_afundar_cadaver(delta)
		return
	if alvo == null or not is_instance_valid(alvo):
		queue_free()
		return

	_tempo_estado += delta
	_dano_recente = maxf(_dano_recente - delta * 8.0, 0.0)
	_fase_anim += delta

	var para_barco := alvo.global_position - global_position
	para_barco.y = 0.0
	var dist := para_barco.length()
	if dist > DISTANCIA_DESPAWN:
		queue_free()
		return

	# A presença assusta: quanto mais perto (e exposto), mais a sanidade cai.
	var perto := 1.0 - clampf(dist / 70.0, 0.0, 1.0)
	Sobrevivencia.presenca_monstro = maxf(Sobrevivencia.presenca_monstro, perto * (0.4 + 0.6 * _exposicao()))

	match estado:
		Estado.EMERGINDO:
			_estado_emergindo()
		Estado.ESPREITANDO:
			_estado_espreitando(delta)
		Estado.APROXIMANDO:
			_estado_aproximando(delta, dist)
		Estado.ATACANDO:
			_estado_atacando(delta, dist)
		Estado.RECUANDO:
			_estado_recuando(delta)
		Estado.AFUNDANDO:
			_estado_afundando()

	_ajustar_altura(delta)
	_animar(delta)


# --- Estados ---------------------------------------------------------------

func _estado_emergindo() -> void:
	_prof_alvo = dados["profundidade_espreita"]
	if _tempo_estado >= _duracao_estado:
		_mudar(Estado.ESPREITANDO, randf_range(8.0, 16.0))


func _estado_espreitando(delta: float) -> void:
	_prof_alvo = dados["profundidade_espreita"]
	var centro := alvo.global_position
	var ang := atan2(global_position.z - centro.z, global_position.x - centro.x)
	var prox := ang + _sentido_orbita * 0.35
	var raio: float = dados["dist_espreita"]
	var ponto := centro + Vector3(cos(prox), 0.0, sin(prox)) * raio
	_navegar(ponto, dados["velocidade"], delta)

	if tipo == &"leviata":
		# O leviatã só ronda por baixo, fazendo o chão do mundo tremer.
		get_tree().call_group("camera_jogador", "adicionar_trauma", 0.012)

	if _tempo_estado >= _duracao_estado:
		_mudar(Estado.APROXIMANDO, 14.0)


func _estado_aproximando(delta: float, dist: float) -> void:
	match tipo:
		&"tubarao":
			_prof_alvo = 0.4
			var previsao := alvo.global_position + alvo.linear_velocity * 0.6
			_navegar(previsao, dados["investida"], delta)
			if dist < float(dados["alcance"]):
				_morder()
		&"lula":
			_prof_alvo = 0.8
			var dir := (alvo.global_position - global_position)
			dir.y = 0.0
			_navegar(alvo.global_position - dir.normalized() * 6.0, dados["investida"], delta)
			if dist < float(dados["alcance"]):
				_mudar(Estado.ATACANDO, float(dados["duracao_ataque"]))
		&"leviata":
			# Em vez de atacar logo, rodeia mais uma vez e emerge ao lado do barco.
			_preparar_emergencia()

	if _tempo_estado > _duracao_estado:  # perdeu o alvo: desiste e volta a rondar
		_mudar(Estado.ESPREITANDO, randf_range(6.0, 10.0))


func _estado_atacando(delta: float, dist: float) -> void:
	match tipo:
		&"lula":
			_prof_alvo = 0.3
			var dir := alvo.global_position - global_position
			dir.y = 0.0
			_navegar(alvo.global_position - dir.normalized() * 7.0, 2.5, delta)
			# Tentáculos seguram o casco: freiam o barco e vão amassando a madeira.
			alvo.empurrar(-alvo.linear_velocity * alvo.mass * 0.9 * delta)
			_acumulado_casco += float(dados["dano_casco"]) * delta
			if _acumulado_casco >= 2.0:
				alvo.receber_dano_casco(_acumulado_casco, String(dados["nome"]))
				_acumulado_casco = 0.0
			Sobrevivencia.susto(float(dados["susto"]) * delta * 0.4)
			if _tempo_estado >= _duracao_estado or _dano_recente > vida * 0.22:
				_soltar_barco()
		&"leviata":
			_estado_emergencia(delta, dist)
		_:
			_mudar(Estado.RECUANDO, 5.0)


func _estado_recuando(delta: float) -> void:
	_prof_alvo = float(dados["profundidade_espreita"]) + 4.0
	var fuga := global_position - alvo.global_position
	fuga.y = 0.0
	_navegar(global_position + fuga.normalized() * 30.0, float(dados["velocidade"]) * 0.9, delta)
	if _tempo_estado >= _duracao_estado:
		if _ataques >= int(dados["ataques_max"]) or vida < float(dados["vida"]) * 0.35:
			_mudar(Estado.AFUNDANDO, 5.0)
		else:
			_mudar(Estado.ESPREITANDO, randf_range(5.0, 10.0))


func _estado_afundando() -> void:
	_prof_alvo = 30.0
	if _tempo_estado >= _duracao_estado:
		queue_free()


# --- Ataques específicos ---------------------------------------------------

func _morder() -> void:
	var dir := alvo.global_position - global_position
	dir.y = 0.0
	dir = dir.normalized()
	alvo.receber_dano_casco(dados["dano_casco"], String(dados["nome"]))
	alvo.empurrar(Vector3(dir.x, 0.15, dir.z) * float(dados["impulso"]), global_position)
	Sobrevivencia.susto(dados["susto"])
	_ataques += 1
	_mudar(Estado.RECUANDO, randf_range(4.0, 6.0))


func _soltar_barco() -> void:
	_ataques += 1
	_acumulado_casco = 0.0
	_mudar(Estado.RECUANDO, 6.0)


func _preparar_emergencia() -> void:
	# Teleporta (embaixo d'água, invisível) para o lado do barco e começa a subir.
	var lateral := alvo.global_transform.basis.x * _sentido_orbita
	lateral.y = 0.0
	var ponto := alvo.global_position + lateral.normalized() * 55.0
	global_position.x = ponto.x
	global_position.z = ponto.z
	_prof_atual = 26.0
	_impacto_feito = false
	_mudar(Estado.ATACANDO, 14.0)


func _estado_emergencia(delta: float, dist: float) -> void:
	# Sobe com a boca para o barco; quando fica perto, a "onda" do corpo bate no casco.
	_prof_alvo = -3.0
	_navegar(alvo.global_position, dados["investida"] * 0.8, delta)
	if dist < float(dados["alcance"]) and not _impacto_feito:
		_impacto_feito = true
		var dir := alvo.global_position - global_position
		dir.y = 0.0
		alvo.empurrar(dir.normalized() * float(dados["impulso"]), global_position)
		alvo.receber_dano_casco(dados["dano_casco"], String(dados["nome"]))
		Sobrevivencia.susto(dados["susto"])
		Mar.onda_extrema(0.9, 14.0)
		get_tree().call_group("camera_jogador", "adicionar_trauma", 0.95)
		_ataques += 1
	if _impacto_feito and _tempo_estado > 5.0:
		_mudar(Estado.AFUNDANDO, 6.0)
	elif _tempo_estado >= _duracao_estado:
		_mudar(Estado.AFUNDANDO, 6.0)


# --- Interação com o jogador -----------------------------------------------

## O que pode ser acertado por armas: só o que está fora d'água.
func esta_exposto() -> bool:
	return _prof_atual < 2.2 and estado != Estado.MORTO


func centro_hitbox() -> Vector3:
	return global_position


func raio_hitbox() -> float:
	return dados.get("raio_hit", 1.5)


func receber_dano(quantidade: float, _origem: String = "") -> void:
	if estado == Estado.MORTO:
		return
	vida -= quantidade
	_dano_recente += quantidade
	if vida <= 0.0:
		_morrer()
	elif estado in [Estado.ESPREITANDO, Estado.APROXIMANDO] and tipo != &"leviata":
		# Ferido, o bicho fica mais cauteloso.
		if vida < float(dados["vida"]) * 0.5 and randf() < 0.6:
			_mudar(Estado.RECUANDO, 6.0)


## Sinalizadores e luz forte afastam a maioria das criaturas.
func assustar(duracao: float) -> void:
	if estado == Estado.MORTO or estado == Estado.AFUNDANDO:
		return
	if not bool(dados.get("luz_assusta", false)):
		return
	if tipo == &"lula" and estado == Estado.ATACANDO:
		_soltar_barco()
	elif estado != Estado.RECUANDO:
		_mudar(Estado.RECUANDO, duracao)


func _morrer() -> void:
	estado = Estado.MORTO
	_tempo_estado = 0.0
	EventBus.monstro_morto.emit(tipo)
	EventBus.mensagem.emit("Você matou o %s." % dados["nome"], 3.0)
	# Carne para quem sobreviveu.
	var carne := 4 if tipo == &"tubarao" else 6
	Inventario.adicionar(&"peixe_cru", carne)


func _afundar_cadaver(delta: float) -> void:
	_tempo_estado += delta
	_prof_atual += delta * 2.0
	var h := Mar.altura_em(global_position)
	global_position.y = h - _prof_atual
	rotation.z = lerp_angle(rotation.z, PI, 1.0 - exp(-delta * 2.0))  # barriga para cima
	if _tempo_estado > 6.0:
		queue_free()


# --- Movimento -------------------------------------------------------------

func _mudar(novo: Estado, duracao: float) -> void:
	estado = novo
	_tempo_estado = 0.0
	_duracao_estado = duracao
	if novo != Estado.ATACANDO:
		_impacto_feito = false


func _navegar(ponto: Vector3, velocidade: float, delta: float) -> void:
	var para := ponto - global_position
	para.y = 0.0
	if para.length() < 0.2:
		return
	var yaw_alvo := atan2(-para.x, -para.z)
	var diff := angle_difference(rotation.y, yaw_alvo)
	var giro: float = dados["giro"]
	rotation.y += clampf(diff, -giro * delta, giro * delta)

	var frente := -global_transform.basis.z
	frente.y = 0.0
	global_position += frente.normalized() * velocidade * delta


func _ajustar_altura(delta: float) -> void:
	_prof_atual = lerpf(_prof_atual, _prof_alvo, 1.0 - exp(-delta * 1.3))
	var h := Mar.altura_em(global_position)
	global_position.y = lerpf(global_position.y, h - _prof_atual, 1.0 - exp(-delta * 4.0))


## 0 = totalmente submerso, 1 = exposto (usado para calcular o susto).
func _exposicao() -> float:
	return clampf(1.0 - _prof_atual / 6.0, 0.0, 1.0)


func _animar(delta: float) -> void:
	if _cauda != null:
		var velocidade_nado := 4.0 if estado == Estado.APROXIMANDO else 2.2
		_cauda.rotation.y = sin(_fase_anim * velocidade_nado) * 0.45

	var agitacao := 1.0
	if estado == Estado.ATACANDO:
		agitacao = 2.2
	for i in _tentaculos.size():
		var cadeia: Array = _tentaculos[i]
		for s in cadeia.size():
			var junta: Node3D = cadeia[s]
			var f := _fase_anim * 2.0 * agitacao - float(s) * 0.7 + float(i)
			junta.rotation.x = sin(f) * 0.22 * agitacao
			junta.rotation.y = cos(f * 0.8) * 0.18 * agitacao
