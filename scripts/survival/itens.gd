class_name Itens
extends RefCounted
## Catálogo de itens do jogo. Dados puros: quem decide o que acontece ao usar
## um item é o `Inventario`.
##
## tipo: consumivel | material | ferramenta | arma | municao
## efeitos (consumíveis): sede, fome, saude, energia, sanidade (somados aos
##   atributos do jogador) e combustivel (litros no tanque do barco).

const DADOS := {
	# --- Consumíveis ---
	&"agua_garrafa": {"nome": "Garrafa de água", "tipo": "consumivel", "peso": 0.6, "efeitos": {"sede": 40.0}},
	&"peixe_cru": {"nome": "Peixe cru", "tipo": "consumivel", "peso": 0.4, "efeitos": {"fome": 14.0, "saude": -2.0}},
	&"peixe_assado": {"nome": "Peixe assado", "tipo": "consumivel", "peso": 0.35, "efeitos": {"fome": 34.0, "sanidade": 2.0}},
	&"enlatado": {"nome": "Comida enlatada", "tipo": "consumivel", "peso": 0.5, "efeitos": {"fome": 42.0}},
	&"chocolate": {"nome": "Chocolate", "tipo": "consumivel", "peso": 0.1, "efeitos": {"fome": 10.0, "energia": 12.0, "sanidade": 8.0}},
	&"kit_medico": {"nome": "Kit médico", "tipo": "consumivel", "peso": 0.8, "efeitos": {"saude": 45.0, "sanidade": 4.0}},
	&"combustivel_galao": {"nome": "Galão de combustível", "tipo": "consumivel", "peso": 18.0, "efeitos": {"combustivel": 20.0}},

	# --- Materiais ---
	&"madeira": {"nome": "Madeira", "tipo": "material", "peso": 2.0},
	&"tabua": {"nome": "Tábua", "tipo": "material", "peso": 1.5},
	&"prego": {"nome": "Prego", "tipo": "material", "peso": 0.02},
	&"corda": {"nome": "Corda", "tipo": "material", "peso": 0.4},
	&"tecido": {"nome": "Tecido", "tipo": "material", "peso": 0.3},
	&"sucata": {"nome": "Sucata metálica", "tipo": "material", "peso": 1.0},
	&"plastico": {"nome": "Plástico", "tipo": "material", "peso": 0.3},
	&"circuito": {"nome": "Circuito eletrônico", "tipo": "material", "peso": 0.1},

	# --- Ferramentas (ficam no inventário; basta ter) ---
	&"bussola": {"nome": "Bússola", "tipo": "ferramenta", "peso": 0.2},
	&"vara_pesca": {"nome": "Vara de pesca", "tipo": "ferramenta", "peso": 0.8},
	&"balde": {"nome": "Balde", "tipo": "ferramenta", "peso": 0.5},
	&"sextante": {"nome": "Sextante", "tipo": "ferramenta", "peso": 1.0},
	&"gps": {"nome": "GPS", "tipo": "ferramenta", "peso": 0.3},
	&"radio": {"nome": "Rádio", "tipo": "ferramenta", "peso": 0.6},

	# --- Armas e munição ---
	&"arpao": {"nome": "Arpão", "tipo": "arma", "peso": 3.0},
	&"espingarda": {"nome": "Espingarda", "tipo": "arma", "peso": 3.5},
	&"pistola_sinalizacao": {"nome": "Pistola de sinalização", "tipo": "arma", "peso": 0.8},
	&"ponta_arpao": {"nome": "Ponta de arpão", "tipo": "municao", "peso": 0.4},
	&"cartucho": {"nome": "Cartucho", "tipo": "municao", "peso": 0.06},
	&"sinalizador": {"nome": "Sinalizador", "tipo": "municao", "peso": 0.15},
}


static func nome(id: StringName) -> String:
	return DADOS.get(id, {}).get("nome", String(id))


static func peso(id: StringName) -> float:
	return float(DADOS.get(id, {}).get("peso", 0.5))


static func tipo(id: StringName) -> String:
	return DADOS.get(id, {}).get("tipo", "material")
