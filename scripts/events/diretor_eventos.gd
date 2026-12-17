class_name DiretorEventos
extends Node
## Diretor de eventos marítimos ("AI director").
##
## Mantém uma TENSÃO entre 0 e 1. Ela sobe com a noite, a névoa, a distância
## da terra e o medo do jogador, e desce quando algo acontece ou quando o
## barco está perto de um lugar seguro. De tempos em tempos o diretor
## "rola os dados": quanto maior a tensão, maior a chance de um evento, e a
## escolha do evento depende do contexto (um leviatã só aparece longe da
## costa, de noite ou na neblina, por exemplo).
##
## Os primeiros minutos são protegidos para o jogador aprender os controles.

const TEMPO_PROTEGIDO := 300.0
const INTERVALO_DECISAO := 22.0
const MAX_MONSTROS := 2

var barco: Barco
var ilhas: IlhasMundo
var raiz_mundo: Node

var tensao: float = 0.0

var _relogio: float = 0.0
var _cooldowns: Dictionary = {}   # id -> segundos restantes


func _ready() -> void:
	add_to_group("diretor")
	Sobrevivencia.alucinacao_iniciada.connect(_iniciar.bind(&"alucinacao"))


func _process(delta: float) -> void:
	if barco == null or Jogo.estado != Jogo.Estado.JOGANDO:
		return

	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)

	var perto_de_terra := ilhas != null and ilhas.em_zona_segura(barco.global_position)
	var longe := 1.0 if (ilhas == null or ilhas.distancia_da_terra(barco.global_position) > 1500.0) else 0.0

	var subida := 0.004
	subida += 0.006 if Clima.eh_noite() else 0.0
	subida += Clima.nevoa * 0.006
	subida += longe * 0.004
	subida += Sobrevivencia.medo * 0.008
	if perto_de_terra:
		tensao = maxf(tensao - delta * 0.02, 0.0)
	else:
		tensao = minf(tensao + subida * delta, 1.0)
	EventBus.tensao_mudou.emit(tensao)

	_relogio += delta
	if _relogio >= INTERVALO_DECISAO:
		_relogio = 0.0
		_decidir(perto_de_terra)


func _decidir(perto_de_terra: bool) -> void:
	if Jogo.tempo_de_jogo < TEMPO_PROTEGIDO or perto_de_terra:
		return
	# Chance cresce de forma não linear com a tensão.
	var chance := pow(tensao, 1.4) * 0.85
	if randf() > chance:
		return

	var id := _escolher_evento()
	if id == &"":
		return
	_iniciar(id)
	tensao = maxf(tensao - 0.45, 0.0)


## Eventos candidatos com seu peso no contexto atual.
func _pesos() -> Dictionary:
	var noite := Clima.eh_noite()
	var longe_terra := 99999.0
	if ilhas != null:
		longe_terra = ilhas.distancia_da_terra(barco.global_position)
	var monstros := get_tree().get_nodes_in_group("monstros").size()
	var livre := monstros < MAX_MONSTROS

	return {
		&"nevoa_densa": 3.0 if Clima.nevoa < 0.4 else 0.0,
		&"tempestade_subita": 2.0 if Clima.tempestade < 0.3 else 0.0,
		&"calmaria_estranha": 2.5 if Clima.tempestade < 0.4 else 0.0,
		&"destrocos": 3.0,
		&"navio_fantasma": 1.4 if (noite or Clima.nevoa > 0.4) else 0.0,
		&"bioluminescencia": 2.0 if noite else 0.0,
		&"onda_gigante": 1.5 if Clima.estado_mar > 0.35 else 0.0,
		&"redemoinho": 1.0 if longe_terra > 1200.0 else 0.0,
		&"ataque_tubarao": 3.0 if livre else 0.0,
		&"ataque_lula": 1.6 if (livre and longe_terra > 800.0) else 0.0,
		&"sombra_abissal": 1.2 if (livre and longe_terra > 2500.0 and (noite or Clima.nevoa > 0.4)) else 0.0,
	}


func _escolher_evento() -> StringName:
	var pesos := _pesos()
	var total := 0.0
	for id in pesos:
		if _cooldowns.has(id):
			continue
		total += float(pesos[id])
	if total <= 0.0:
		return &""
	var sorteio := randf() * total
	for id in pesos:
		if _cooldowns.has(id):
			continue
		sorteio -= float(pesos[id])
		if sorteio <= 0.0:
			return id
	return &""


## Chamado de fora (ex.: pesca azarada) para forçar um ataque.
func provocar_ataque() -> void:
	if get_tree().get_nodes_in_group("monstros").size() < MAX_MONSTROS:
		_iniciar(&"ataque_tubarao" if randf() < 0.7 else &"ataque_lula")


