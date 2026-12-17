class_name EntidadesEvento
extends RefCounted
## Pequenas entidades criadas pelos eventos marítimos: destroços, navio
## fantasma, redemoinho e a "miragem" de alucinação. Ficam juntas aqui porque
## cada uma tem só algumas dezenas de linhas.


## Caixote boiando com suprimentos. Chegar perto recolhe.
class Destroco extends Node3D:
	var barco: Barco
	var _fase: float = randf() * TAU
	var _vida: float = 240.0

	func iniciar(b: Barco, pos: Vector3) -> void:
		barco = b
		global_position = pos
		add_to_group("desloca_origem")
		var mi := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(1.1, 0.7, 0.9)
		mi.mesh = caixa
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.24, 0.14)
		mat.roughness = 0.9
		mi.material_override = mat
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_vida -= delta
		_fase += delta
		var h := Mar.altura_em(global_position)
		global_position.y = h + 0.1 + sin(_fase * 1.3) * 0.05
		rotation.z = sin(_fase * 0.9) * 0.15
		rotation.x = cos(_fase * 0.7) * 0.1
		if _vida <= 0.0 or barco == null or global_position.distance_to(barco.global_position) > 600.0:
			queue_free()
			return
		if global_position.distance_to(barco.global_position) < 6.5:
			_recolher()

	func _recolher() -> void:
		var tabela := [
			[&"tabua", 2], [&"madeira", 2], [&"sucata", 3], [&"plastico", 2],
			[&"corda", 1], [&"tecido", 2], [&"agua_garrafa", 2], [&"enlatado", 2],
			[&"circuito", 1], [&"prego", 6], [&"cartucho", 3],
		]
		var resumo: PackedStringArray = []
		for i in randi_range(2, 3):
			var linha: Array = tabela.pick_random()
			var qtd := randi_range(1, int(linha[1]))
			Inventario.adicionar(linha[0], qtd)
			resumo.append("%dx %s" % [qtd, Itens.nome(linha[0])])
		EventBus.mensagem.emit("Destroços recolhidos: " + ", ".join(resumo), 4.0)
		queue_free()


## Embarcação abandonada que atravessa a névoa. Ninguém a bordo.
class NavioFantasma extends Node3D:
	var barco: Barco
	var _rumo: Vector3
	var _vida: float = 110.0
	var _visitado: bool = false

	func iniciar(b: Barco, pos: Vector3, direcao: Vector3) -> void:
		barco = b
		global_position = pos
		_rumo = direcao.normalized()
		look_at(pos + _rumo, Vector3.UP)
		add_to_group("desloca_origem")

		var madeira := StandardMaterial3D.new()
		madeira.albedo_color = Color(0.06, 0.05, 0.045)
		madeira.roughness = 1.0
		var casco := MeshInstance3D.new()
		var cx := BoxMesh.new()
		cx.size = Vector3(9.0, 4.0, 34.0)
		casco.mesh = cx
		casco.position = Vector3(0.0, 0.8, 0.0)
		casco.material_override = madeira
		add_child(casco)
		for z in [-8.0, 2.0, 11.0]:
			var mastro := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			cil.top_radius = 0.2
			cil.bottom_radius = 0.35
			cil.height = 22.0
			mastro.mesh = cil
			mastro.position = Vector3(0.0, 13.0, z)
			mastro.rotation.z = randf_range(-0.08, 0.08)  # mastros tortos
			mastro.material_override = madeira
			add_child(mastro)
		# Uma única lanterna fraca, esverdeada, acesa num navio sem tripulação.
		var lanterna := OmniLight3D.new()
		lanterna.light_color = Color(0.5, 1.0, 0.7)
		lanterna.omni_range = 30.0
		lanterna.light_energy = 1.6
		lanterna.position = Vector3(0.0, 4.0, 12.0)
		add_child(lanterna)

	func _physics_process(delta: float) -> void:
		_vida -= delta
		global_position += _rumo * 2.2 * delta
		global_position.y = Mar.altura_em(global_position) - 0.5
		if _vida <= 0.0 or barco == null or global_position.distance_to(barco.global_position) > 700.0:
			queue_free()
			return
		var d := global_position.distance_to(barco.global_position)
		if d < 70.0:
			Sobrevivencia.presenca_monstro = maxf(Sobrevivencia.presenca_monstro, 0.5)
		if d < 24.0 and not _visitado:
			_visitado = true
			Inventario.adicionar(&"circuito", 2)
			Inventario.adicionar(&"tecido", 2)
			Inventario.adicionar(&"plastico", 2)
			Sobrevivencia.susto(15.0)
			EventBus.mensagem.emit("Você cruza com o casco. Nenhuma alma a bordo, só um diário ainda molhado. Você leva o que dá.", 6.0)


## Redemoinho: puxa e gira o barco que chegar perto. Dá para escapar a toda
## força, mas o motor precisa vencer a corrente.
class Redemoinho extends Node3D:
	const RAIO := 75.0
	var barco: Barco
	var _vida: float = 70.0
	var _disco: MeshInstance3D

	func iniciar(b: Barco, pos: Vector3) -> void:
		barco = b
		global_position = Vector3(pos.x, 0.0, pos.z)
		add_to_group("desloca_origem")
		_disco = MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 22.0
		cil.bottom_radius = 22.0
		cil.height = 0.05
		_disco.mesh = cil
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.0, 0.01, 0.02, 0.55)
		_disco.material_override = mat
		add_child(_disco)

	func _physics_process(delta: float) -> void:
		_vida -= delta
		rotation.y += delta * 0.9
		global_position.y = Mar.altura_em(global_position) + 0.15
		if _vida <= 0.0 or barco == null:
			queue_free()
			return
		var para := global_position - barco.global_position
		para.y = 0.0
		var dist := para.length()
		if dist > RAIO or dist < 0.5:
			return
		var forca := 1.0 - dist / RAIO
		var tangente := Vector3(-para.z, 0.0, para.x).normalized()
		var aceleracao := (para.normalized() * 1.8 + tangente * 2.4) * forca
		barco.empurrar(aceleracao * barco.mass * delta)
		Sobrevivencia.presenca_monstro = maxf(Sobrevivencia.presenca_monstro, forca * 0.6)
		get_tree().call_group("camera_jogador", "adicionar_trauma", 0.01 + forca * 0.02)
		if dist < 14.0:
			barco.receber_dano_casco(3.0 * delta, "redemoinho")


## Barbatana que não é real: circula, some e deixa dúvida.
class Miragem extends Node3D:
	var barco: Barco
	var _vida: float = 9.0
	var _ang: float = randf() * TAU

	func iniciar(b: Barco) -> void:
		barco = b
		add_to_group("desloca_origem")
		add_child(MonstroVisual.construir(&"tubarao"))

	func _physics_process(delta: float) -> void:
		_vida -= delta
		if _vida <= 0.0 or barco == null:
			queue_free()
			return
		_ang += delta * 0.6
		var alvo := barco.global_position + Vector3(cos(_ang), 0.0, sin(_ang)) * 26.0
		look_at(Vector3(alvo.x, alvo.y, alvo.z) + Vector3(-sin(_ang), 0.0, cos(_ang)), Vector3.UP)
		global_position = Vector3(alvo.x, Mar.altura_em(alvo) - 0.35, alvo.z)
		scale = Vector3.ONE * clampf(_vida, 0.0, 1.0)  # some do nada no final
