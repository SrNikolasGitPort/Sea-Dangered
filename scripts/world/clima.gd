extends Node
## Clima e ciclo dia/noite.
##
## O tempo não é aleatório "do nada": ele vem de campos de ruído amostrados na
## posição REAL do barco no mundo. Quem volta para uma região encontra o mesmo
## tipo de tempo, e uma frente de tempestade dá para ver chegando. Eventos do
## diretor podem sobrepor valores temporariamente com `sobrepor()`.

signal relampago(distancia_m: float)

## Duração de um dia de jogo em segundos reais.
const DURACAO_DIA_REAL := 1200.0
## Primeiros segundos de partida com tempo calmo para o jogador aprender.
const TEMPO_PROTEGIDO := 420.0

var hora: float = 7.0                      # 0..24
var vento_dir: Vector2 = Vector2(-0.7, 0.7)  # para ONDE o vento sopra (x leste, y sul)
var vento_vel: float = 6.0                 # m/s
var estado_mar: float = 0.25               # 0..1
var tempestade: float = 0.0                # 0..1
var nevoa: float = 0.0                     # 0..1
var chuva: float = 0.0                     # 0..1
var bioluminescencia: float = 0.0          # 0..1
var flash_relampago: float = 0.0           # 0..1, decai sozinho

var _ruido_tempestade := FastNoiseLite.new()
var _ruido_vento := FastNoiseLite.new()
var _ruido_nevoa := FastNoiseLite.new()
var _ruido_bio := FastNoiseLite.new()
var _tempo_clima: float = 0.0
var _barco: Node3D
var _sobreposicoes: Dictionary = {}        # nome -> {alvo, restante, duracao}
var _proximo_relampago: float = 8.0


func _ready() -> void:
	for r in [_ruido_tempestade, _ruido_vento, _ruido_nevoa, _ruido_bio]:
		r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ruido_tempestade.seed = 1337
	_ruido_tempestade.frequency = 1.0
	_ruido_vento.seed = 4242
	_ruido_nevoa.seed = 777
	_ruido_bio.seed = 99


func _process(delta: float) -> void:
	hora = fposmod(hora + 24.0 * delta / DURACAO_DIA_REAL, 24.0)
	_tempo_clima += delta

	if _barco == null or not is_instance_valid(_barco):
		_barco = get_tree().get_first_node_in_group("barco") as Node3D
	var pos := Vector2.ZERO
	if _barco != null:
		pos = Mundo.posicao_global(_barco.global_position)

	_atualizar_sobreposicoes(delta)
	_atualizar_condicoes(delta, pos)
	_atualizar_relampagos(delta)


## Força uma condição (tempestade, nevoa, estado_mar, bioluminescencia) a
## chegar em `alvo` durante `duracao` segundos, com entrada e saída suaves.
func sobrepor(nome: StringName, alvo: float, duracao: float) -> void:
	_sobreposicoes[nome] = {"alvo": alvo, "restante": duracao, "duracao": duracao}


func _atualizar_sobreposicoes(delta: float) -> void:
	for nome in _sobreposicoes.keys():
		_sobreposicoes[nome]["restante"] -= delta
		if _sobreposicoes[nome]["restante"] <= 0.0:
			_sobreposicoes.erase(nome)


## Intensidade (0..1) da sobreposição: sobe em 20% do tempo e desce nos últimos 30%.
func _peso_sobreposicao(nome: StringName) -> float:
	if not _sobreposicoes.has(nome):
		return 0.0
	var s: Dictionary = _sobreposicoes[nome]
	var t: float = 1.0 - s["restante"] / s["duracao"]
	return smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.7, 1.0, t))


func _com_sobreposicao(nome: StringName, base: float) -> float:
	var peso := _peso_sobreposicao(nome)
	if peso <= 0.0:
		return base
	return lerpf(base, float(_sobreposicoes[nome]["alvo"]), peso)


