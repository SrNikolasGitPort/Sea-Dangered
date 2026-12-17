class_name Projetil
extends Node3D
## Projétil simples: arpão (dano em linha reta com queda) ou sinalizador
## (cai na água, fica boiando aceso e afasta criaturas próximas).
## A colisão com monstros é feita testando o segmento percorrido a cada frame,
## sem depender da física do Godot.

enum Modo { ARPAO, SINALIZADOR }

var modo: Modo = Modo.ARPAO
var velocidade: Vector3 = Vector3.ZERO
var dano: float = 60.0

var _gravidade: float = 7.0
var _vida: float = 5.0
var _cravado: bool = false
var _boiando: bool = false
var _luz: OmniLight3D
var _tick_susto: float = 0.0


func iniciar(modo_projetil: Modo, origem: Vector3, direcao: Vector3, vel: float, dano_causado: float) -> void:
	modo = modo_projetil
	dano = dano_causado
	global_position = origem
	velocidade = direcao.normalized() * vel
	add_to_group("desloca_origem")

	if modo == Modo.ARPAO:
		_vida = 4.0
		_gravidade = 7.0
		var haste := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.02
		cil.bottom_radius = 0.03
		cil.height = 1.4
		haste.mesh = cil
		haste.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.5, 0.55)
		mat.metallic = 0.8
		haste.material_override = mat
		add_child(haste)
	else:
		_vida = 28.0
		_gravidade = 9.8
		var bola := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.12
		esfera.height = 0.24
		bola.mesh = esfera
		var mat2 := StandardMaterial3D.new()
		mat2.albedo_color = Color(1.0, 0.2, 0.1)
		mat2.emission_enabled = true
		mat2.emission = Color(1.0, 0.25, 0.1)
		mat2.emission_energy_multiplier = 6.0
		bola.material_override = mat2
		add_child(bola)

		_luz = OmniLight3D.new()
		_luz.light_color = Color(1.0, 0.25, 0.15)
		_luz.omni_range = 70.0
		_luz.light_energy = 5.0
		add_child(_luz)


func _physics_process(delta: float) -> void:
	_vida -= delta
	if _vida <= 0.0:
		queue_free()
		return

	if modo == Modo.SINALIZADOR and _luz != null:
		# A chama oscila e some nos últimos segundos.
		_luz.light_energy = (4.0 + randf() * 2.0) * clampf(_vida / 4.0, 0.0, 1.0)

	if _cravado:
		return

	if _boiando:
		_flutuar(delta)
		return

	var anterior := global_position
	velocidade.y -= _gravidade * delta
	global_position += velocidade * delta
	if velocidade.length() > 0.1 and modo == Modo.ARPAO:
		look_at(global_position + velocidade, Vector3.UP)

	if modo == Modo.ARPAO and _testar_acerto(anterior, global_position):
		return

	if global_position.y <= Mar.altura_em(global_position):
		if modo == Modo.SINALIZADOR:
			_boiando = true
		else:
			queue_free()  # errou: afundou na água


func _testar_acerto(a: Vector3, b: Vector3) -> bool:
	for no in get_tree().get_nodes_in_group("monstros"):
		var m := no as Monstro
		if m == null or not m.esta_exposto():
			continue
		var ponto := Geometry3D.get_closest_point_to_segment(m.centro_hitbox(), a, b)
		if ponto.distance_to(m.centro_hitbox()) <= m.raio_hitbox() + 0.4:
			m.receber_dano(dano, "arpão")
			_cravado = true
			_vida = minf(_vida, 2.5)
			global_position = ponto
			return true
	return false


func _flutuar(delta: float) -> void:
	var h := Mar.altura_em(global_position)
	global_position.y = lerpf(global_position.y, h + 0.1, 1.0 - exp(-delta * 8.0))
	# Deriva com o vento.
	global_position += Vector3(Clima.vento_dir.x, 0.0, Clima.vento_dir.y) * 0.4 * delta

	_tick_susto -= delta
	if _tick_susto <= 0.0:
		_tick_susto = 1.0
		for no in get_tree().get_nodes_in_group("monstros"):
			var m := no as Monstro
			if m != null and m.global_position.distance_to(global_position) < 50.0:
				m.assustar(8.0)
