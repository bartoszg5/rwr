extends XRController3D

@onready var ray: RayCast3D = $TeleportRay
@onready var marker: MeshInstance3D = $TeleportMarker
var xr_origin: XROrigin3D
var xr_camera: XRCamera3D

# ZMIANA (poprawka "tylko poziome powierzchnie"):
# Minimalna wartość składowej Y normalnej powierzchni, na którą można się teleportować.
# 1.0 = idealnie pozioma (podłoga), 0.0 = pionowa ściana. 0.7 to nachylenie do ok. 45°.
const MIN_FLOOR_NORMAL_Y := 0.7

# ZMIANA (wspinaczka):
# Jak głęboko "w obiekt" (za miejscem trafienia w ścianę) szukamy jego wierzchu.
# Musi być mniejsze niż połowa grubości najcieńszej przeszkody (kolumna ma promień 0.3).
const WALL_PROBE_DEPTH := 0.25
# Na jaką maksymalną wysokość nad miejscem trafienia można się "wspiąć".
const MAX_CLIMB_HEIGHT := 10.0

# ZMIANA (wspinaczka):
# Punkt docelowy liczony co klatkę. Używają go zarówno marker, jak i teleport.
var _target: Vector3
var _has_target := false

func _ready() -> void:
  xr_origin = get_parent() as XROrigin3D
  xr_camera = xr_origin.get_node("XRCamera3D") as XRCamera3D
  marker.visible = false
  # ZMIANA (podpięcie triggera):
  # W instrukcji nic nie wywoływało teleport_now(). Podłączamy sygnał przycisków
  # prawego kontrolera, żeby trigger uruchamiał teleport.
  button_pressed.connect(_on_teleport_button_pressed)

# ZMIANA (wspinaczka, zastępuje wcześniejsze _can_teleport()):
# Wyznacza miejsce lądowania:
# 1) promień trafił w poziomą powierzchnię (podłoga, wierzch skrzynki) -> lądujemy tam,
# 2) promień trafił w ścianę -> szukamy wierzchu tego obiektu drugim promieniem
#    puszczonym z góry w dół, tuż za miejscem trafienia,
# 3) nic nie znaleziono -> brak teleportu.
func _update_target() -> void:
  _has_target = false
  if not ray.is_colliding():
    return

  var point: Vector3 = ray.get_collision_point()
  var normal: Vector3 = ray.get_collision_normal()

  # 1) Pozioma powierzchnia
  if normal.y > MIN_FLOOR_NORMAL_Y:
    _target = point
    _has_target = true
    return

  # 2) Ściana: przesuwamy się trochę w głąb obiektu i patrzymy z góry w dół
  var probe := point - normal * WALL_PROBE_DEPTH
  var from := Vector3(probe.x, point.y + MAX_CLIMB_HEIGHT, probe.z)
  var to := Vector3(probe.x, point.y, probe.z)
  var query := PhysicsRayQueryParameters3D.create(from, to)
  var hit := get_world_3d().direct_space_state.intersect_ray(query)
  if hit and hit.normal.y > MIN_FLOOR_NORMAL_Y:
    _target = hit.position
    _has_target = true

func _process(_delta: float) -> void:
  # ZMIANA (wspinaczka):
  # Było: if ray.is_colliding():
  # Marker stoi tam, gdzie faktycznie wylądujemy (również na szczycie obiektu).
  _update_target()
  if _has_target:
    marker.global_transform.origin = _target
    marker.visible = true
  else:
    marker.visible = false

# ZMIANA (podpięcie triggera):
# Nowa funkcja, reaguje na wciśnięcie triggera prawego kontrolera.
func _on_teleport_button_pressed(button_name: String) -> void:
  if button_name == "trigger_click":
    teleport_now()

func teleport_now() -> void:
  # ZMIANA (wspinaczka):
  # Było: if not ray.is_colliding(): return
  #       var target = ray.get_collision_point()
  # Teraz cel pochodzi z _update_target() (podłoga albo wierzch obiektu).
  _update_target()
  if not _has_target:
    return
  var target: Vector3 = _target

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
