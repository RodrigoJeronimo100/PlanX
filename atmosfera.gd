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
	env.fog_density = 0.008
	var mundo = WorldEnvironment.new()
	mundo.environment = env
	add_child(mundo)

	var lua = DirectionalLight3D.new()
	lua.light_color = Color("9a8cff")
	lua.light_energy = 0.4
	lua.rotation_degrees = Vector3(-50, 30, 0)
	lua.shadow_enabled = true
	add_child(lua)
