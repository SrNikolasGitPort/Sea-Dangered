class_name CeuAmbiente
extends Node3D
## Céu, sol, lua, névoa e tonemapping. Lê o `Clima` a cada frame e aplica na
## cena: a posição do sol vira rotação da luz direcional, a tempestade escurece
## o céu e engrossa a névoa, o relâmpago faz o mundo piscar.

var alvo: Node3D

var _ambiente: Environment
var _sol: DirectionalLight3D
var _lua: DirectionalLight3D
var _mat_ceu: ShaderMaterial
var _tempo: float = 0.0


func _ready() -> void:
	_mat_ceu = ShaderMaterial.new()
	_mat_ceu.shader = load("res://shaders/ceu.gdshader")

	var ceu := Sky.new()
	ceu.sky_material = _mat_ceu
	# O reflexo do céu na água não precisa atualizar todo frame nem ser nítido.
	ceu.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	ceu.radiance_size = Sky.RADIANCE_SIZE_128

	_ambiente = Environment.new()
	_ambiente.background_mode = Environment.BG_SKY
	_ambiente.sky = ceu
	_ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_ambiente.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_ambiente.tonemap_mode = Environment.TONE_MAPPER_ACES
	_ambiente.tonemap_white = 6.0
	_ambiente.glow_enabled = true
	_ambiente.glow_intensity = 0.6
	_ambiente.glow_bloom = 0.08
	_ambiente.fog_enabled = true
	_ambiente.fog_sky_affect = 0.4
	_ambiente.fog_aerial_perspective = 0.35
	_ambiente.adjustment_enabled = true
	_ambiente.adjustment_saturation = 1.05

	var mundo_env := WorldEnvironment.new()
	mundo_env.environment = _ambiente
	add_child(mundo_env)

	_sol = DirectionalLight3D.new()
	_sol.shadow_enabled = true
	_sol.directional_shadow_max_distance = 120.0
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sol.shadow_bias = 0.04
	add_child(_sol)

	_lua = DirectionalLight3D.new()
	_lua.light_color = Color(0.55, 0.65, 0.95)
	_lua.shadow_enabled = false
	add_child(_lua)


func _process(delta: float) -> void:
	_tempo = fposmod(_tempo + delta, 5000.0)

	var dir_sol := Clima.direcao_sol()
	var dir_lua := Clima.direcao_lua()
	var dia := Clima.luz_do_dia()

	# --- Luzes ---
	_sol.global_transform.basis = Basis.looking_at(-dir_sol, Vector3.UP)
	var calor := 1.0 - smoothstep(0.0, 0.4, dir_sol.y)
	_sol.light_color = Color(1.0, 0.97, 0.9).lerp(Color(1.0, 0.55, 0.28), calor)
	_sol.light_energy = maxf(dia * 1.7, 0.0) * (1.0 - Clima.tempestade * 0.6)
	_sol.visible = dir_sol.y > -0.05

	_lua.global_transform.basis = Basis.looking_at(-dir_lua, Vector3.UP)
	var luar := smoothstep(-0.05, 0.25, dir_lua.y) * (1.0 - Clima.tempestade * 0.8) * (1.0 - dia)
	_lua.light_energy = 0.22 * luar
	_lua.visible = _lua.light_energy > 0.01

	# Relâmpago acende tudo por um instante.
	var flash := Clima.flash_relampago
	if flash > 0.0:
		_ambiente.ambient_light_energy = 1.0 + flash * 6.0
	else:
		_ambiente.ambient_light_energy = lerpf(0.35, 1.0, dia)

	# --- Céu ---
	_mat_ceu.set_shader_parameter("dir_sol", dir_sol)
	_mat_ceu.set_shader_parameter("dir_lua", dir_lua)
	_mat_ceu.set_shader_parameter("tempo", _tempo)
	_mat_ceu.set_shader_parameter("tempestade", Clima.tempestade)
	_mat_ceu.set_shader_parameter("cobertura", clampf(0.3 + Clima.tempestade * 0.7 + Clima.nevoa * 0.3, 0.0, 1.0))
	_mat_ceu.set_shader_parameter("vento", Clima.vento_dir)

	# --- Névoa: cor acompanha o horizonte; densidade sobe com a neblina e a chuva ---
	var cor_dia := Color(0.62, 0.74, 0.86).lerp(Color(0.32, 0.36, 0.4), Clima.tempestade)
	var cor_noite := Color(0.015, 0.025, 0.05)
	var cor_nevoa := cor_noite.lerp(cor_dia, dia)
	if flash > 0.0:
		cor_nevoa = cor_nevoa.lerp(Color(0.8, 0.85, 1.0), flash * 0.7)
	_ambiente.fog_light_color = cor_nevoa
	_ambiente.fog_density = lerpf(0.00028, 0.0035, Clima.nevoa) + Clima.chuva * 0.0009
	_ambiente.fog_sun_scatter = 0.1 * dia

	# Exposição do tonemapper: à noite o olho "se acostuma".
	_ambiente.tonemap_exposure = lerpf(1.5, 1.0, dia)
