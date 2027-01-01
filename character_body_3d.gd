extends CharacterBody3D

const ANDAR := 4.0
const CORRER := 5.4 # +35%
const ALTURA_OLHOS := 0.7

var passo := 0.0
var balanco := 0.0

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
	var vel = CORRER if Input.is_physical_key_pressed(KEY_SHIFT) else ANDAR
	# arranca e trava com um pouco de peso
	velocity.x = move_toward(velocity.x, mov.x * vel, 25.0 * delta)
	velocity.z = move_toward(velocity.z, mov.z * vel, 25.0 * delta)
	velocity += get_gravity() * delta
	move_and_slide()
	balancar(delta)
	# o campo de visão abre um pouco ao correr, para se sentir a velocidade
	var rapidez = Vector2(velocity.x, velocity.z).length()
	$Camera3D.fov = lerp($Camera3D.fov, 81.0 if rapidez > ANDAR + 0.3 else 75.0, delta * 6.0)

# balanço da cabeça ao ritmo dos passos
func balancar(delta):
	var rapidez = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	var a_andar = is_on_floor() and rapidez > 0.3
	balanco = move_toward(balanco, 1.0 if a_andar else 0.0, delta * 5.0)
	if a_andar:
		passo += delta * rapidez * 1.5
	$Camera3D.position.y = ALTURA_OLHOS + sin(passo * 2.0) * 0.045 * balanco
	$Camera3D.position.x = cos(passo) * 0.03 * balanco
