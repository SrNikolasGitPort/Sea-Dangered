class_name Receitas
extends RefCounted
## Receitas de crafting. Cada uma consome `ingredientes` e entrega `resultado`.

const DADOS := {
	&"tabua": {"nome": "Serrar tábuas", "ingredientes": {&"madeira": 2}, "resultado": {&"tabua": 2}},
	&"prego": {"nome": "Forjar pregos", "ingredientes": {&"sucata": 1}, "resultado": {&"prego": 4}},
	&"corda": {"nome": "Trançar corda", "ingredientes": {&"tecido": 2}, "resultado": {&"corda": 1}},
	&"peixe_assado": {"nome": "Assar peixe", "ingredientes": {&"peixe_cru": 1, &"madeira": 1}, "resultado": {&"peixe_assado": 1}},
	&"vara_pesca": {"nome": "Vara de pesca", "ingredientes": {&"madeira": 1, &"corda": 1}, "resultado": {&"vara_pesca": 1}, "unico": true},
	&"balde": {"nome": "Balde", "ingredientes": {&"plastico": 2}, "resultado": {&"balde": 1}, "unico": true},
	&"sextante": {"nome": "Sextante", "ingredientes": {&"sucata": 6, &"plastico": 2, &"corda": 1}, "resultado": {&"sextante": 1}, "unico": true},
	&"radio": {"nome": "Rádio", "ingredientes": {&"circuito": 2, &"sucata": 3}, "resultado": {&"radio": 1}, "unico": true},
	&"gps": {"nome": "GPS", "ingredientes": {&"circuito": 4, &"plastico": 3, &"sucata": 4}, "resultado": {&"gps": 1}, "unico": true},
	&"ponta_arpao": {"nome": "Pontas de arpão", "ingredientes": {&"sucata": 2, &"prego": 1}, "resultado": {&"ponta_arpao": 2}},
	&"cartucho": {"nome": "Cartuchos", "ingredientes": {&"sucata": 2, &"plastico": 1}, "resultado": {&"cartucho": 2}},
	&"sinalizador": {"nome": "Sinalizadores", "ingredientes": {&"sucata": 2, &"tecido": 1}, "resultado": {&"sinalizador": 1}},
	&"espingarda": {"nome": "Espingarda", "ingredientes": {&"sucata": 10, &"tabua": 2, &"prego": 4}, "resultado": {&"espingarda": 1}, "unico": true},
	&"pistola_sinalizacao": {"nome": "Pistola de sinalização", "ingredientes": {&"sucata": 4, &"plastico": 1}, "resultado": {&"pistola_sinalizacao": 1}, "unico": true},
}


## Texto curto dos ingredientes, para a interface: "2x Madeira, 1x Corda".
static func descrever(ingredientes: Dictionary) -> String:
	var partes: PackedStringArray = []
	for id in ingredientes:
		partes.append("%dx %s" % [ingredientes[id], Itens.nome(id)])
	return ", ".join(partes)
