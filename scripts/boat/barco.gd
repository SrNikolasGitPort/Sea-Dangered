class_name Barco
extends RigidBody3D
## O barco do jogador: um corpo rígido flutuando sobre o campo de ondas.
##
## Cada "sonda" ao redor do casco pergunta ao `Mar` a altura da água no seu
## ponto; quanto mais submersa, mais empuxo ela aplica. A inclinação (caturro
## e balanço) nasce sozinha da diferença entre as sondas, sem animação fake.
## Vela, motor, leme, arrasto da quilha e vazamentos completam a simulação.

const MASSA_BASE := 3500.0
const GRAVIDADE := 9.81
const PROFUNDIDADE_REF := 0.8    # submersão (m) em que a sonda sustenta sua parcela do peso
const AMORTECIMENTO_VERTICAL := 4.0

## Pontos de flutuação, em coordenadas locais. A proa aponta para -Z.
const SONDAS: Array[Vector3] = [
	Vector3(0.0, -0.8, -3.6),
	Vector3(-1.1, -0.8, -2.2), Vector3(1.1, -0.8, -2.2),
	Vector3(-1.3, -0.8, 0.2), Vector3(1.3, -0.8, 0.2),
	Vector3(-1.2, -0.8, 2.6), Vector3(1.2, -0.8, 2.6),
	Vector3(0.0, -0.8, 3.9),
]
const POSICAO_HELICE := Vector3(0.0, -0.7, 3.9)
const POSICAO_MASTRO := Vector3(0.0, 4.0, -1.6)

# Ajustes de jogabilidade (mexa aqui para balancear).
const POTENCIA_MOTOR := 9000.0       # N
const FORCA_VELA := 60.0             # N por (m/s)² de vento aparente
const TORQUE_LEME := 9000.0          # N·m
const ARRASTO_LONGITUDINAL := 250.0
const ARRASTO_LATERAL := 1800.0      # a quilha quase impede o barco de derrapar
const CONSUMO_COMBUSTIVEL := 0.012   # L/s com o acelerador no máximo
const VAZAO_BOMBA := 7.0             # L/s
const LIMITE_AFUNDAR := 1800.0       # litros no porão

signal vela_rasgou
signal vela_consertada

var integridade: float = 100.0
var combustivel: float = 120.0
var agua_porao: float = 0.0
var abertura_vela: float = 0.8       # 0 = recolhida, 1 = toda aberta
var vela_ok: bool = true
var motor_ligado: bool = true
var bombeando: bool = false

var visual: Node3D
var _vela_pivo: Node3D
var _lanterna: OmniLight3D
var _holofote: SpotLight3D
var _afundou: bool = false
var _velocidade_anterior: Vector3 = Vector3.ZERO
var _fracao_submersa: float = 0.0
var _helice_na_agua: bool = false


func _ready() -> void:
	add_to_group("barco")
	add_to_group("desloca_origem")

	mass = MASSA_BASE
	can_sleep = false
	continuous_cd = true
	angular_damp = 1.4
	linear_damp = 0.05
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.35, 0.0)
	# Inércia à mão: o formato de caixa dá um balanço rápido demais.
	inertia = Vector3(26000.0, 20000.0, 9000.0)

	collision_layer = 1
	collision_mask = 2  # só colide com terra
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_colisao)

	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(2.8, 1.5, 8.4)
	forma.shape = caixa
	forma.position = Vector3(0.0, 0.0, 0.0)
	add_child(forma)

	visual = BarcoVisual.construir()
	add_child(visual)
	_vela_pivo = visual.get_node("VelaPivo")
	_lanterna = visual.get_node("Lanterna")
	_holofote = visual.get_node("Holofote")

	combustivel = 120.0 + Jogo.bonus(&"tanque")


func _physics_process(delta: float) -> void:
	if _afundou:
		return

	Mundo.verificar_origem(global_position)

	# Massa real = casco + carga + água acumulada no porão (1 L = 1 kg).
	mass = MASSA_BASE + Inventario.peso_total() + agua_porao

	_flutuar(delta)
	_aplicar_arrasto()
	_aplicar_leme()
	_aplicar_motor(delta)
	_aplicar_vela(delta)
	_atualizar_porao(delta)

	_velocidade_anterior = linear_velocity


func _process(delta: float) -> void:
	_atualizar_visual(delta)


# --- Física ----------------------------------------------------------------

