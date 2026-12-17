class_name Ilha
extends StaticBody3D
## Ilha procedural: relevo gerado por ruído com queda radial, cores por altitude
## (areia, mata, rocha) e colisão de verdade. A parte submersa fica visível por
## baixo da água graças à absorção do shader do oceano.

const RESOLUCAO := 84

var dados: Dictionary = {}


## Monta a ilha a partir de uma entrada de `Navegacao.PONTOS`.
func montar(ponto: Dictionary) -> void:
	dados = ponto
	add_to_group("terra")
	collision_layer = 2
	collision_mask = 0

	var raio: float = ponto["raio"]
	var malha := _gerar_malha(raio, int(ponto["semente"]))

	var mi := MeshInstance3D.new()
	mi.mesh = malha
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.96
	mi.material_override = mat
	add_child(mi)

	var colisor := CollisionShape3D.new()
	colisor.shape = malha.create_trimesh_shape()
	add_child(colisor)

	if bool(ponto.get("seguro", false)) and not bool(ponto.get("inicio", false)):
		_adicionar_farol(raio)


func _gerar_malha(raio: float, semente: int) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.fractal_type = FastNoiseLite.FRACTAL_FBM
	ruido.fractal_octaves = 5
	ruido.frequency = 1.6 / raio

	var meia := raio * 1.35
	var passo := meia * 2.0 / float(RESOLUCAO)
	var altura_max := clampf(raio * 0.1 + 6.0, 8.0, 60.0)
	var alturas := PackedFloat32Array()
	alturas.resize((RESOLUCAO + 1) * (RESOLUCAO + 1))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for j in RESOLUCAO + 1:
		for i in RESOLUCAO + 1:
			var x := -meia + float(i) * passo
			var z := -meia + float(j) * passo
			var dist := Vector2(x, z).length() / raio
			# Máscara radial irregular: a costa nunca é um círculo perfeito.
			var irregular := ruido.get_noise_2d(x * 0.6 + 500.0, z * 0.6) * 0.35
			var massa := clampf(1.0 - (dist + irregular), -1.0, 1.0)
			var elevacao := pow(maxf(massa, 0.0), 1.15) * altura_max
			elevacao *= 0.55 + 0.9 * (ruido.get_noise_2d(x, z) * 0.5 + 0.5)
			# Fundo marinho desce suavemente além da praia.
			var h := elevacao - 5.0 + minf(massa, 0.0) * 25.0 + maxf(massa, 0.0) * 5.0
			alturas[j * (RESOLUCAO + 1) + i] = h
			st.set_color(_cor_por_altura(h, altura_max))
			st.add_vertex(Vector3(x, h, z))

	for j in RESOLUCAO:
		for i in RESOLUCAO:
			var a := j * (RESOLUCAO + 1) + i
			var b := a + 1
			var c := a + (RESOLUCAO + 1)
			var d := c + 1
			# Sentido horário visto de cima = face voltada para cima no Godot.
			for idx in [a, b, c, b, d, c]:
				st.add_index(idx)

	st.generate_normals()
	return st.commit()


func _cor_por_altura(h: float, altura_max: float) -> Color:
	if h < -0.4:
		return Color(0.46, 0.42, 0.3)                       # areia submersa
	if h < 0.9:
		return Color(0.78, 0.72, 0.52)                      # praia
	if h < altura_max * 0.55:
		var t := clampf(h / (altura_max * 0.55), 0.0, 1.0)
		return Color(0.14, 0.33, 0.1).lerp(Color(0.2, 0.28, 0.1), t)  # mata
	return Color(0.36, 0.33, 0.3)                           # rocha


func _adicionar_farol(raio: float) -> void:
	var torre := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 1.4
	cil.bottom_radius = 2.2
	cil.height = 16.0
	torre.mesh = cil
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.88, 0.85)
	torre.material_override = mat
	# Fica perto do centro, em cima do ponto mais alto aproximado.
	torre.position = Vector3(raio * 0.05, _altura_max_estimada(raio) * 0.7 + 8.0, 0.0)
	add_child(torre)

	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.85, 0.5)
	luz.omni_range = 260.0
	luz.light_energy = 3.0
	luz.position = torre.position + Vector3(0.0, 9.0, 0.0)
	add_child(luz)


func _altura_max_estimada(raio: float) -> float:
	return clampf(raio * 0.1 + 6.0, 8.0, 60.0)
