class_name CameraBarco
extends Node3D
## Câmera em terceira pessoa que orbita o barco.
## Arrastar o dedo (ou botão direito do mouse) gira a câmera; sem toque por
## alguns segundos ela volta suavemente para trás do barco.

@export var distancia: float = 15.0
@export var altura_pivo: float = 2.4

var alvo: Barco
var camera: Camera3D

var _yaw_extra: float = 0.0
var _pitch: float = deg_to_rad(-17.0)
var _tempo_sem_toque: float = 10.0
var _yaw_barco: float = 0.0
var _pivo_suave: Vector3 = Vector3.ZERO
var _trauma: float = 0.0
var _ruido_t: float = 0.0


func _ready() -> void:
	add_to_group("camera_jogador")
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.12
	camera.far = 7000.0
	camera.current = true
	add_child(camera)
	EventBus.dano_casco.connect(func(q: float, _c: String): adicionar_trauma(clampf(q / 25.0, 0.1, 0.8)))
	EventBus.origem_deslocada.connect(func(d: Vector3): _pivo_suave -= d)


func adicionar_trauma(valor: float) -> void:
	_trauma = minf(_trauma + valor, 1.0)


func _process(delta: float) -> void:
	if alvo == null:
		return

	# --- Entrada de olhar ---
	var olhar := Entradas.consumir_olhar()
	if olhar.length_squared() > 0.0:
		_yaw_extra -= olhar.x * 0.0035
		_pitch = clampf(_pitch - olhar.y * 0.0035, deg_to_rad(-55.0), deg_to_rad(-3.0))
		_tempo_sem_toque = 0.0
	else:
		_tempo_sem_toque += delta
	if _tempo_sem_toque > 3.0:
		_yaw_extra = lerp_angle(_yaw_extra, 0.0, 1.0 - exp(-delta * 1.2))

	# --- Guinada do barco (sem balanço, para a câmera não enjoar) ---
	var proa := -alvo.global_transform.basis.z
	var yaw_alvo := atan2(-proa.x, -proa.z)
	_yaw_barco = lerp_angle(_yaw_barco, yaw_alvo, 1.0 - exp(-delta * 2.2))

	var pivo := alvo.global_position + Vector3(0.0, altura_pivo, 0.0)
	_pivo_suave = _pivo_suave.lerp(pivo, 1.0 - exp(-delta * 9.0))

	var orientacao := Basis(Vector3.UP, _yaw_barco + _yaw_extra) * Basis(Vector3.RIGHT, _pitch)
	var posicao := _pivo_suave + orientacao * Vector3(0.0, 0.0, distancia)

	# Nunca deixa a câmera afundar na água.
	var piso := Mar.altura_em(posicao) + 1.3
	posicao.y = maxf(posicao.y, piso)

	global_position = posicao
	look_at(_pivo_suave, Vector3.UP)

	# --- Tremor ---
	var base := Mar.estado_mar * 0.04 + Clima.tempestade * 0.05
	_trauma = maxf(_trauma - delta * 0.9, 0.0)
	var forca := minf(_trauma * _trauma + base, 1.0)
	_ruido_t += delta * 18.0
	camera.rotation = Vector3(
		sin(_ruido_t * 1.3) * forca * 0.05,
		sin(_ruido_t * 0.9 + 2.0) * forca * 0.05,
		sin(_ruido_t * 1.1 + 4.0) * forca * 0.08
	)


## Direção para onde a câmera olha (usada pela mira das armas).
func direcao_mira() -> Vector3:
	return -camera.global_transform.basis.z
