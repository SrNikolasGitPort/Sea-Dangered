class_name Chuva
extends GPUParticles3D
## Chuva que acompanha a câmera. A quantidade visível acompanha `Clima.chuva`.

var alvo: Node3D


func _ready() -> void:
	amount = 1800
	lifetime = 1.1
	visibility_aabb = AABB(Vector3(-30.0, -20.0, -30.0), Vector3(60.0, 40.0, 60.0))
	local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(22.0, 0.5, 22.0)
	proc.direction = Vector3(0.12, -1.0, 0.05)
	proc.spread = 2.0
	proc.initial_velocity_min = 24.0
	proc.initial_velocity_max = 30.0
	proc.gravity = Vector3(0.0, -9.0, 0.0)
	process_material = proc

	# Cada gota é um tracinho fino.
	var gota := QuadMesh.new()
	gota.size = Vector2(0.015, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 0.95, 0.35)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	gota.material = mat
	draw_pass_1 = gota
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = false


func _process(_delta: float) -> void:
	if alvo != null:
		global_position = alvo.global_position + Vector3(0.0, 14.0, 0.0)
	amount_ratio = clampf(Clima.chuva, 0.0, 1.0)
	emitting = Clima.chuva > 0.05
