extends XROrigin3D

@export var move_speed: float = 2.5
@export var deadzone: float = 0.15
@onready var xr_camera: XRCamera3D = $XRCamera3D
@onready var left_ctrl: XRController3D = $LeftController

# ZMIANA (snap turn):
# Prawy kontroler steruje obrotem skokowym.
@onready var right_ctrl: XRController3D = $RightController
# Kąt jednego skoku obrotu (stopnie).
@export var snap_angle_deg: float = 45.0
# Wychylenie drążka (oś X), przy którym następuje obrót.
@export var snap_threshold: float = 0.6
# Drążek musi wrócić poniżej tej wartości (czyli zostać puszczony),
# zanim możliwy będzie kolejny obrót. To jest blokada ciągłego obrotu.
@export var snap_reset: float = 0.3
var _snap_ready := true

func _physics_process(delta: float) -> void:
  # ZMIANA (snap turn): najpierw ewentualny obrót, potem ruch.
  _handle_snap_turn()

  var dir := Vector3.ZERO

  # ZMIANA (wersja 5.2 z instrukcji, ruch tylko w poziomie):
  # Zerujemy składową pionową kierunków i normalizujemy je, więc kąt patrzenia
  # w górę lub w dół nie wpływa na ruch: zawsze idziemy po płaszczyźnie XZ.
  var fwd := -xr_camera.global_transform.basis.z
  fwd.y = 0.0
  fwd = fwd.normalized()
  var right := xr_camera.global_transform.basis.x
  right.y = 0.0
  right = right.normalized()

  var v: Vector2 = left_ctrl.get_vector2("thumbstick")
  if v.length() < deadzone:
    v = Vector2.ZERO

  # ZMIANA (kierunek drążka):
  # Było: dir += fwd * (-v.y) + right * (v.x)
  # Godot podaje drążek pchnięty do przodu jako y > 0, więc minus odwracał ruch.
  dir += fwd * (v.y) + right * (v.x)

  # Stała prędkość: kierunek jest normalizowany, więc prędkość nie zależy
  # od siły wychylenia ani od ruchu po skosie (brak przyspieszenia).
  if dir.length() > 0.0:
    global_translate(dir.normalized() * move_speed * delta)

# ZMIANA (snap turn):
# Obrót o snap_angle_deg po wychyleniu prawego drążka w lewo lub prawo.
# Po obrocie blokujemy kolejne, dopóki drążek nie wróci w okolice środka.
func _handle_snap_turn() -> void:
  var x: float = right_ctrl.get_vector2("thumbstick").x
  if _snap_ready:
    if absf(x) > snap_threshold:
      # Drążek w prawo (x > 0) -> obrót w prawo, czyli ujemny kąt wokół osi Y.
      var angle := deg_to_rad(-snap_angle_deg * signf(x))
      _rotate_around_camera(angle)
      _snap_ready = false
  elif absf(x) < snap_reset:
    _snap_ready = true

# ZMIANA (snap turn):
# Obraca całe XROrigin3D wokół pionowej osi przechodzącej przez kamerę (głowę),
# żeby gracz obracał się w miejscu i obraz się nie przesuwał.
# Obrót jest natychmiastowy, bez animacji.
func _rotate_around_camera(angle: float) -> void:
  var cam_pos := xr_camera.global_position
  var t := global_transform
  t.origin -= cam_pos
  t = t.rotated(Vector3.UP, angle)
  t.origin += cam_pos
  global_transform = t