func _atualizar_condicoes(delta: float, pos: Vector2) -> void:
	var f := 1.0 / 3500.0   # tamanho típico de uma célula de tempo (metros de jogo)
	var t := _tempo_clima * 0.004
	var protecao := clampf(Jogo.tempo_de_jogo / TEMPO_PROTEGIDO, 0.0, 1.0)

	# Tempestade: manchas no ruído, mais frequentes perto do equador (ZCIT).
	var lat := Navegacao.latitude_em(pos)
	var n := _ruido_tempestade.get_noise_3d(pos.x * f, pos.y * f, t)
	var bonus_equador := 0.12 * (1.0 - clampf(absf(lat) / 10.0, 0.0, 1.0))
	var tempestade_alvo := smoothstep(0.28, 0.72, n + bonus_equador) * protecao
	tempestade_alvo = _com_sobreposicao(&"tempestade", tempestade_alvo)

	# Vento: direção predominante por latitude + variação, intensidade pelo ruído.
	var nv := _ruido_vento.get_noise_3d(pos.x * f * 0.7, pos.y * f * 0.7, t) * 0.5 + 0.5
	var para_graus := fposmod(_origem_vento_graus(lat) + 180.0 + (nv - 0.5) * 70.0, 360.0)
	var alvo_dir := Vector2(sin(deg_to_rad(para_graus)), -cos(deg_to_rad(para_graus)))
	var alvo_vel := 3.5 + nv * 5.0 + tempestade_alvo * 17.0
	if absf(lat) < 3.5:
		alvo_vel *= 0.3  # calmaria equatorial: o famoso "doldrums"
	if protecao < 1.0:
		alvo_vel = minf(alvo_vel, lerpf(5.0, 99.0, protecao))

	vento_dir = vento_dir.lerp(alvo_dir, 1.0 - exp(-delta * 0.15)).normalized()
	vento_vel = lerpf(vento_vel, alvo_vel, 1.0 - exp(-delta * 0.2))
	tempestade = lerpf(tempestade, tempestade_alvo, 1.0 - exp(-delta * 0.25))

	var mar_alvo := pow(clampf(vento_vel / 22.0, 0.0, 1.0), 0.9) * 0.9 + tempestade * 0.12
	mar_alvo = clampf(_com_sobreposicao(&"estado_mar", mar_alvo), 0.0, 1.0)
	estado_mar = lerpf(estado_mar, mar_alvo, 1.0 - exp(-delta * 0.3))

	# Neblina: bancos de névoa + um pouco mais ao amanhecer.
	var nn := _ruido_nevoa.get_noise_3d(pos.x * f * 1.4, pos.y * f * 1.4, t * 1.5)
	var nevoa_alvo := smoothstep(0.35, 0.8, nn) * 0.8 * protecao
	if hora > 4.0 and hora < 8.5:
		nevoa_alvo = maxf(nevoa_alvo, 0.18)
	nevoa_alvo = _com_sobreposicao(&"nevoa", nevoa_alvo)
	nevoa = lerpf(nevoa, nevoa_alvo, 1.0 - exp(-delta * 0.2))

	var chuva_alvo := smoothstep(0.35, 0.75, tempestade)
	chuva = lerpf(chuva, chuva_alvo, 1.0 - exp(-delta * 0.4))

	var nb := _ruido_bio.get_noise_3d(pos.x * f * 2.0, pos.y * f * 2.0, t)
	var bio_alvo := smoothstep(0.3, 0.7, nb)
	bio_alvo = _com_sobreposicao(&"bioluminescencia", bio_alvo)
	bioluminescencia = lerpf(bioluminescencia, bio_alvo, 1.0 - exp(-delta * 0.3))


## De onde o vento VEM (graus da bússola) segundo a faixa de latitude:
## alísios de sudeste no hemisfério sul, de nordeste no norte e ventos de
## oeste nas latitudes médias. Foi isso que os navegadores portugueses usaram.
func _origem_vento_graus(lat: float) -> float:
	if lat < -2.0:
		return 120.0                                           # alísio de SE
	if lat < 3.0:
		return lerpf(120.0, 55.0, (lat + 2.0) / 5.0)           # ZCIT, vira de lado
	if lat < 28.0:
		return 55.0                                            # alísio de NE
	if lat < 36.0:
		return lerpf(55.0, 255.0, (lat - 28.0) / 8.0)          # faixa de transição
	return 255.0                                               # ventos de oeste


func _atualizar_relampagos(delta: float) -> void:
	flash_relampago = maxf(flash_relampago - delta * 3.5, 0.0)
	if tempestade < 0.55:
		return
	_proximo_relampago -= delta
	if _proximo_relampago <= 0.0:
		_proximo_relampago = randf_range(5.0, 18.0) * (1.6 - tempestade)
		flash_relampago = 1.0
		relampago.emit(randf_range(300.0, 4000.0))


# --- Sol, lua e luz --------------------------------------------------------

## Vetor apontando PARA o sol.
func direcao_sol() -> Vector3:
	var a := (hora - 6.0) / 24.0 * TAU
	return Vector3(cos(a), sin(a), 0.28).normalized()


func direcao_lua() -> Vector3:
	var a := (hora - 6.0) / 24.0 * TAU + PI
	return Vector3(cos(a), sin(a), -0.2).normalized()


## 0 = escuridão total, 1 = pleno dia.
func luz_do_dia() -> float:
	var e := direcao_sol().y
	return smoothstep(-0.12, 0.22, e) * (1.0 - 0.55 * tempestade)


func eh_noite() -> bool:
	return direcao_sol().y < -0.08


func hora_formatada() -> String:
	var h := int(hora)
	var m := int((hora - h) * 60.0)
	return "%02d:%02d" % [h, m]


func reiniciar() -> void:
	hora = 7.0
	tempestade = 0.0
	nevoa = 0.0
	chuva = 0.0
	estado_mar = 0.25
	vento_vel = 6.0
	_sobreposicoes.clear()
	_tempo_clima = 0.0
