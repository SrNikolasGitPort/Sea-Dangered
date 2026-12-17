extends Node
## Navegação: conversão entre o mundo do jogo e latitude/longitude reais,
## pontos de interesse da rota Brasil -> Europa e o sistema de posição estimada.
##
## Sem GPS a posição mostrada é uma ESTIMA ("navegação por estima"): o erro
## cresce com o tempo, como no mar de verdade. O sextante, usado ao meio-dia
## (sol) ou à noite (estrelas), reduz esse erro. O GPS o elimina.

const METROS_POR_GRAU := 111320.0
## Latitude de referência para achatar os meridianos (carta "plate carrée").
const LAT_REFERENCIA := 17.0

const INICIO := {"nome": "Natal, Brasil", "lat": -5.7945, "lon": -35.2110}
const DESTINO := {"nome": "Lisboa, Portugal", "lat": 38.7223, "lon": -9.1393}

## Pontos ao longo da rota. `raio` é o tamanho da ilha em metros de jogo.
## `seguro` = os monstros não chegam perto. `saque` = o que dá para coletar.
const PONTOS: Array[Dictionary] = [
	{"id": &"natal", "nome": "Costa de Natal", "lat": -5.7945, "lon": -35.2110, "raio": 700.0, "seguro": true, "semente": 11, "inicio": true},
	{"id": &"noronha", "nome": "Fernando de Noronha", "lat": -3.8547, "lon": -32.4240, "raio": 380.0, "seguro": true, "semente": 21},
	{"id": &"spsp", "nome": "Arquipélago de São Pedro e São Paulo", "lat": 0.9170, "lon": -29.3450, "raio": 120.0, "seguro": false, "semente": 31},
	{"id": &"saovicente", "nome": "São Vicente, Cabo Verde", "lat": 16.8800, "lon": -24.9900, "raio": 420.0, "seguro": true, "semente": 41},
	{"id": &"canarias", "nome": "Tenerife, Canárias", "lat": 28.2900, "lon": -16.6300, "raio": 520.0, "seguro": true, "semente": 51},
	{"id": &"madeira", "nome": "Ilha da Madeira", "lat": 32.7400, "lon": -16.9600, "raio": 460.0, "seguro": true, "semente": 61},
	{"id": &"lisboa", "nome": "Lisboa", "lat": 38.7223, "lon": -9.1393, "raio": 900.0, "seguro": true, "semente": 71, "destino": true},
]

## Erro acumulado da posição estimada (metros de jogo), só cresce sem GPS.
var erro_estima: Vector2 = Vector2.ZERO
var _tempo_desde_ajuste: float = 0.0
var _barco: Node3D


func _process(delta: float) -> void:
	if _barco == null or not is_instance_valid(_barco):
		_barco = get_tree().get_first_node_in_group("barco") as Node3D
		return

	if Inventario.tem(&"gps"):
		erro_estima = erro_estima.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.0))
		return

	# Passeio aleatório: a corrente e o leeway que a bússola não mostra.
	var vel := (_barco as RigidBody3D).linear_velocity.length() if _barco is RigidBody3D else 0.0
	var deriva := (0.04 + vel * 0.012) * delta * 60.0
	erro_estima += Vector2(randfn(0.0, 1.0), randfn(0.0, 1.0)) * deriva * delta * 6.0
	_tempo_desde_ajuste += delta


# --- Conversões ------------------------------------------------------------

## x = leste, z = sul; (0,0) é a partida.
func latlon_para_mundo(lat: float, lon: float) -> Vector2:
	var cos_ref := cos(deg_to_rad(LAT_REFERENCIA))
	var lat0: float = INICIO["lat"]
	var lon0: float = INICIO["lon"]
	var x: float = (lon - lon0) * METROS_POR_GRAU * cos_ref / Mundo.ESCALA_DISTANCIA
	var z: float = -(lat - lat0) * METROS_POR_GRAU / Mundo.ESCALA_DISTANCIA
	return Vector2(x, z)


func mundo_para_latlon(posicao: Vector2) -> Vector2:
	var cos_ref := cos(deg_to_rad(LAT_REFERENCIA))
	var lat0: float = INICIO["lat"]
	var lon0: float = INICIO["lon"]
	var lat: float = lat0 - posicao.y * Mundo.ESCALA_DISTANCIA / METROS_POR_GRAU
	var lon: float = lon0 + posicao.x * Mundo.ESCALA_DISTANCIA / (METROS_POR_GRAU * cos_ref)
	return Vector2(lat, lon)


func latitude_em(posicao: Vector2) -> float:
	return mundo_para_latlon(posicao).x


func posicao_ponto(ponto: Dictionary) -> Vector2:
	var lat: float = ponto["lat"]
	var lon: float = ponto["lon"]
	return latlon_para_mundo(lat, lon)


# --- Posição que o JOGADOR enxerga -----------------------------------------

func posicao_real() -> Vector2:
	if _barco == null:
		return Vector2.ZERO
	return Mundo.posicao_global(_barco.global_position)


func posicao_estimada() -> Vector2:
	return posicao_real() + erro_estima


func latlon_estimada() -> Vector2:
	return mundo_para_latlon(posicao_estimada())


func tem_instrumento_preciso() -> bool:
	return Inventario.tem(&"gps")


## Marcação (rumo da bússola, 0..360) e distância real em km até um ponto do mundo.
func rumo_e_distancia(de: Vector2, para: Vector2) -> Dictionary:
	var d := para - de
	var rumo := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)
	var km := d.length() * Mundo.ESCALA_DISTANCIA / 1000.0
	return {"rumo": rumo, "km": km}


func destino_mundo() -> Vector2:
	var lat: float = DESTINO["lat"]
	var lon: float = DESTINO["lon"]
	return latlon_para_mundo(lat, lon)


## Tira uma "visada" com o sextante. Só funciona com céu limpo e com sol alto
## (perto do meio-dia) ou à noite (estrelas). Devolve o texto para o HUD.
func usar_sextante() -> String:
	if not Inventario.tem(&"sextante"):
		return "Você precisa de um sextante (veja a oficina)."
	if Clima.nevoa > 0.5 or Clima.tempestade > 0.5:
		return "Céu fechado: impossível fazer a visada."
	var sol_alto := Clima.direcao_sol().y > 0.75
	var noite := Clima.eh_noite()
	if not sol_alto and not noite:
		return "Espere o sol a pino (perto do meio-dia) ou a noite estrelada."
	var antes := erro_estima.length()
	erro_estima *= 0.12
	_tempo_desde_ajuste = 0.0
	return "Visada feita. Erro da estima: %d m -> %d m." % [int(antes * Mundo.ESCALA_DISTANCIA), int(erro_estima.length() * Mundo.ESCALA_DISTANCIA)]
