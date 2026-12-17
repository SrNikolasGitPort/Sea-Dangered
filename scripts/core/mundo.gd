extends Node
## Escala do mundo e origem flutuante.
##
## A travessia real Natal -> Lisboa tem ~5.700 km. Float de 32 bits perde
## precisão rápido longe da origem (a física e o shader do mar tremem), então:
##   1) o mundo é comprimido por ESCALA_DISTANCIA (1 m de jogo = 40 m reais);
##   2) quando o barco se afasta mais que LIMITE_ORIGEM do (0,0,0), todos os
##      nós do grupo "desloca_origem" voltam para perto da origem e a posição
##      "verdadeira" passa a ser guardada em `origem_x` / `origem_z`
##      (floats de 64 bits do GDScript, sem perda de precisão).

## Metros reais representados por 1 metro de jogo. Mexa aqui para deixar a
## viagem mais curta (valor maior) ou mais longa (valor menor).
const ESCALA_DISTANCIA := 40.0
const LIMITE_ORIGEM := 1200.0

var origem_x: float = 0.0
var origem_z: float = 0.0


## Posição "verdadeira" no mundo (x leste, z sul) a partir de uma posição local.
func posicao_global(local: Vector3) -> Vector2:
	return Vector2(origem_x + local.x, origem_z + local.z)


## Chamado pelo barco a cada frame de física. Se ele se afastou demais,
## desloca o mundo inteiro e avisa quem precisa saber.
func verificar_origem(posicao_barco: Vector3) -> void:
	var horizontal := Vector3(posicao_barco.x, 0.0, posicao_barco.z)
	if horizontal.length() < LIMITE_ORIGEM:
		return

	# Arredonda para múltiplos de 100 m, só para manter números "limpos".
	var deslocamento := Vector3(
		snappedf(horizontal.x, 100.0),
		0.0,
		snappedf(horizontal.z, 100.0)
	)
	origem_x += deslocamento.x
	origem_z += deslocamento.z

	for no in get_tree().get_nodes_in_group("desloca_origem"):
		if no is Node3D:
			(no as Node3D).global_position -= deslocamento

	EventBus.origem_deslocada.emit(deslocamento)


func reiniciar() -> void:
	origem_x = 0.0
	origem_z = 0.0
