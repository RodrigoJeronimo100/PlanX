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
	var vel = 5.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.0
	velocity.x = mov.x * vel
	velocity.z = mov.z * vel
	velocity += get_gravity() * delta
	move_and_slide()
	
