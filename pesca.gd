extends Node3D
# a boia anda ao sabor da corrente e a linha acompanha

var tempo := 0.0
var base: Vector3
var malha := ImmediateMesh.new()

@onready var ponta: Node3D = $Ponta
@onready var boia: Node3D = $Boia
@onready var linha: MeshInstance3D = $Linha

func _ready():
	base = boia.position
	linha.mesh = malha

func _process(delta):
	tempo += delta
	# deriva lenta, com um puxão de vez em quando
	var puxao := pow(maxf(sin(tempo * 0.45), 0.0), 20.0)
	boia.position = base + Vector3(sin(tempo * 0.31) * 0.5 + sin(tempo * 0.83) * 0.12, sin(tempo * 2.1) * 0.025 - puxao * 0.08, cos(tempo * 0.23) * 0.4)
	malha.clear_surfaces()
	malha.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 17:
		var t := i / 16.0
		var p := ponta.position.lerp(boia.position + Vector3(0, 0.07, 0), t)
		p.y -= sin(t * PI) * (0.25 - puxao * 0.2)
		malha.surface_add_vertex(p)
	malha.surface_end()
