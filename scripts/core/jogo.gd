extends Node
## Estado geral da partida e modificadores vindos das melhorias.

enum Estado { MENU, JOGANDO, PAUSADO, FIM }

var estado: Estado = Estado.JOGANDO
var tempo_de_jogo: float = 0.0
var motivo_fim: String = ""

## Melhorias compradas: id -> true. Os efeitos são multiplicadores/aditivos
## lidos pelos outros sistemas através de `mod()`.
var melhorias: Dictionary = {}


func _ready() -> void:
	EventBus.jogador_morreu.connect(_on_jogador_morreu)
	EventBus.barco_afundou.connect(_on_barco_afundou)
	EventBus.chegou_ao_destino.connect(_on_chegou)


func _process(delta: float) -> void:
	if estado == Estado.JOGANDO:
		tempo_de_jogo += delta


## Valor acumulado de um modificador. Multiplicativo: começa em 1.0 e cada
## melhoria comprada multiplica o resultado.
func mod(nome: StringName) -> float:
	var total := 1.0
	for id in melhorias:
		var def: Dictionary = Melhorias.DADOS.get(id, {})
		var efeitos: Dictionary = def.get("efeitos", {})
		if efeitos.has(nome):
			total *= float(efeitos[nome])
	return total


## Valor aditivo (ex.: litros extras de tanque).
func bonus(nome: StringName) -> float:
	var total := 0.0
	for id in melhorias:
		var def: Dictionary = Melhorias.DADOS.get(id, {})
		var extras: Dictionary = def.get("bonus", {})
		if extras.has(nome):
			total += float(extras[nome])
	return total


func tem_melhoria(id: StringName) -> bool:
	return melhorias.has(id)


func _on_jogador_morreu(causa: String) -> void:
	_encerrar("Você morreu: " + causa)


func _on_barco_afundou() -> void:
	_encerrar("O barco afundou. O mar levou tudo.")


func _on_chegou() -> void:
	_encerrar("Você chegou a Lisboa. Está vivo. Conseguiu.")


func _encerrar(motivo: String) -> void:
	if estado == Estado.FIM:
		return
	estado = Estado.FIM
	motivo_fim = motivo


## Zera tudo para uma nova partida.
func reiniciar() -> void:
	estado = Estado.JOGANDO
	tempo_de_jogo = 0.0
	motivo_fim = ""
	melhorias.clear()
