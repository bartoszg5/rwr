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

# ZMIANA (kolizje):
# "Ciało" gracza do sprawdzania kolizji: kapsuła ustawiona pod głową (kamerą).
# Zaczyna się na wysokości step_height nad stopami, więc niskie progi jej nie blokują,
# i kończy na wysokości body_top.
@export var player_radius: float = 0.25
@export var step_height: float = 0.35
@export var body_top: float = 1.8
var _body_shape := CapsuleShape3D.new()

# ZMIANA (winietowanie):
# Maska przed kamerą (MeshInstance3D z shaderem vignette.gdshader).
@onready var vignette: MeshInstance3D = $XRCamera3D/Vignette
# Jak szybko winietowanie narasta i zanika (jednostek intensywności na sekundę).
@export var vignette_speed: float = 4.0
var _vignette_amount := 0.0
var _vignette_material: ShaderMaterial

func _ready() -> void:
  # ZMIANA (kolizje): przygotowanie kształtu kapsuły.
  _body_shape.radius = player_radius
  _body_shape.height = body_top - step_height
  # ZMIANA (winietowanie): materiał shadera, do którego przekazujemy intensywność.
  _vignette_material = vignette.get_surface_override_material(0) as ShaderMaterial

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

  # ZMIANA (winietowanie):
  # Intensywność zależy od siły wychylenia drążka: 0 na granicy martwej strefy,
  # 1 przy pełnym wychyleniu. Zmienia się płynnie (move_toward), bez skoków.
  _update_vignette(v, delta)

  # ZMIANA (kierunek drążka):
  # Było: dir += fwd * (-v.y) + right * (v.x)
  # Godot podaje drążek pchnięty do przodu jako y > 0, więc minus odwracał ruch.
  dir += fwd * (v.y) + right * (v.x)

  # Stała prędkość: kierunek jest normalizowany, więc prędkość nie zależy
  # od siły wychylenia ani od ruchu po skosie (brak przyspieszenia).
  if dir.length() > 0.0:
    # ZMIANA (kolizje + podłoże):
    # Było: global_translate(dir.normalized() * move_speed * delta)
    # Teraz ruch omija przeszkody, a wysokość dopasowuje się do podłoża.
    var motion := dir.normalized() * move_speed * delta
    var previous := global_position
    _move_with_collision(motion)
    if not _snap_to_ground():
      # ZMIANA (podłoże): pod nami nic nie ma (krawędź świata) -> cofamy krok.
      global_position = previous

# ZMIANA (winietowanie):
# Przelicza wychylenie drążka na intensywność winietowania i przekazuje ją do shadera.
func _update_vignette(v: Vector2, delta: float) -> void:
  var target := 0.0
  if v != Vector2.ZERO:
    target = clampf((v.length() - deadzone) / (1.0 - deadzone), 0.0, 1.0)
  _vignette_amount = move_toward(_vignette_amount, target, vignette_speed * delta)
  if _vignette_material:
    _vignette_material.set_shader_parameter("intensity", _vignette_amount)

# ZMIANA (kolizje):
# Pozycja "stóp" gracza: pod głową (kamerą), na wysokości XROrigin3D.
# Liczymy od kamery, bo gracz w goglach może fizycznie odejść od środka XROrigin3D.
func _feet_position() -> Vector3:
  var c := xr_camera.global_position
  return Vector3(c.x, global_position.y, c.z)

# ZMIANA (kolizje):
# Parametry zapytania fizyki dla kapsuły gracza ustawionej nad podanymi stopami.
func _body_params(feet: Vector3) -> PhysicsShapeQueryParameters3D:
  var p := PhysicsShapeQueryParameters3D.new()
  p.shape = _body_shape
  var center := feet + Vector3(0.0, step_height + _body_shape.height * 0.5, 0.0)
  p.transform = Transform3D(Basis(), center)
  return p

# ZMIANA (kolizje):
# Sprawdza, czy kapsuła może przesunąć się o "motion" bez zderzenia.
# Jeśli gracz już jest w środku obiektu (np. fizycznie wszedł w niego głową),
# pozwalamy na ruch, żeby mógł z niego wyjść.
func _can_move(motion: Vector3) -> bool:
  var space := get_world_3d().direct_space_state
  var p := _body_params(_feet_position())
  if not space.intersect_shape(p, 1).is_empty():
    return true
  p.motion = motion
  var result := space.cast_motion(p)
  return result[0] >= 1.0

# ZMIANA (kolizje):
# Ruch z "ślizganiem" wzdłuż ścian: jeśli pełny ruch jest zablokowany,
# próbujemy osobno składowej X i Z.
func _move_with_collision(motion: Vector3) -> void:
  if _can_move(motion):
    global_position += motion
    return
  var mx := Vector3(motion.x, 0.0, 0.0)
  if _can_move(mx):
    global_position += mx
  var mz := Vector3(0.0, 0.0, motion.z)
  if _can_move(mz):
    global_position += mz

# ZMIANA (podłoże):
# Promień w dół spod głowy. Startuje na wysokości step_height nad stopami,
# więc pozwala wejść na niskie progi, a schodząc z obiektu ląduje się
# natychmiast na tym, co jest pod spodem (bez animacji spadania, dla komfortu).
# Zwraca false, jeśli pod graczem nie ma żadnego podłoża.
func _snap_to_ground() -> bool:
  var feet := _feet_position()
  var from := feet + Vector3.UP * step_height
  var to := feet + Vector3.DOWN * 100.0
  var query := PhysicsRayQueryParameters3D.create(from, to)
  var hit := get_world_3d().direct_space_state.intersect_ray(query)
  if hit.is_empty():
    return false
  global_position.y = hit.position.y
  return true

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