func _iniciar(id: StringName) -> void:
	EventBus.evento_iniciado.emit(id)
	_cooldowns[id] = 120.0
	match id:
		&"nevoa_densa":
			Clima.sobrepor(&"nevoa", 0.95, 150.0)
			EventBus.mensagem.emit("Uma parede de neblina desce sobre o mar.", 4.0)
		&"tempestade_subita":
			Clima.sobrepor(&"tempestade", 0.95, 200.0)
			EventBus.mensagem.emit("O horizonte escureceu de repente. Vem tempestade.", 4.0)
		&"calmaria_estranha":
			_calmaria()
		&"destrocos":
			_destrocos()
		&"navio_fantasma":
			_navio_fantasma()
		&"bioluminescencia":
			Clima.sobrepor(&"bioluminescencia", 1.0, 160.0)
			EventBus.mensagem.emit("A água começa a brilhar sob o casco...", 4.0)
		&"onda_gigante":
			Mar.onda_extrema(1.3, 22.0)
			Sobrevivencia.susto(6.0)
			EventBus.mensagem.emit("O mar se ergue à frente. Segure firme!", 3.5)
		&"redemoinho":
			_redemoinho()
		&"ataque_tubarao":
			_spawnar(&"tubarao")
			EventBus.mensagem.emit("Uma barbatana corta a água atrás do barco.", 3.5)
		&"ataque_lula":
			_spawnar(&"lula")
			EventBus.mensagem.emit("Algo enorme se move sob o casco.", 3.5)
		&"sombra_abissal":
			_spawnar(&"leviata")
			Sobrevivencia.susto(10.0)
			EventBus.mensagem.emit("Uma sombra do tamanho de uma ilha passa por baixo de você.", 5.0)
		&"alucinacao":
			_alucinacao()
	get_tree().create_timer(30.0).timeout.connect(EventBus.evento_finalizado.emit.bind(id))


# --- Implementação dos eventos ---------------------------------------------

func _calmaria() -> void:
	Clima.sobrepor(&"estado_mar", 0.0, 70.0)
	Clima.sobrepor(&"tempestade", 0.0, 70.0)
	EventBus.mensagem.emit("O vento parou. O mar virou um espelho. Silêncio demais.", 5.0)
	Sobrevivencia.susto(4.0)
	# O silêncio é o aviso: pouco depois, algo vem.
	get_tree().create_timer(38.0).timeout.connect(_depois_da_calmaria)


func _depois_da_calmaria() -> void:
	if is_instance_valid(barco) and get_tree().get_nodes_in_group("monstros").size() < MAX_MONSTROS:
		_spawnar(&"tubarao" if randf() < 0.6 else &"lula")


func _destrocos() -> void:
	var d := _ponto_a_frente(110.0, 160.0, 40.0)
	var caixote := EntidadesEvento.Destroco.new()
	raiz_mundo.add_child(caixote)
	caixote.iniciar(barco, d)
	EventBus.mensagem.emit("Destroços flutuando à frente.", 3.0)


func _navio_fantasma() -> void:
	var lado := [-1.0, 1.0].pick_random() as float
	var pos := barco.global_position + barco.global_transform.basis.x * lado * 180.0
	var cruz := -barco.global_transform.basis.x * lado + Vector3(0.0, 0.0, 0.0)
	var navio := EntidadesEvento.NavioFantasma.new()
	raiz_mundo.add_child(navio)
	navio.iniciar(barco, pos, cruz)
	Clima.sobrepor(&"nevoa", 0.7, 120.0)
	EventBus.mensagem.emit("Um navio sem luzes surge na neblina.", 4.0)


func _redemoinho() -> void:
	var d := _ponto_a_frente(150.0, 220.0, 60.0)
	var r := EntidadesEvento.Redemoinho.new()
	raiz_mundo.add_child(r)
	r.iniciar(barco, d)
	EventBus.mensagem.emit("A água à frente gira, formando um redemoinho.", 4.0)


func _alucinacao() -> void:
	var m := EntidadesEvento.Miragem.new()
	raiz_mundo.add_child(m)
	m.iniciar(barco)
	Sobrevivencia.susto(3.0)
	EventBus.mensagem.emit("Você viu algo na água... não, não era nada.", 3.0)


func _spawnar(tipo: StringName) -> void:
	var angulo := randf() * TAU
	var distancia := randf_range(90.0, 130.0) if tipo != &"leviata" else randf_range(60.0, 90.0)
	var pos := barco.global_position + Vector3(cos(angulo), 0.0, sin(angulo)) * distancia
	var m := Monstro.new()
	raiz_mundo.add_child(m)
	m.iniciar(tipo, barco, pos)


## Ponto na frente do barco, com um desvio lateral aleatório.
func _ponto_a_frente(min_d: float, max_d: float, lateral: float) -> Vector3:
	var proa := -barco.global_transform.basis.z
	proa.y = 0.0
	var dir := proa.normalized()
	var lado := barco.global_transform.basis.x
	lado.y = 0.0
	return barco.global_position + dir * randf_range(min_d, max_d) + lado.normalized() * randf_range(-lateral, lateral)
