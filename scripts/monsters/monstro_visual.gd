class_name MonstroVisual
extends RefCounted
## Modelos provisórios dos monstros, montados em código com primitivas.
## Cada construtor devolve o nó raiz e guarda em metadados o que o
## `Monstro` precisa animar: "cauda" (Node3D) e/ou "tentaculos" (Array de
## Arrays de Node3D, cada um uma cadeia de juntas).


static func construir(tipo: StringName) -> Node3D:
	match tipo:
		&"tubarao":
			return _tubarao()
		&"lula":
			return _lula()
		&"leviata":
			return _leviata()
	return Node3D.new()


# --- Tubarão ---------------------------------------------------------------

static func _tubarao() -> Node3D:
	var raiz := Node3D.new()
	var pele := _material(Color(0.17, 0.2, 0.23), 0.4)

	var corpo := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.55
	cap.height = 3.8
	corpo.mesh = cap
	corpo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	corpo.scale = Vector3(1.0, 1.0, 0.8)
	corpo.material_override = pele
	raiz.add_child(corpo)

	# Barbatana dorsal: é o que aparece cortando a água.
	var dorsal := MeshInstance3D.new()
	var prisma := PrismMesh.new()
	prisma.size = Vector3(0.9, 1.0, 0.1)
	prisma.left_to_right = 0.8
	dorsal.mesh = prisma
	dorsal.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	dorsal.position = Vector3(0.0, 0.7, 0.2)
	dorsal.material_override = pele
	raiz.add_child(dorsal)

	# Cauda articulada, balança nadando.
	var cauda := Node3D.new()
	cauda.position = Vector3(0.0, 0.0, 1.8)
	raiz.add_child(cauda)
	for sinal in [1.0, -1.0]:
		var lobo := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(0.08, 1.0, 0.45)
		lobo.mesh = caixa
		lobo.position = Vector3(0.0, sinal * 0.4, 0.35)
		lobo.rotation_degrees = Vector3(sinal * 22.0, 0.0, 0.0)
		lobo.material_override = pele
		cauda.add_child(lobo)

	raiz.set_meta("cauda", cauda)
	return raiz


# --- Lula-gigante ----------------------------------------------------------

static func _lula() -> Node3D:
	var raiz := Node3D.new()
	var pele := _material(Color(0.36, 0.09, 0.1), 0.35)

	var manto := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.95
	cap.height = 5.0
	manto.mesh = cap
	manto.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	manto.position = Vector3(0.0, 0.0, 2.0)
	manto.material_override = pele
	raiz.add_child(manto)

	var olho_mat := StandardMaterial3D.new()
	olho_mat.albedo_color = Color(0.95, 0.55, 0.1)
	olho_mat.emission_enabled = true
	olho_mat.emission = Color(1.0, 0.5, 0.05)
	olho_mat.emission_energy_multiplier = 2.5
	for lado in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.38
		esfera.height = 0.76
		olho.mesh = esfera
		olho.position = Vector3(lado * 0.95, 0.15, -0.45)
		olho.material_override = olho_mat
		raiz.add_child(olho)

	# Oito tentáculos em leque; cada um é uma cadeia de juntas que ondula.
	var tentaculos: Array = []
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var cadeia: Array = []
		var base := Node3D.new()
		base.position = Vector3(cos(ang) * 0.55, sin(ang) * 0.55, -0.9)
		base.rotation = Vector3(sin(ang) * 0.35, -cos(ang) * 0.35, 0.0)
		raiz.add_child(base)

		var pai: Node3D = base
		for s in 7:
			var junta := Node3D.new()
			if s > 0:
				junta.position = Vector3(0.0, 0.0, -1.15)
			pai.add_child(junta)

			var seg := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			var r := lerpf(0.28, 0.07, float(s) / 7.0)
			cil.bottom_radius = r
			cil.top_radius = r * 0.82
			cil.height = 1.15
			seg.mesh = cil
			seg.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			seg.position = Vector3(0.0, 0.0, -0.575)
			seg.material_override = pele
			junta.add_child(seg)

			cadeia.append(junta)
			pai = junta
		tentaculos.append(cadeia)

	raiz.set_meta("tentaculos", tentaculos)
	raiz.scale = Vector3.ONE * 1.5
	return raiz


# --- Leviatã ---------------------------------------------------------------

static func _leviata() -> Node3D:
	var raiz := Node3D.new()
	var pele := _material(Color(0.015, 0.025, 0.04), 0.65)

	var corpo := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	corpo.mesh = esfera
	corpo.scale = Vector3(7.0, 3.6, 30.0)
	corpo.material_override = pele
	raiz.add_child(corpo)

	var cauda := Node3D.new()
	cauda.position = Vector3(0.0, 0.0, 28.0)
	raiz.add_child(cauda)
	var barbatana := MeshInstance3D.new()
	barbatana.mesh = esfera
	barbatana.scale = Vector3(11.0, 0.7, 6.0)
	barbatana.position = Vector3(0.0, 0.0, 5.0)
	barbatana.material_override = pele
	cauda.add_child(barbatana)
	raiz.set_meta("cauda", cauda)

	# Pontos bioluminescentes ao longo do dorso: de longe, são a única coisa
	# que denuncia o tamanho da coisa que passa por baixo do barco.
	var brilho := StandardMaterial3D.new()
	brilho.albedo_color = Color(0.1, 0.8, 1.0)
	brilho.emission_enabled = true
	brilho.emission = Color(0.1, 0.8, 1.0)
	brilho.emission_energy_multiplier = 9.0
	brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ponto_mesh := SphereMesh.new()
	ponto_mesh.radius = 0.45
	ponto_mesh.height = 0.9
	for i in 26:
		var z := lerpf(-22.0, 24.0, float(i) / 25.0)
		var perfil := sqrt(maxf(1.0 - pow(z / 30.0, 2.0), 0.0))
		for lado in [-1.0, 1.0]:
			var ponto := MeshInstance3D.new()
			ponto.mesh = ponto_mesh
			ponto.material_override = brilho
			ponto.position = Vector3(lado * 6.0 * perfil * (0.5 + 0.1 * sin(i * 1.7)), 3.0 * perfil, z)
			raiz.add_child(ponto)

	# Olhos grandes, âmbar, no focinho.
	var olho_mat := StandardMaterial3D.new()
	olho_mat.emission_enabled = true
	olho_mat.emission = Color(1.0, 0.55, 0.1)
	olho_mat.emission_energy_multiplier = 7.0
	olho_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for lado in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 1.1
		e.height = 2.2
		olho.mesh = e
		olho.position = Vector3(lado * 5.2, 0.6, -24.5)
		olho.material_override = olho_mat
		raiz.add_child(olho)

	return raiz


static func _material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.rim_enabled = true
	m.rim = 0.4
	m.rim_tint = 0.6
	return m
