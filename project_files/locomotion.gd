extends XROrigin3D

@export var move_speed: float = 2.5
@export var deadzone: float = 0.15
@onready var xr_camera: XRCamera3D = $XRCamera3D
@onready var left_ctrl: XRController3D = $LeftController

func _physics_process(delta: float) -> void:
  var dir := Vector3.ZERO

  # ZMIANA (wersja 5.2 z instrukcji, ruch tylko w poziomie):
  # Było:
  #   var fwd := -xr_camera.global_transform.basis.z
  #   var right := xr_camera.global_transform.basis.x
  # Zerujemy składową pionową kierunków i normalizujemy je, więc kąt patrzenia
  # w górę lub w dół nie wpływa na ruch: zawsze idziemy po płaszczyźnie.
  var fwd := -xr_camera.global_transform.basis.z
  fwd.y = 0.0
  fwd = fwd.normalized()
  var right := xr_camera.global_transform.basis.x
  right.y = 0.0
  right = right.normalized()

  var v: Vector2 = left_ctrl.get_vector2("thumbstick")
  if v.length() < deadzone:
    v = Vector2.ZERO

  dir += fwd * (-v.y) + right * (v.x)

  if dir.length() > 0.0:
    global_translate(dir.normalized() * move_speed * delta)