func _flutuar(_delta: float) -> void:
	var submersas := 0
	var por_sonda := MASSA_BASE * GRAVIDADE / float(SONDAS.size())
	var massa_sonda := mass / float(SONDAS.size())
	_helice_na_agua = false

	for i in SONDAS.size():
		var pos := global_transform * SONDAS[i]
		var submersao := Mar.altura_em(pos) - pos.y
		if submersao <= 0.0:
			continue
		submersas += 1
		if i == SONDAS.size() - 1:
			_helice_na_agua = true

		var r := pos - global_position
		var v_ponto := linear_velocity + angular_velocity.cross(r)
		var fator := minf(submersao / PROFUNDIDADE_REF, 2.5)
		var empuxo := por_sonda * fator
		empuxo -= v_ponto.y * massa_sonda * AMORTECIMENTO_VERTICAL
		# A água só empurra, nunca puxa o barco para baixo.
		apply_force(Vector3.UP * maxf(empuxo, 0.0), r)

	_fracao_submersa = float(submersas) / float(SONDAS.size())


func _aplicar_arrasto() -> void:
	if _fracao_submersa <= 0.0:
		return
	var v_local := global_transform.basis.inverse() * linear_velocity
	var arrasto := Vector3(
		-signf(v_local.x) * ARRASTO_LATERAL * v_local.x * v_local.x - 300.0 * v_local.x,
		0.0,
		-signf(v_local.z) * ARRASTO_LONGITUDINAL * Jogo.mod(&"arrasto") * v_local.z * v_local.z - 80.0 * v_local.z
	)
	apply_central_force(global_transform.basis * arrasto * _fracao_submersa)


func _aplicar_leme() -> void:
	if _fracao_submersa < 0.4:
		return
	var vel_frente := velocidade_frente()
	var eficiencia := clampf(absf(vel_frente) / 3.5, 0.0, 1.2)
	var ac := Entradas.acelerador()
	if _motor_ativo() and absf(ac) > 0.05:
		# A hélice joga água sobre o leme, então ele responde mesmo parado.
		eficiencia = maxf(eficiencia, 0.35 + 0.4 * absf(ac))
	var sentido := 1.0 if vel_frente > -0.2 else -1.0
	# Rotação positiva em torno de +Y vira à esquerda; boreste (leme > 0) é o oposto.
	var torque := -Entradas.leme() * TORQUE_LEME * Jogo.mod(&"manobra") * eficiencia * sentido
	apply_torque(Vector3.UP * torque)


func _motor_ativo() -> bool:
	return motor_ligado and combustivel > 0.0 and _helice_na_agua


func _aplicar_motor(delta: float) -> void:
	var ac := Entradas.acelerador()
	if not _motor_ativo() or absf(ac) < 0.02:
		return
	var proa := _proa_horizontal()
	var empuxo := ac * POTENCIA_MOTOR * Jogo.mod(&"potencia_motor")
	apply_force(proa * empuxo, global_transform.basis * POSICAO_HELICE)
	combustivel = maxf(combustivel - absf(ac) * CONSUMO_COMBUSTIVEL * Jogo.mod(&"consumo_motor") * delta, 0.0)


func _aplicar_vela(delta: float) -> void:
	if not vela_ok or abertura_vela <= 0.01:
		return

	var proa := _proa_horizontal()
	var vento := Vector3(Clima.vento_dir.x, 0.0, Clima.vento_dir.y) * Clima.vento_vel
	var v_barco := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var aparente := vento - v_barco                    # vento relativo ao barco (para onde sopra)
	var vel_aparente := aparente.length()
	if vel_aparente < 0.5:
		return

	# Ângulo entre a proa e a direção DE ONDE o vento vem (0 = vento de frente).
	var origem_vento := -aparente / vel_aparente
	var angulo := acos(clampf(proa.dot(origem_vento), -1.0, 1.0))
	var eficiencia := _eficiencia_vela(angulo)

	var intensidade := FORCA_VELA * Jogo.mod(&"area_vela") * vel_aparente * vel_aparente * eficiencia * abertura_vela
	var pos_mastro := global_transform.basis * POSICAO_MASTRO
	apply_force(proa * intensidade, pos_mastro)

	# Componente lateral: inclina o barco (adernar) e empurra para sotavento.
	var lateral := aparente - proa * aparente.dot(proa)
	if lateral.length() > 0.01:
		apply_force(lateral.normalized() * intensidade * 0.55, pos_mastro)

	# Vento forte com a vela toda aberta rasga o pano.
	if vel_aparente > 22.0 and abertura_vela > 0.35:
		if randf() < 0.12 * delta * (vel_aparente - 22.0):
			vela_ok = false
			vela_rasgou.emit()
			EventBus.mensagem.emit("A vela rasgou com o vento! Precisa de tecido e corda para consertar.", 5.0)


## Curva de rendimento da vela x ângulo do vento (aproximação de uma polar real).
static func _eficiencia_vela(angulo: float) -> float:
	var graus := rad_to_deg(angulo)
	if graus < 35.0:
		return 0.0                                            # zona proibida
	if graus < 90.0:
		return smoothstep(35.0, 90.0, graus)                  # contravento -> través
	if graus < 135.0:
		return lerpf(1.0, 0.85, (graus - 90.0) / 45.0)        # largo
	return lerpf(0.85, 0.5, (graus - 135.0) / 45.0)           # em popa


