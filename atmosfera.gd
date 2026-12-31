extends Node3D

func _ready():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("140f24")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6a5a9a")
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("2a1f45")
	env.fog_density = 0.03
	var mundo = WorldEnvironment.new()
	mundo.environment = env
	add_child(mundo)

	var lua = DirectionalLight3D.new()
	lua.light_color = Color("9a8cff")
	lua.light_energy = 0.3
	lua.rotation_degrees = Vector3(-50, 30, 0)
	lua.shadow_enabled = true
	add_child(lua)

	var mat = StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = Color("ff9b4a")
	mat.emission_energy_multiplier = 4.0
	var esfera = SphereMesh.new()
	esfera.radius = 0.12
	esfera.height = 0.24
	esfera.material = mat

	for i in 4:
		var bola = MeshInstance3D.new()
		bola.mesh = esfera
		bola.position = Vector3(-1.5 if i % 2 == 0 else 1.5, 1.2, -2 - i * 3)
		add_child(bola)
		var luz = OmniLight3D.new()
		luz.light_color = Color("ff9b4a")
		luz.light_energy = 2.0
		luz.omni_range = 5.0
		bola.add_child(luz)
