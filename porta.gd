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
	t.tween_property(porta, "rotation:y", deg_to_rad(-86.0), 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	# ressalto, sem passar para cima das pedras
	t.chain().tween_property(porta, "rotation:y", deg_to_rad(-76.0), 0.14)
	t.chain().tween_property(porta, "rotation:y", deg_to_rad(-86.0), 0.18)
	var camara: Camera3D = jogador.get_node("Camera3D")
	var abanao := create_tween()
	for i in 8:
		var forca := 0.07 * (1.0 - i / 8.0)
		abanao.tween_property(camara, "h_offset", forca if i % 2 else -forca, 0.04)
	abanao.tween_property(camara, "h_offset", 0.0, 0.04)
	estado = ABERTA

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
	elif estado == ABERTA:
		var p := eu()
		var na_porta := absf(p.x) < 1.1 and p.z < 9.4
		# o ecrã escurece à medida que entras no vazio
		escuro.color.a = clampf((8.75 - p.z) / 0.7, 0.0, 1.0) if na_porta else 0.0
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
