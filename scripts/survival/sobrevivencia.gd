extends Node
## Necessidades do jogador: fome, sede, energia, frio, saúde e sanidade.
##
## A sanidade é o coração do terror: noite, neblina, tempestade, monstros por
## perto e necessidades básicas no vermelho corroem a mente. Sanidade baixa
## alimenta o `medo`, que o diretor de eventos usa para decidir quando o mar
## "vem buscar" o jogador (e quando o próprio jogador começa a ver coisas).

signal alucinacao_iniciada

var fome: float = 100.0
var sede: float = 100.0
var energia: float = 100.0
var saude: float = 100.0
var sanidade: float = 100.0
var frio: float = 0.0     # 0 = confortável, 100 = hipotermia

## 0..1, usado pelo HUD (vinheta) e pelo diretor de eventos.
var medo: float = 0.0
## Os monstros escrevem aqui a cada frame o quanto estão perto (0..1).
var presenca_monstro: float = 0.0

var _chuva_acumulada: float = 0.0
var _pesca_restante: float = 0.0
var _morto: bool = false
var _tempo_alucinacao: float = 0.0


func _process(delta: float) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return

	_necessidades_basicas(delta)
	_sanidade_e_medo(delta)
	_saude(delta)
	_coleta_chuva(delta)
	_pesca(delta)

	presenca_monstro = 0.0  # quem estiver perto escreve de novo no próximo frame


func _necessidades_basicas(delta: float) -> void:
	fome = maxf(fome - 0.020 * delta, 0.0)
	sede = maxf(sede - 0.034 * delta, 0.0)
	energia = maxf(energia - 0.016 * delta, 0.0)

	# Frio: noite, chuva e tempestade esfriam; sol esquenta.
	var alvo_frio := 0.0
	alvo_frio += (1.0 - Clima.luz_do_dia()) * 35.0
	alvo_frio += Clima.chuva * 40.0 + Clima.tempestade * 20.0
	frio = lerpf(frio, clampf(alvo_frio, 0.0, 100.0), 1.0 - exp(-delta * 0.02))


func _sanidade_e_medo(delta: float) -> void:
	var variacao := 0.015  # recupera devagar quando tudo está calmo
	if Clima.eh_noite():
		variacao -= 0.03
	variacao -= Clima.nevoa * 0.05
	variacao -= Clima.tempestade * 0.06
	variacao -= presenca_monstro * 0.25
	if fome < 20.0 or sede < 20.0:
		variacao -= 0.03
	if energia < 15.0:
		variacao -= 0.03
	if Inventario.tem(&"radio") and Clima.luz_do_dia() < 0.5:
		variacao += 0.03  # música no escuro faz diferença
	sanidade = clampf(sanidade + variacao * delta, 0.0, 100.0)

	var medo_alvo := (1.0 - sanidade / 100.0) * 0.7 + presenca_monstro * 0.5
	medo_alvo += Clima.tempestade * 0.15 + Clima.nevoa * 0.1
	medo = lerpf(medo, clampf(medo_alvo, 0.0, 1.0), 1.0 - exp(-delta * 1.5))

	# Sanidade baixa: de vez em quando a mente prega peças.
	if sanidade < 40.0:
		_tempo_alucinacao -= delta
		if _tempo_alucinacao <= 0.0:
			_tempo_alucinacao = randf_range(20.0, 50.0) * (sanidade / 40.0 + 0.3)
			alucinacao_iniciada.emit()


func _saude(delta: float) -> void:
	var dano := 0.0
	var causa := ""
	if sede <= 0.0:
		dano += 0.35
		causa = "de sede"
	if fome <= 0.0:
		dano += 0.15
		causa = "de fome" if causa == "" else causa
	if frio > 85.0:
		dano += 0.2
		causa = "de frio" if causa == "" else causa
	if energia <= 0.0:
		dano += 0.1
		causa = "de exaustão" if causa == "" else causa
	if sanidade <= 0.0:
		dano += 0.15
		causa = "enlouquecido pelo mar" if causa == "" else causa

	if dano > 0.0:
		saude = maxf(saude - dano * delta, 0.0)
	elif fome > 50.0 and sede > 50.0 and energia > 30.0:
		saude = minf(saude + 0.05 * delta, 100.0)

	if saude <= 0.0 and not _morto:
		_morto = true
		EventBus.jogador_morreu.emit("morreu " + (causa if causa != "" else "no mar"))


# --- Ações do jogador ------------------------------------------------------

