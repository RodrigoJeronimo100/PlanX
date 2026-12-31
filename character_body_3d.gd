extends CharacterBody3D

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * 0.003)
		$Camera3D.rotate_x(-event.relative.y * 0.003)
		$Camera3D.rotation.x = clamp($Camera3D.rotation.x, -1.5, 1.5)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta):
	var dir = Input.get_vector("left", "right", "forward", "back")
	var mov = transform.basis * Vector3(dir.x, 0, dir.y)
	velocity.x = mov.x * 4
	velocity.z = mov.z * 4
	velocity += get_gravity() * delta
	move_and_slide()
	
