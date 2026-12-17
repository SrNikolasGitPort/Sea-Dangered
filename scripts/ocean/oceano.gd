class_name Oceano
extends MeshInstance3D
## Malha do oceano. É um disco com anéis cada vez mais espaçados: muita
## geometria perto do jogador (onde as ondas importam) e pouca no horizonte.
## O disco acompanha o alvo; o shader calcula a altura a partir da posição
## no mundo, então a água parece parada enquanto o disco anda por baixo dela.

const RAIO := 3200.0
const ANEIS := 96
const SEGMENTOS := 160
const RAIO_INTERNO := 1.5

var alvo: Node3D

var _material: ShaderMaterial
var _tempo: float = 0.0


func _ready() -> void:
	mesh = _construir_malha()
	# A malha é deslocada na GPU, então a caixa de culling precisa ser folgada.
	extra_cull_margin = 200.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/oceano.gdshader")
	_material.set_shader_parameter("normal_detalhe", _criar_textura_detalhe())
	material_override = _material


func _process(delta: float) -> void:
	_tempo = fposmod(_tempo + delta, 1000.0)

	if alvo != null:
		global_position = Vector3(alvo.global_position.x, 0.0, alvo.global_position.z)

	var ondas := Mar.parametros_shader()
	_material.set_shader_parameter("ondas_a", ondas[0])
	_material.set_shader_parameter("ondas_b", ondas[1])
	_material.set_shader_parameter("altura_ref", maxf(Mar.amplitude_total, 0.15))
	_material.set_shader_parameter("tempo", _tempo)
	_material.set_shader_parameter("vento_dir", Clima.vento_dir)
	_material.set_shader_parameter("luz_ambiente", Clima.luz_do_dia())
	_material.set_shader_parameter("escurecimento", Clima.tempestade)
	_material.set_shader_parameter("biolum", Clima.bioluminescencia)


func _construir_malha() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normais := PackedVector3Array()
	var indices := PackedInt32Array()

	# Crescimento geométrico do raio entre anéis.
	var crescimento := pow(RAIO / RAIO_INTERNO, 1.0 / float(ANEIS - 1))

	var raio := RAIO_INTERNO
	for anel in ANEIS:
		for s in SEGMENTOS:
			var ang := TAU * float(s) / float(SEGMENTOS)
			vertices.append(Vector3(cos(ang) * raio, 0.0, sin(ang) * raio))
			normais.append(Vector3.UP)
		raio *= crescimento

	for anel in ANEIS - 1:
		for s in SEGMENTOS:
			var prox := (s + 1) % SEGMENTOS
			var a := anel * SEGMENTOS + s
			var b := anel * SEGMENTOS + prox
			var c := (anel + 1) * SEGMENTOS + s
			var d := (anel + 1) * SEGMENTOS + prox
			# O Godot considera "frente" o sentido horário visto de cima.
			indices.append_array([a, c, b, b, c, d])

	# Tampa central (leque de triângulos).
	var centro := vertices.size()
	vertices.append(Vector3.ZERO)
	normais.append(Vector3.UP)
	for s in SEGMENTOS:
		var prox := (s + 1) % SEGMENTOS
		indices.append_array([centro, s, prox])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_INDEX] = indices

	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malha


## Textura de normais de microondas gerada por ruído, sem depender de arquivos.
func _criar_textura_detalhe() -> NoiseTexture2D:
	var ruido := FastNoiseLite.new()
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = 0.018
	ruido.fractal_type = FastNoiseLite.FRACTAL_FBM
	ruido.fractal_octaves = 4

	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 6.0
	tex.noise = ruido
	return tex
