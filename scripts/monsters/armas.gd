class_name Armas
extends Node
## Arsenal do jogador. Os controles mobile têm um botão só de "atirar":
## a mira é a direção da câmera com assistência (puxa para o monstro exposto
## mais próximo do centro da tela), porque mirar no dedo num mar balançando
## é frustrante.

const ARMAS := {
	&"arpao": {"nome": "Arpão", "municao": &"ponta_arpao", "recarga": 2.2, "dano": 60.0},
	&"espingarda": {"nome": "Espingarda", "municao": &"cartucho", "recarga": 1.2, "dano": 95.0},
	&"pistola_sinalizacao": {"nome": "Pistola de sinalização", "municao": &"sinalizador", "recarga": 1.6, "dano": 0.0},
}

const ANGULO_ASSISTENCIA := 14.0   # graus
const ALCANCE_ESPINGARDA := 30.0

var barco: Barco
var camera_rig: CameraBarco
var atual: StringName = &"arpao"

var _espera: float = 0.0


func _process(delta: float) -> void:
	_espera = maxf(_espera - delta, 0.0)


func disponiveis() -> Array[StringName]:
	var lista: Array[StringName] = []
	for id in ARMAS:
		if Inventario.tem(id):
			lista.append(id)
	return lista


func trocar() -> void:
	var lista := disponiveis()
	if lista.is_empty():
		return
	var i := lista.find(atual)
	atual = lista[(i + 1) % lista.size()]
	EventBus.arma_mudou.emit(atual)
	EventBus.mensagem.emit("Arma: %s" % ARMAS[atual]["nome"], 1.5)


func municao_atual() -> int:
	return Inventario.quantidade(ARMAS[atual]["municao"])


func atirar() -> void:
	if barco == null or camera_rig == null:
		return
	if not Inventario.tem(atual):
		trocar()
		return
	if _espera > 0.0:
		return
	var def: Dictionary = ARMAS[atual]
	if not Inventario.remover(def["municao"], 1):
		EventBus.mensagem.emit("Sem munição: %s." % Itens.nome(def["municao"]), 2.0)
		return
	_espera = def["recarga"]

	var origem := barco.global_position + Vector3(0.0, 2.2, 0.0)
	var direcao := _direcao_com_assistencia(origem)

	match atual:
		&"arpao":
			_lancar(Projetil.Modo.ARPAO, origem, direcao, 62.0, def["dano"])
		&"pistola_sinalizacao":
			_lancar(Projetil.Modo.SINALIZADOR, origem, direcao + Vector3.UP * 0.35, 38.0, 0.0)
		&"espingarda":
			_disparo_espingarda(origem, direcao, def["dano"])
	camera_rig.adicionar_trauma(0.25 if atual == &"espingarda" else 0.1)


func _direcao_com_assistencia(origem: Vector3) -> Vector3:
	var mira := camera_rig.direcao_mira()
	var melhor := mira
	var menor_angulo := deg_to_rad(ANGULO_ASSISTENCIA)
	for no in get_tree().get_nodes_in_group("monstros"):
		var m := no as Monstro
		if m == null or not m.esta_exposto():
			continue
		var para := (m.centro_hitbox() - origem).normalized()
		var ang := mira.angle_to(para)
		if ang < menor_angulo:
			menor_angulo = ang
			melhor = para
	return melhor


func _lancar(modo: Projetil.Modo, origem: Vector3, direcao: Vector3, vel: float, dano: float) -> void:
	var p := Projetil.new()
	barco.get_parent().add_child(p)
	p.iniciar(modo, origem, direcao, vel, dano)


func _disparo_espingarda(origem: Vector3, direcao: Vector3, dano: float) -> void:
	# Clarão rápido na boca da arma.
	var flash := OmniLight3D.new()
	flash.light_energy = 8.0
	flash.omni_range = 18.0
	flash.light_color = Color(1.0, 0.8, 0.5)
	barco.get_parent().add_child(flash)
	flash.global_position = origem + direcao * 1.5
	get_tree().create_timer(0.07).timeout.connect(flash.queue_free)

	for no in get_tree().get_nodes_in_group("monstros"):
		var m := no as Monstro
		if m == null or not m.esta_exposto():
			continue
		var para := m.centro_hitbox() - origem
		var dist := para.length() - m.raio_hitbox()
		if dist > ALCANCE_ESPINGARDA:
			continue
		if direcao.angle_to(para.normalized()) < deg_to_rad(9.0):
			# O chumbo se espalha: quanto mais longe, menos dano.
			m.receber_dano(dano * (1.0 - clampf(dist / ALCANCE_ESPINGARDA, 0.0, 0.8)), "espingarda")