func _atualizar_porao(delta: float) -> void:
	# Vazamento proporcional ao dano do casco.
	if integridade < 60.0:
		var fator := (1.0 - integridade / 60.0)
		agua_porao += pow(fator, 1.5) * 5.0 * delta
	# Mar grosso joga água por cima do convés.
	var embarque := maxf(Mar.estado_mar - 0.6, 0.0) * 0.5
	agua_porao += embarque * delta

	if bombeando and agua_porao > 0.0:
		agua_porao = maxf(agua_porao - VAZAO_BOMBA * Jogo.mod(&"bomba") * delta, 0.0)
		Sobrevivencia.gastar_energia(1.2 * delta)

	if agua_porao >= LIMITE_AFUNDAR and not _afundou:
		_afundou = true
		EventBus.barco_afundou.emit()


# --- Dano, reparo e impactos -----------------------------------------------

func receber_dano_casco(quantidade: float, causa: String) -> void:
	var dano := quantidade * Jogo.mod(&"dano_casco")
	integridade = maxf(integridade - dano, 0.0)
	EventBus.dano_casco.emit(dano, causa)


func reparar_casco() -> bool:
	if integridade >= 100.0:
		return false
	if not Inventario.consumir({&"tabua": 2, &"prego": 4}):
		EventBus.mensagem.emit("Faltam materiais: 2 tábuas e 4 pregos.", 3.0)
		return false
	integridade = minf(integridade + 20.0, 100.0)
	EventBus.casco_reparado.emit(20.0)
	return true


func consertar_vela() -> bool:
	if vela_ok:
		return false
	if not Inventario.consumir({&"tecido": 3, &"corda": 2}):
		EventBus.mensagem.emit("Faltam materiais: 3 tecidos e 2 cordas.", 3.0)
		return false
	vela_ok = true
	vela_consertada.emit()
	return true


## Impulso vindo de fora (monstros, ondas gigantes, redemoinhos).
func empurrar(impulso: Vector3, ponto_global: Vector3 = Vector3.INF) -> void:
	var ponto := global_position if ponto_global == Vector3.INF else ponto_global
	apply_impulse(impulso, ponto - global_position)


func _on_colisao(corpo: Node) -> void:
	if not corpo.is_in_group("terra"):
		return
	var impacto := _velocidade_anterior.length()
	if impacto > 2.0:
		receber_dano_casco((impacto - 2.0) * 6.0, "encalhou nas pedras")


# --- Consultas para HUD, câmera e outros sistemas --------------------------

func _proa_horizontal() -> Vector3:
	var proa := -global_transform.basis.z
	proa.y = 0.0
	return proa.normalized()


func velocidade_frente() -> float:
	return -global_transform.basis.z.dot(linear_velocity)


func velocidade_nos() -> float:
	return linear_velocity.length() * 1.944


## Rumo da bússola: 0 = norte, 90 = leste.
func rumo_graus() -> float:
	var p := -global_transform.basis.z
	return fposmod(rad_to_deg(atan2(p.x, -p.z)), 360.0)


func inclinacao_graus() -> float:
	return rad_to_deg(acos(clampf(global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)))


func alternar_vela() -> void:
	if abertura_vela < 0.2:
		abertura_vela = 0.5
	elif abertura_vela < 0.7:
		abertura_vela = 1.0
	else:
		abertura_vela = 0.0
	EventBus.mensagem.emit("Vela: %d%%" % int(abertura_vela * 100.0), 1.5)


# --- Visual ----------------------------------------------------------------

func _atualizar_visual(delta: float) -> void:
	if _vela_pivo == null:
		return

	# A retranca vai para sotavento e abre conforme o vento vem mais de popa.
	var vento := Vector3(Clima.vento_dir.x, 0.0, Clima.vento_dir.y) * Clima.vento_vel
	var aparente := vento - Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var visivel := vela_ok and abertura_vela > 0.05
	_vela_pivo.visible = visivel
	if visivel and aparente.length() > 0.3:
		var origem_vento := global_transform.basis.inverse() * (-aparente.normalized())
		# Ângulo entre a proa (-Z local) e a direção de onde o vento sopra.
		var angulo := acos(clampf(-origem_vento.z, -1.0, 1.0))
		var abertura := deg_to_rad(lerpf(8.0, 80.0, smoothstep(30.0, 180.0, rad_to_deg(angulo)))) * abertura_vela
		var alvo := -signf(origem_vento.x) * abertura
		_vela_pivo.rotation.y = lerp_angle(_vela_pivo.rotation.y, alvo, 1.0 - exp(-delta * 1.5))

	# Luzes automáticas ao escurecer.
	var escuro := 1.0 - Clima.luz_do_dia()
	_lanterna.light_energy = 0.9 * escuro
	_holofote.light_energy = (6.0 * escuro) if Jogo.tem_melhoria(&"holofote") else 0.0
