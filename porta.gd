extends Node3D

const INTERIOR := "res://interior.tscn"
enum {FECHADA, A_ABRIR, ABERTA, A_ENTRAR}
const CENTRO := Vector3(1.12, 1.6, 0) # centro da folha, a partir da dobradiça

var estado := FECHADA
var inchar := 0.0
var tempo := 0.0
var base_porta: Vector3
var aviso: Label
var escuro: ColorRect
var luz_negra: OmniLight3D
var fumo: GPUParticles3D

@onready var casa: Node3D = get_parent()
@onready var porta: Node3D = get_node("../Porta")
@onready var jogador: CharacterBody3D = get_tree().current_scene.get_node("CharacterBody3D")

func _ready():
	base_porta = porta.position
	var ecra := CanvasLayer.new()
	add_child(ecra)
	escuro = ColorRect.new()
	escuro.color = Color(0, 0, 0, 0)
	escuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecra.add_child(escuro)
	aviso = Label.new()
	aviso.set_anchors_preset(Control.PRESET_FULL_RECT)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aviso.add_theme_font_size_override("font_size", 30)
	aviso.add_theme_color_override("font_color", Color("ffd9a0"))
	ecra.add_child(aviso)
	# "luz negra": rouba a luz à volta da porta
	luz_negra = OmniLight3D.new()
	luz_negra.light_negative = true
	luz_negra.light_energy = 0.0
	luz_negra.omni_range = 4.5
	luz_negra.position = Vector3(0, 1.8, 7.8)
	add_child(luz_negra)
	criar_fumo()

func criar_fumo():
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.05
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 64, y - 64).length() / 64.0
			var a := clampf(1.0 - r, 0.0, 1.0) * clampf(0.8 + ruido.get_noise_2d(x, y) * 1.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ImageTexture.create_from_image(img)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 1.3)
	quad.material = mat

	var desvanece := Gradient.new()
	desvanece.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	desvanece.colors = PackedColorArray([Color(0.03, 0.028, 0.04, 0.0), Color(0.065, 0.06, 0.085, 0.8), Color(0.02, 0.018, 0.03, 0.0)])
	var rampa := GradientTexture1D.new()
	rampa.gradient = desvanece
	var cresce := Curve.new()
	cresce.add_point(Vector2(0, 0.45))
	cresce.add_point(Vector2(1, 1.0))
	var curva := CurveTexture.new()
	curva.curve = cresce

	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.0, 1.25, 0.1)
	m.direction = Vector3(0, 0.1, 1)
	m.spread = 35.0
	m.initial_velocity_min = 0.15
	m.initial_velocity_max = 0.6
	m.gravity = Vector3(0, -0.04, 0.03)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -15.0
	m.angular_velocity_max = 15.0
	m.scale_curve = curva
	m.color_ramp = rampa

	fumo = GPUParticles3D.new()
	fumo.amount = 130
	fumo.lifetime = 4.0
	fumo.process_material = m
	fumo.draw_pass_1 = quad
	fumo.position = Vector3(0, 1.55, 7.15)
	fumo.emitting = false
	add_child(fumo)

# posição do jogador vista a partir do observatório
func eu() -> Vector3:
	return casa.to_local(jogador.global_position)

func perto_da_porta() -> bool:
	var camara: Camera3D = jogador.get_node("Camera3D")
	var alvo := casa.to_global(Vector3(0, 1.6, 7.3))
	var para_la := alvo - camara.global_position
	return para_la.length() < 4.0 and para_la.normalized().dot(-camara.global_basis.z) > 0.6

func _unhandled_input(event):
	if estado == FECHADA and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E and perto_da_porta():
			abrir()

func abrir():
	estado = A_ABRIR
	fumo.emitting = true # começa a escapar pelas frestas
	fumo.amount_ratio = 0.3
	aviso.text = ""
	var t := create_tween()
	# 1) incha, cada vez com mais força
	t.tween_property(self, "inchar", 1.0, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 2) rebenta para fora
	t.tween_callback(estalar)

func estalar():
	inchar = 0.0
	porta.scale = Vector3.ONE
	porta.position = base_porta
	porta.rotation = Vector3.ZERO
	var t := create_tween().set_parallel()
	t.tween_property(porta, "rotation:y", deg_to_rad(-112.0), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(luz_negra, "light_energy", 2.5, 0.3)
	var camara: Camera3D = jogador.get_node("Camera3D")
	var abanao := create_tween()
	for i in 8:
		var forca := 0.07 * (1.0 - i / 8.0)
		abanao.tween_property(camara, "h_offset", forca if i % 2 else -forca, 0.04)
	abanao.tween_property(camara, "h_offset", 0.0, 0.04)
	estado = ABERTA
	fumo.amount_ratio = 1.0

func _process(delta):
	tempo += delta
	if estado == FECHADA:
		aviso.text = "[E]  Abrir" if perto_da_porta() else ""
	elif estado == A_ABRIR:
		var pulso := 0.6 + 0.4 * sin(tempo * (6.0 + inchar * 18.0))
		var s := Vector3(1.0 + 0.09 * inchar * pulso, 1.0 + 0.06 * inchar * pulso, 1.0 + 2.6 * inchar * pulso)
		porta.scale = s
		porta.position = base_porta - CENTRO * (s - Vector3.ONE)
		porta.rotation.z = sin(tempo * 47.0) * 0.012 * inchar
		luz_negra.light_energy = inchar * pulso
	elif estado == ABERTA:
		var p := eu()
		var na_porta := absf(p.x) < 1.1 and p.z < 9.4
		# o ecrã escurece à medida que entras no vazio
		escuro.color.a = clampf((9.4 - p.z) / 1.4, 0.0, 1.0) if na_porta else 0.0
		if na_porta and p.z < 8.05:
			entrar()

func entrar():
	estado = A_ENTRAR
	escuro.color.a = 1.0
	aviso.text = "Loading..."
	jogador.set_physics_process(false)
	jogador.set_process_unhandled_input(false)
	await get_tree().create_timer(1.8).timeout
	get_tree().change_scene_to_file(INTERIOR)
