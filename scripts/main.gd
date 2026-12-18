extends Node3D
## Cena principal: monta o mundo, liga os sistemas entre si e encaminha as
## ações de entrada. Tudo é criado em código, então não há dependência de
## arquivos .tscn além desta cena vazia.
##
## Árvore resultante:
##   Main
##   ├─ Ceu (CeuAmbiente)          sol, lua, névoa, tonemapping
##   ├─ Mundo                      tudo que existe no mar (barco, ilhas, monstros...)
##   │   ├─ Barco
##   │   ├─ Ilhas (IlhasMundo)
##   │   └─ Diretor (DiretorEventos)
##   ├─ Oceano                     malha que acompanha o barco
##   ├─ Camera (CameraBarco)
##   ├─ Chuva
##   └─ Interface (CanvasLayer)    HUD, controles de toque e painéis

## Onde o barco nasce em relação à costa de Natal (a ilha fica na origem).
const POSICAO_INICIAL := Vector3(1000.0, 0.4, 150.0)

var barco: Barco
var armas: Armas
var ilhas: IlhasMundo
var camera_rig: CameraBarco


func _ready() -> void:
	_reiniciar_estado_global()

	var ceu := CeuAmbiente.new()
	ceu.name = "Ceu"
	add_child(ceu)

	var mundo := Node3D.new()
	mundo.name = "Mundo"
	add_child(mundo)

	barco = Barco.new()
	barco.name = "Barco"
	mundo.add_child(barco)
	barco.global_position = POSICAO_INICIAL
	barco.rotation.y = -PI * 0.5   # proa para leste, mar aberto

	ilhas = IlhasMundo.new()
	ilhas.name = "Ilhas"
	ilhas.alvo = barco
	mundo.add_child(ilhas)

	var diretor := DiretorEventos.new()
	diretor.name = "Diretor"
	diretor.barco = barco
	diretor.ilhas = ilhas
	diretor.raiz_mundo = mundo
	mundo.add_child(diretor)

	var oceano := Oceano.new()
	oceano.name = "Oceano"
	oceano.alvo = barco
	add_child(oceano)

	camera_rig = CameraBarco.new()
	camera_rig.name = "Camera"
	camera_rig.alvo = barco
	add_child(camera_rig)

	var chuva := Chuva.new()
	chuva.name = "Chuva"
	chuva.alvo = barco
	add_child(chuva)

	armas = Armas.new()
	armas.name = "Armas"
	armas.barco = barco
	armas.camera_rig = camera_rig
	add_child(armas)

	_montar_interface()
	Entradas.acao.connect(_on_acao)

	EventBus.mensagem.emit("Natal, Brasil. Lisboa fica a nordeste, do outro lado do Atlântico. Boa sorte.", 7.0)
	EventBus.mensagem.emit("Dica: abra a oficina para fabricar e melhorar o barco.", 7.0)


func _reiniciar_estado_global() -> void:
	# Autoloads sobrevivem ao reload da cena; o reinício completo é feito pelo HUD.
	Mundo.reiniciar()


func _montar_interface() -> void:
	var camada := CanvasLayer.new()
	camada.name = "Interface"
	add_child(camada)

	var hud := Hud.new()
	hud.name = "Hud"
	hud.barco = barco
	hud.armas = armas
	hud.ilhas = ilhas

	var controles := ControlesToque.new()
	controles.name = "Controles"

	var mapa := PainelMapa.new()
	mapa.name = "Mapa"
	mapa.barco = barco

	var oficina := PainelOficina.new()
	oficina.name = "Oficina"

	hud.controles = controles
	hud.painel_mapa = mapa
	hud.painel_oficina = oficina

	# A ordem importa: o que é adicionado depois fica por cima.
	camada.add_child(hud)
	camada.add_child(controles)
	camada.add_child(mapa)
	camada.add_child(oficina)


func _on_acao(nome: StringName) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	match nome:
		&"atirar":
			armas.atirar()
		&"trocar_arma":
			armas.trocar()
		&"interagir":
			ilhas.explorar()
		&"bombear":
			barco.bombeando = not barco.bombeando
			EventBus.mensagem.emit("Bomba do porão %s." % ("ligada" if barco.bombeando else "desligada"), 1.5)
		&"pescar":
			Sobrevivencia.iniciar_pesca()
		&"astro":
			EventBus.mensagem.emit(Navegacao.usar_sextante(), 5.0)
		&"reparar":
			if not barco.consertar_vela():
				barco.reparar_casco()
		&"vela":
			barco.alternar_vela()
		&"usar":
			Sobrevivencia.comer_ou_beber()
