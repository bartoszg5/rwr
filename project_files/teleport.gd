extends XRController3D

@onready var ray: RayCast3D = $TeleportRay
@onready var marker: MeshInstance3D = $TeleportMarker
var xr_origin: XROrigin3D
var xr_camera: XRCamera3D

# ZMIANA (poprawka "tylko poziome powierzchnie"):
# Minimalna wartość składowej Y normalnej powierzchni, na którą można się teleportować.
# 1.0 = idealnie pozioma (podłoga), 0.0 = pionowa ściana. 0.7 to nachylenie do ok. 45°.
const MIN_FLOOR_NORMAL_Y := 0.7

func _ready() -> void:
  xr_origin = get_parent() as XROrigin3D
  xr_camera = xr_origin.get_node("XRCamera3D") as XRCamera3D
  marker.visible = false
  # ZMIANA (podpięcie triggera):
  # W instrukcji nic nie wywoływało teleport_now(). Podłączamy sygnał przycisków
  # prawego kontrolera, żeby trigger uruchamiał teleport.
  button_pressed.connect(_on_teleport_button_pressed)

# ZMIANA (poprawka "tylko poziome powierzchnie"):
# Nowa funkcja pomocnicza. Teleport jest możliwy tylko wtedy, gdy promień w coś trafia
# ORAZ trafiona powierzchnia jest skierowana w górę (podłoga, wierzch skrzynki),
# a nie jest ścianą (bok kolumny, bok skrzynki).
func _can_teleport() -> bool:
  return ray.is_colliding() and ray.get_collision_normal().y > MIN_FLOOR_NORMAL_Y

func _process(_delta: float) -> void:
  # ZMIANA (poprawka "tylko poziome powierzchnie"):
  # Było: if ray.is_colliding():
  # Teraz marker pokazuje się tylko tam, gdzie faktycznie można wylądować.
  if _can_teleport():
    marker.global_transform.origin = ray.get_collision_point()
    marker.visible = true
  else:
    marker.visible = false

# ZMIANA (podpięcie triggera):
# Nowa funkcja, reaguje na wciśnięcie triggera prawego kontrolera.
func _on_teleport_button_pressed(button_name: String) -> void:
  if button_name == "trigger_click":
    teleport_now()

func teleport_now() -> void:
  # ZMIANA (poprawka "tylko poziome powierzchnie"):
  # Było: if not ray.is_colliding():
  # Teraz nie teleportujemy się, gdy promień trafia w ścianę.
  if not _can_teleport():
    return
  var target: Vector3 = ray.get_collision_point()

  var origin_tf := xr_origin.global_transform
  var cam_tf := xr_camera.global_transform
  var cam_offset := cam_tf.origin - origin_tf.origin

  # ZMIANA (wersja 4.2.B z instrukcji, stabilizacja wysokości):
  # Było: origin_tf.origin = target - cam_offset
  # Pomijamy pionowy składnik przesunięcia kamery, żeby po teleporcie
  # "stopy" (XROrigin3D) stały na celu, a oczy zostały na naturalnej wysokości.
  cam_offset.y = 0.0
  origin_tf.origin = Vector3(target.x - cam_offset.x, target.y, target.z - cam_offset.z)
  xr_origin.global_transform = origin_tf
