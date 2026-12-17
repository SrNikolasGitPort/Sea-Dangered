extends Node
## Campo de ondas do oceano (soma de ondas de Gerstner).
##
## A MESMA matemática roda em dois lugares:
##   - na GPU (shaders/oceano.gdshader), para desenhar a superfície;
##   - aqui na CPU, para a física (flutuação do barco, monstros, destroços).
## Os dois recebem os mesmos parâmetros, então o barco sobe e desce
## exatamente junto com a água que o jogador vê.
##
## Fases: guardamos a fase de cada onda em precisão dupla (mod 2π) e
## compensamos o deslocamento de origem, em vez de usar a posição absoluta
## no mundo. Assim não há perda de precisão a centenas de km da partida.

const NUM_ONDAS := 6
const GRAVIDADE := 9.81

## Quanto as cristas "fecham" (0 = senoide pura, 1 = quase quebrando).
const AGUDEZA := 0.8

## Perfil de cada onda: x = desvio da direção do vento (graus),
## y = comprimento de onda (m), z = fração da amplitude total.
const PERFIL: Array[Vector3] = [
	Vector3(0.0, 110.0, 1.00),
	Vector3(18.0, 64.0, 0.55),
	Vector3(-24.0, 38.0, 0.32),
	Vector3(42.0, 21.0, 0.16),
	Vector3(-55.0, 11.0, 0.08),
	Vector3(70.0, 5.5, 0.04),
]

## Estado do mar suavizado (0 = espelho, 1 = tempestade de verdade).
var estado_mar: float = 0.25
## Amplitude da maior onda, em metros (usada pelo shader para a espuma).
var amplitude_total: float = 0.5

var _direcao: Array[Vector2] = []
var _k: PackedFloat32Array = PackedFloat32Array()
var _omega: PackedFloat32Array = PackedFloat32Array()
var _amp: PackedFloat32Array = PackedFloat32Array()
var _q: PackedFloat32Array = PackedFloat32Array()
var _fase: PackedFloat64Array = PackedFloat64Array()

# Onda extrema ("onda assassina"): um pulso suave sobre a onda principal.
var _pulso_pico: float = 0.0
var _pulso_duracao: float = 1.0
var _pulso_restante: float = 0.0


func _ready() -> void:
	for i in NUM_ONDAS:
		_direcao.append(Vector2.RIGHT)
		_k.append(TAU / PERFIL[i].y)
		_omega.append(sqrt(GRAVIDADE * _k[i]))
		_amp.append(0.1)
		_q.append(0.0)
		# Fases iniciais espalhadas para as ondas não nascerem alinhadas.
		_fase.append(fposmod(float(i) * 1.7 + 0.4, TAU))
	EventBus.origem_deslocada.connect(_on_origem_deslocada)
	_recalcular(0.0)


func _process(delta: float) -> void:
	estado_mar = lerpf(estado_mar, Clima.estado_mar, 1.0 - exp(-delta * 0.25))

	if _pulso_restante > 0.0:
		_pulso_restante = maxf(_pulso_restante - delta, 0.0)

	_recalcular(delta)


## Dispara uma onda enorme que dura `duracao` segundos.
## `pico` é o quanto a onda principal cresce (2.0 = dobra de altura).
func onda_extrema(pico: float, duracao: float) -> void:
	_pulso_pico = pico
	_pulso_duracao = maxf(duracao, 1.0)
	_pulso_restante = _pulso_duracao


func _recalcular(delta: float) -> void:
	amplitude_total = lerpf(0.12, 4.2, pow(estado_mar, 1.4))
	var angulo_vento := Clima.vento_dir.angle()

	var pulso := 0.0
	if _pulso_restante > 0.0:
		var t := 1.0 - _pulso_restante / _pulso_duracao
		pulso = _pulso_pico * sin(t * PI)

	for i in NUM_ONDAS:
		_direcao[i] = Vector2.from_angle(angulo_vento + deg_to_rad(PERFIL[i].x))
		var amp := amplitude_total * PERFIL[i].z
		if i == 0:
			amp *= 1.0 + pulso
		_amp[i] = amp
		# Limita a "agudeza" para a soma das ondas nunca formar laços na malha.
		_q[i] = minf(AGUDEZA, 1.0 / maxf(_k[i] * amp * NUM_ONDAS, 0.0001))
		_fase[i] = fposmod(_fase[i] - _omega[i] * delta, TAU)


## Altura da superfície do mar num ponto (coordenadas locais do mundo).
## A malha de Gerstner desloca os pontos também na horizontal, então
## procuramos de forma iterativa qual ponto "de repouso" cai neste lugar.
func altura_em(posicao: Vector3) -> float:
	var qx := posicao.x
	var qz := posicao.z
	for _passo in 3:
		var dx := 0.0
		var dz := 0.0
		for i in NUM_ONDAS:
			var d := _direcao[i]
			var teta := _k[i] * (d.x * qx + d.y * qz) + _fase[i]
			var c := cos(teta) * _q[i] * _amp[i]
			dx += d.x * c
			dz += d.y * c
		qx = posicao.x - dx
		qz = posicao.z - dz

	var altura := 0.0
	for i in NUM_ONDAS:
		var d := _direcao[i]
		altura += _amp[i] * sin(_k[i] * (d.x * qx + d.y * qz) + _fase[i])
	return altura


## Normal aproximada da superfície (diferenças finitas).
func normal_em(posicao: Vector3) -> Vector3:
	var e := 0.6
	var hx := altura_em(posicao + Vector3(e, 0.0, 0.0)) - altura_em(posicao - Vector3(e, 0.0, 0.0))
	var hz := altura_em(posicao + Vector3(0.0, 0.0, e)) - altura_em(posicao - Vector3(0.0, 0.0, e))
	return Vector3(-hx, 2.0 * e, -hz).normalized()


## Parâmetros no formato que o shader espera:
##   ondas_a[i] = (dir.x, dir.y, amplitude, k)
##   ondas_b[i] = (q, fase, 0, 0)
func parametros_shader() -> Array:
	var a: Array = []
	var b: Array = []
	for i in NUM_ONDAS:
		a.append(Vector4(_direcao[i].x, _direcao[i].y, _amp[i], _k[i]))
		b.append(Vector4(_q[i], _fase[i], 0.0, 0.0))
	return [a, b]


func _on_origem_deslocada(deslocamento: Vector3) -> void:
	# O mundo andou `deslocamento` para trás; a fase precisa acompanhar para a
	# onda continuar no mesmo ponto físico (θ = k·d·p + fase).
	for i in NUM_ONDAS:
		var d := _direcao[i]
		_fase[i] = fposmod(_fase[i] + _k[i] * (d.x * deslocamento.x + d.y * deslocamento.z), TAU)
