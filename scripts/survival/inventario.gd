extends Node
## Inventário do jogador (id do item -> quantidade) e crafting.

var itens: Dictionary = {}


func _ready() -> void:
	reiniciar()


## Equipamento com o qual a viagem começa.
func reiniciar() -> void:
	itens.clear()
	adicionar(&"bussola", 1)
	adicionar(&"arpao", 1)
	adicionar(&"ponta_arpao", 4)
	adicionar(&"sinalizador", 2)
	adicionar(&"pistola_sinalizacao", 1)
	adicionar(&"agua_garrafa", 4)
	adicionar(&"enlatado", 3)
	adicionar(&"kit_medico", 1)
	adicionar(&"combustivel_galao", 1)
	adicionar(&"tabua", 2)
	adicionar(&"prego", 6)
	adicionar(&"corda", 1)
	adicionar(&"tecido", 1)


func quantidade(id: StringName) -> int:
	return int(itens.get(id, 0))


func tem(id: StringName, minimo: int = 1) -> bool:
	return quantidade(id) >= minimo


func adicionar(id: StringName, qtd: int = 1) -> void:
	if qtd <= 0:
		return
	itens[id] = quantidade(id) + qtd
	EventBus.inventario_mudou.emit()


## Remove a quantidade de um item; devolve false (sem mexer em nada) se faltar.
func remover(id: StringName, qtd: int = 1) -> bool:
	if quantidade(id) < qtd:
		return false
	itens[id] = quantidade(id) - qtd
	if itens[id] <= 0:
		itens.erase(id)
	EventBus.inventario_mudou.emit()
	return true


## Consome vários itens de uma vez, tudo ou nada.
func consumir(custo: Dictionary) -> bool:
	for id in custo:
		if quantidade(id) < int(custo[id]):
			return false
	for id in custo:
		remover(id, int(custo[id]))
	return true


func peso_total() -> float:
	var total := 0.0
	for id in itens:
		total += Itens.peso(id) * float(itens[id])
	return total


## Usa um consumível. Efeitos de sobrevivência vão para `Sobrevivencia`;
## combustível vai direto para o tanque do barco.
func usar(id: StringName) -> bool:
	var def: Dictionary = Itens.DADOS.get(id, {})
	if def.get("tipo", "") != "consumivel" or not tem(id):
		return false
	var efeitos: Dictionary = def.get("efeitos", {})

	if efeitos.has("combustivel"):
		var barco := get_tree().get_first_node_in_group("barco") as Barco
		if barco == null:
			return false
		var capacidade := 120.0 + Jogo.bonus(&"tanque")
		if barco.combustivel >= capacidade - 1.0:
			EventBus.mensagem.emit("O tanque já está cheio.", 2.0)
			return false
		barco.combustivel = minf(barco.combustivel + float(efeitos["combustivel"]), capacidade)

	remover(id)
	Sobrevivencia.aplicar_efeitos(efeitos)
	EventBus.mensagem.emit("Usou: %s" % Itens.nome(id), 1.5)
	return true


## Consumível mais útil para a necessidade pedida ("fome", "sede", "saude").
func melhor_para(atributo: String) -> StringName:
	var melhor: StringName = &""
	var maior := 0.0
	for id in itens:
		var efeitos: Dictionary = Itens.DADOS.get(id, {}).get("efeitos", {})
		var valor := float(efeitos.get(atributo, 0.0))
		if valor > maior and Itens.tipo(id) == "consumivel":
			maior = valor
			melhor = id
	return melhor


# --- Crafting --------------------------------------------------------------

func pode_fabricar(receita_id: StringName) -> bool:
	var r: Dictionary = Receitas.DADOS.get(receita_id, {})
	if r.is_empty():
		return false
	if bool(r.get("unico", false)):
		for id in r["resultado"]:
			if tem(id):
				return false
	for id in r["ingredientes"]:
		if quantidade(id) < int(r["ingredientes"][id]):
			return false
	return true


func fabricar(receita_id: StringName) -> bool:
	if not pode_fabricar(receita_id):
		return false
	var r: Dictionary = Receitas.DADOS[receita_id]
	consumir(r["ingredientes"])
	for id in r["resultado"]:
		adicionar(id, int(r["resultado"][id]))
	Sobrevivencia.gastar_energia(2.0)
	EventBus.mensagem.emit("Fabricado: %s" % r["nome"], 2.5)
	return true