func gastar_energia(quantidade: float) -> void:
	energia = maxf(energia - quantidade, 0.0)


## Susto instantâneo (rajada de medo), usado por eventos e monstros.
func susto(valor: float) -> void:
	sanidade = maxf(sanidade - valor, 0.0)
	medo = minf(medo + valor * 0.02, 1.0)


func dano_direto(valor: float, causa: String) -> void:
	saude = maxf(saude - valor, 0.0)
	if saude <= 0.0 and not _morto:
		_morto = true
		EventBus.jogador_morreu.emit(causa)


func aplicar_efeitos(efeitos: Dictionary) -> void:
	fome = clampf(fome + float(efeitos.get("fome", 0.0)), 0.0, 100.0)
	sede = clampf(sede + float(efeitos.get("sede", 0.0)), 0.0, 100.0)
	energia = clampf(energia + float(efeitos.get("energia", 0.0)), 0.0, 100.0)
	saude = clampf(saude + float(efeitos.get("saude", 0.0)), 0.0, 100.0)
	sanidade = clampf(sanidade + float(efeitos.get("sanidade", 0.0)), 0.0, 100.0)


## Come/bebe/cura usando o melhor item disponível para a necessidade mais urgente.
func comer_ou_beber() -> void:
	var menor := minf(fome, minf(sede, saude))
	var atributo := "sede"
	if menor == fome:
		atributo = "fome"
	elif menor == saude:
		atributo = "saude"
	var item := Inventario.melhor_para(atributo)
	if item == &"" or not Inventario.usar(item):
		EventBus.mensagem.emit("Você não tem nada para isso.", 2.0)


# --- Coleta de chuva e pesca ---------------------------------------------------

func _coleta_chuva(delta: float) -> void:
	if Clima.chuva < 0.3:
		return
	var taxa := 0.0
	if Jogo.tem_melhoria(&"coletor_chuva"):
		taxa = 1.0 / 45.0     # uma garrafa a cada 45 s de chuva forte
	elif Inventario.tem(&"balde"):
		taxa = 1.0 / 120.0
	_chuva_acumulada += taxa * Clima.chuva * delta
	if _chuva_acumulada >= 1.0:
		_chuva_acumulada -= 1.0
		Inventario.adicionar(&"agua_garrafa", 1)
		EventBus.mensagem.emit("A chuva encheu uma garrafa de água.", 2.0)


func iniciar_pesca() -> void:
	if _pesca_restante > 0.0:
		return
	if not Inventario.tem(&"vara_pesca"):
		EventBus.mensagem.emit("Você precisa de uma vara de pesca (oficina).", 3.0)
		return
	var barco := get_tree().get_first_node_in_group("barco") as Barco
	if barco != null and barco.linear_velocity.length() > 3.0:
		EventBus.mensagem.emit("Reduza a velocidade para pescar.", 2.5)
		return
	_pesca_restante = randf_range(5.0, 11.0)
	EventBus.mensagem.emit("Você lançou a linha...", 2.0)


func _pesca(delta: float) -> void:
	if _pesca_restante <= 0.0:
		return
	_pesca_restante -= delta
	if _pesca_restante > 0.0:
		return

	gastar_energia(3.0)
	var sorte := randf()
	if sorte < 0.58:
		var qtd := randi_range(1, 2)
		Inventario.adicionar(&"peixe_cru", qtd)
		EventBus.mensagem.emit("Fisgou %d peixe(s)!" % qtd, 2.5)
	elif sorte < 0.78:
		var lixo := [&"sucata", &"plastico", &"tecido", &"corda"].pick_random() as StringName
		Inventario.adicionar(lixo, 1)
		EventBus.mensagem.emit("A linha trouxe: %s." % Itens.nome(lixo), 2.5)
	elif sorte < 0.9:
		EventBus.mensagem.emit("Nada mordeu.", 2.0)
	else:
		# Algo grande puxou a linha lá embaixo... e o mar percebeu.
		susto(8.0)
		EventBus.mensagem.emit("Algo ENORME puxou a linha e a cortou. A água ficou quieta demais.", 4.0)
		get_tree().call_group("diretor", "provocar_ataque")


func reiniciar() -> void:
	fome = 100.0
	sede = 100.0
	energia = 100.0
	saude = 100.0
	sanidade = 100.0
	frio = 0.0
	medo = 0.0
	presenca_monstro = 0.0
	_morto = false
	_pesca_restante = 0.0
