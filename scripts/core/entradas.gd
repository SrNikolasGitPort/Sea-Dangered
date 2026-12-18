extends Node
## Camada única de entrada.
## O teclado (para testar no PC) e o toque (HUD mobile) escrevem aqui;
## o resto do jogo só lê daqui e nunca fala direto com o hardware.

## Disparado uma vez por pressionamento: atirar, interagir, trocar_arma,
## mapa, oficina, bombear, pescar, astro, reparar, vela, usar.
signal acao(nome: StringName)

var leme_toque: float = 0.0          # -1 (bombordo) .. 1 (boreste)
var acelerador_toque: float = 0.0    # -0.4 (ré) .. 1 (toda força), "trava" no valor
var olhar_delta: Vector2 = Vector2.ZERO  # acumulado, a câmera consome e zera

var _leme_teclado: float = 0.0
var _acelerador_teclado: float = 0.0

const TECLAS_ACAO := {
	KEY_SPACE: &"atirar",
	KEY_E: &"interagir",
	KEY_Q: &"trocar_arma",
	KEY_M: &"mapa",
	KEY_C: &"oficina",
	KEY_B: &"bombear",
	KEY_F: &"pescar",
	KEY_N: &"astro",
	KEY_R: &"reparar",
	KEY_V: &"vela",
	KEY_G: &"usar",
}


func leme() -> float:
	return clampf(leme_toque + _leme_teclado, -1.0, 1.0)


func acelerador() -> float:
	return clampf(acelerador_toque + _acelerador_teclado, -0.4, 1.0)


func _process(delta: float) -> void:
	var alvo_leme := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		alvo_leme -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		alvo_leme += 1.0
	# O leme do teclado volta ao centro sozinho, como uma roda com mola.
	_leme_teclado = move_toward(_leme_teclado, alvo_leme, delta * 2.5)

	# No teclado o acelerador é uma alavanca: W/S movem, e ela fica onde parou.
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		_acelerador_teclado = minf(_acelerador_teclado + delta * 0.6, 1.0)
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		_acelerador_teclado = maxf(_acelerador_teclado - delta * 0.6, -0.4)


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if TECLAS_ACAO.has(tecla.physical_keycode):
		acao.emit(TECLAS_ACAO[tecla.physical_keycode])


func _unhandled_input(evento: InputEvent) -> void:
	# Olhar com o mouse (segurando o botão direito) para testes no PC.
	var mov := evento as InputEventMouseMotion
	if mov != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		olhar_delta += mov.relative


## A câmera chama isto uma vez por frame.
func consumir_olhar() -> Vector2:
	var valor := olhar_delta
	olhar_delta = Vector2.ZERO
	return valor
