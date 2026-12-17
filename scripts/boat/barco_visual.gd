class_name BarcoVisual
extends RefCounted
## Monta o modelo do barco em código (casco, convés, cabine, mastro, vela e luzes).
## É um modelo provisório: quando houver um .glb de verdade, basta trocar
## `construir()` por um `load("res://assets/barco.glb").instantiate()` mantendo
## os mesmos nós (VelaPivo, Holofote, Lanterna).

const COMPRIMENTO := 9.0     # proa em -Z, popa em +Z
const BOCA := 1.5            # meia-boca (largura / 2)
const ESTACOES := 14


static func construir() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Visual"

	raiz.add_child(_malha("Casco", _casco(), _mat(Color(0.86, 0.87, 0.84), 0.45)))
	raiz.add_child(_malha("Convés", _conves(), _mat(Color(0.42, 0.29, 0.18), 0.85)))

	# Cabine com janelas escuras.
	var cabine := _caixa(Vector3(1.9, 0.95, 2.7), _mat(Color(0.92, 0.92, 0.9), 0.5))
	cabine.name = "Cabine"
	cabine.position = Vector3(0.0, 1.32, 1.1)
	raiz.add_child(cabine)

	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.02, 0.04, 0.06)
	vidro.roughness = 0.1
	vidro.metallic = 0.6
	for lado in [-1.0, 1.0]:
		var janela := _caixa(Vector3(0.05, 0.38, 1.6), vidro)
		janela.position = Vector3(lado * 0.96, 1.42, 1.1)
		raiz.add_child(janela)

	# Mastro, retranca e vela.
	var mastro := MeshInstance3D.new()
	mastro.name = "Mastro"
	var cil := CylinderMesh.new()
	cil.top_radius = 0.045
	cil.bottom_radius = 0.07
	cil.height = 8.4
	mastro.mesh = cil
	mastro.material_override = _mat(Color(0.7, 0.7, 0.72), 0.3, 0.8)
	mastro.position = Vector3(0.0, 4.9, -1.6)
	raiz.add_child(mastro)

	var pivo := Node3D.new()
	pivo.name = "VelaPivo"
	pivo.position = Vector3(0.0, 1.2, -1.6)
	raiz.add_child(pivo)

	var retranca := MeshInstance3D.new()
	var cil2 := CylinderMesh.new()
	cil2.top_radius = 0.04
	cil2.bottom_radius = 0.04
	cil2.height = 4.2
	retranca.mesh = cil2
	retranca.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	retranca.position = Vector3(0.0, 0.2, 2.1)
	retranca.material_override = mastro.material_override
	pivo.add_child(retranca)

	var vela := MeshInstance3D.new()
	vela.name = "Vela"
	vela.mesh = _vela_mesh()
	var mat_vela := _mat(Color(0.93, 0.9, 0.82), 0.95)
	mat_vela.cull_mode = BaseMaterial3D.CULL_DISABLED
	vela.material_override = mat_vela
	pivo.add_child(vela)

	# Luzes de navegação e lanterna do convés.
	raiz.add_child(_luz_nav(Vector3(-1.2, 0.95, -2.8), Color(1.0, 0.1, 0.08)))
	raiz.add_child(_luz_nav(Vector3(1.2, 0.95, -2.8), Color(0.1, 1.0, 0.2)))

	var lanterna := OmniLight3D.new()
	lanterna.name = "Lanterna"
	lanterna.position = Vector3(0.0, 2.3, 1.4)
	lanterna.light_color = Color(1.0, 0.78, 0.5)
	lanterna.omni_range = 11.0
	lanterna.light_energy = 0.0
	raiz.add_child(lanterna)

	var holofote := SpotLight3D.new()
	holofote.name = "Holofote"
	holofote.position = Vector3(0.0, 1.5, -3.5)
	holofote.spot_range = 90.0
	holofote.spot_angle = 22.0
	holofote.spot_attenuation = 0.6
	holofote.light_energy = 0.0
	holofote.light_color = Color(0.95, 0.97, 1.0)
	holofote.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	raiz.add_child(holofote)

	return raiz


# --- Geometria -------------------------------------------------------------

