class_name Melhorias
extends RefCounted
## Melhorias permanentes do barco. Os efeitos são lidos pelos outros sistemas
## com `Jogo.mod(&"nome")` (multiplicativo) e `Jogo.bonus(&"nome")` (aditivo).

const DADOS := {
	&"casco_reforcado": {
		"nome": "Casco reforçado",
		"descricao": "Chapas e cavernas extras: o casco sofre 35% menos dano.",
		"custo": {&"tabua": 8, &"prego": 20, &"sucata": 6},
		"efeitos": {&"dano_casco": 0.65},
	},
	&"motor_turbo": {
		"nome": "Motor turbo",
		"descricao": "+30% de potência, mas bebe 15% mais combustível.",
		"custo": {&"sucata": 14, &"circuito": 2, &"plastico": 2},
		"efeitos": {&"potencia_motor": 1.3, &"consumo_motor": 1.15},
	},
	&"motor_eficiente": {
		"nome": "Injeção eficiente",
		"descricao": "Consome 30% menos combustível.",
		"custo": {&"sucata": 8, &"circuito": 1},
		"efeitos": {&"consumo_motor": 0.7},
	},
	&"vela_grande": {
		"nome": "Vela maior",
		"descricao": "+35% de área de vela: mais velocidade sem gastar combustível.",
		"custo": {&"tecido": 10, &"corda": 6},
		"efeitos": {&"area_vela": 1.35},
	},
	&"quilha_profunda": {
		"nome": "Quilha profunda",
		"descricao": "O barco obedece melhor ao leme e derrapa menos.",
		"custo": {&"tabua": 6, &"sucata": 10},
		"efeitos": {&"manobra": 1.2},
	},
	&"tanque_extra": {
		"nome": "Tanque extra",
		"descricao": "+60 litros de capacidade de combustível.",
		"custo": {&"sucata": 8, &"plastico": 4},
		"bonus": {&"tanque": 60.0},
	},
	&"bomba_potente": {
		"nome": "Bomba de porão potente",
		"descricao": "Esvazia o porão com o dobro da vazão.",
		"custo": {&"sucata": 6, &"circuito": 1},
		"efeitos": {&"bomba": 2.0},
	},
	&"holofote": {
		"nome": "Holofote de proa",
		"descricao": "Ilumina o mar à frente durante a noite.",
		"custo": {&"sucata": 6, &"circuito": 2, &"plastico": 2},
	},
	&"coletor_chuva": {
		"nome": "Coletor de chuva",
		"descricao": "Junta água potável sozinho quando chove.",
		"custo": {&"plastico": 4, &"corda": 2},
	},
	&"sonar": {
		"nome": "Sonar",
		"descricao": "Mostra no HUD o que se move sob o barco.",
		"custo": {&"circuito": 3, &"sucata": 6},
	},
}


static func comprar(id: StringName) -> bool:
	if not DADOS.has(id) or Jogo.tem_melhoria(id):
		return false
	var custo: Dictionary = DADOS[id]["custo"]
	if not Inventario.consumir(custo):
		EventBus.mensagem.emit("Faltam materiais: " + Receitas.descrever(custo), 3.0)
		return false
	Jogo.melhorias[id] = true
	EventBus.melhoria_comprada.emit(id)
	EventBus.mensagem.emit("Melhoria instalada: %s" % DADOS[id]["nome"], 3.5)
	return true