static func _meia_boca(u: float) -> float:
	# u = 0 na proa, 1 na popa.
	if u < 0.45:
		return BOCA * pow(u / 0.45, 0.8)
	return BOCA * (1.0 - 0.12 * (u - 0.45) / 0.55)


static func _calado(u: float) -> float:
	return lerpf(0.35, 0.98, smoothstep(0.0, 0.5, u)) * lerpf(1.0, 0.7, smoothstep(0.7, 1.0, u))


static func _altura_conves(u: float) -> float:
	return lerpf(1.0, 0.8, u)  # a proa é mais alta (tosamento)


static func _secao(u: float) -> Array[Vector3]:
	var z := lerpf(-COMPRIMENTO * 0.5, COMPRIMENTO * 0.5, u)
	var b := _meia_boca(u)
	var yd := _altura_conves(u)
	var yk := -_calado(u)
	var yq := yk * 0.55
	return [
		Vector3(-b, yd, z),
		Vector3(-b * 0.86, yq, z),
		Vector3(0.0, yk, z),
		Vector3(b * 0.86, yq, z),
		Vector3(b, yd, z),
	]


static func _casco() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ESTACOES:
		var a := _secao(float(i) / float(ESTACOES))
		var b := _secao(float(i + 1) / float(ESTACOES))
		for j in 4:
			_quad(st, a[j], a[j + 1], b[j], b[j + 1])
	# Espelho de popa (fecha o casco atrás).
	var popa := _secao(1.0)
	for j in 4:
		_tri(st, popa[j], popa[j + 1], popa[2], Vector3(0.0, 0.0, 1.0))
	st.generate_normals()
	return st.commit()


static func _conves() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ESTACOES:
		var a := _secao(float(i) / float(ESTACOES))
		var b := _secao(float(i + 1) / float(ESTACOES))
		var topo := Vector3(0.0, 0.03, 0.0)
		_quad_dir(st, a[0] + topo, a[4] + topo, b[0] + topo, b[4] + topo, Vector3.UP)
	st.generate_normals()
	return st.commit()


## Quadrilátero p0-p1 (estação A), p2-p3 (estação B), voltado para fora do casco.
static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	var centro := (p0 + p1 + p2 + p3) * 0.25
	var fora := Vector3(centro.x, centro.y + 0.25, 0.0)
	if fora.length() < 0.01:
		fora = Vector3.DOWN
	_tri(st, p0, p1, p2, fora)
	_tri(st, p1, p3, p2, fora)


static func _quad_dir(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, fora: Vector3) -> void:
	_tri(st, p0, p1, p2, fora)
	_tri(st, p1, p3, p2, fora)


## Adiciona um triângulo garantindo que a face "da frente" (sentido horário
## no Godot) aponte para `fora`.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, fora: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		return  # triângulo degenerado (na proa a boca vale zero)
	if normal.dot(fora) < 0.0:
		var tmp := b
		b = c
		c = tmp
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _vela_mesh() -> ArrayMesh:
	# Triângulo: base do mastro, topo do mastro e ponta da retranca. Dois lados.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0.0, 0.2, 0.0)
	var b := Vector3(0.0, 7.4, 0.0)
	var c := Vector3(0.0, 0.2, 4.1)
	# Um pouco de barriga na vela para pegar luz.
	var meio := (a + b + c) / 3.0 + Vector3(0.18, 0.0, 0.0)
	_tri(st, a, b, meio, Vector3.RIGHT)
	_tri(st, b, c, meio, Vector3.RIGHT)
	_tri(st, c, a, meio, Vector3.RIGHT)
	st.generate_normals()
	return st.commit()


# --- Pequenos auxiliares ---------------------------------------------------

static func _mat(cor: Color, rugosidade: float, metalico: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugosidade
	m.metallic = metalico
	return m


static func _malha(nome: String, malha: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = malha
	mi.material_override = material
	return mi


static func _caixa(tamanho: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	mi.mesh = caixa
	mi.material_override = material
	return mi


static func _luz_nav(posicao: Vector3, cor: Color) -> Node3D:
	var luz := OmniLight3D.new()
	luz.position = posicao
	luz.light_color = cor
	luz.omni_range = 6.0
	luz.light_energy = 0.8
	return luz
