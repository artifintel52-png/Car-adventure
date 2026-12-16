extends Node3D

const ROAD = "res://Art/City/Roads/road_gamedirection/scene.gltf"
const SHOP = "res://Art/City/Buildings/shop_anandmohan662/scene.gltf"
const HOUSE = "res://Art/City/Buildings/building_shantidas/scene.gltf"
const STALL = "res://Art/City/Props/stall_kiselevmiki/scene.gltf"
const BUS = "res://Art/City/Props/busstop_gamedevnick/scene.gltf"
const SIGNAL = "res://Art/City/Props/signal_afx_cgmotion/scene.gltf"
const TREE = "res://Art/Environment/tree_rodrigogelmi/scene.gltf"

const ROAD_TURN = 0.0
const SHOP_TURN = 0.0
const HOUSE_TURN = 0.0
const TREE_SINK = 0.3
const SEG = 20.0
const SEGS = 50

var obstacles = []
var stations = []
var road_half = 12.0

func _ready():
    var rng = RandomNumberGenerator.new()
    rng.seed = 11
    for i in range(SEGS):
        _spawn_road(10.0 - i * SEG)
    var w = road_half
    var bx = w + 8.0
    for i in range(30):
        var z = -10.0 - i * 30.0
        if (z < -440.0 and z > -570.0) or (z < -610.0 and z > -670.0):
            continue
        var shop_left = (i % 2 == 0)
        var a = SHOP if shop_left else HOUSE
        var ta = SHOP_TURN if shop_left else HOUSE_TURN
        var b = HOUSE if shop_left else SHOP
        var tb = HOUSE_TURN if shop_left else SHOP_TURN
        _spawn(a, Vector3(-bx, 0, z), ta, 12.0, false, 1, 0.0)
        _spawn(b, Vector3(bx, 0, z - 15.0), tb + PI, 12.0, false, 1, 0.0)
    for i in range(12):
        _spawn(STALL, Vector3(-w * 0.9, 0, -25.0 - i * 70.0), PI / 2.0, 3.5, false, 1, 0.0)
    _spawn(BUS, Vector3(w * 0.92, 0, -60.0), -PI, 5.0, false, 1, 0.0)
    _spawn(SIGNAL, Vector3(w * 0.95, 0, -120.0), 0.0, 5.0, true, 2, 0.0)
    _spawn(SIGNAL, Vector3(-w * 0.95, 0, -240.0), 0.0, 5.0, true, 2, 0.0)
    for i in range(24):
        var side = -1.0 if i % 2 == 0 else 1.0
        var pos = Vector3(side * rng.randf_range(w + 14.0, w + 34.0), 0, rng.randf_range(-950.0, 10.0))
        var h = rng.randf_range(6.0, 9.0)
        _spawn(TREE, pos, rng.randf_range(0.0, TAU), h, true, 2, h * TREE_SINK)
    _make_station(-(w + 10.0), -145.0)
    _make_station(-(w + 10.0), -715.0)

func _box(size, pos, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    add_child(m)
    return m

func _make_station(sx, sz):
    stations.append(Vector2(sx + 4.0, sz))
    _box(Vector3(10.0, 0.06, 10.0), Vector3(sx, 0.03, sz), Color(0.35, 0.35, 0.38))
    _box(Vector3(9.0, 0.4, 9.0), Vector3(sx, 5.0, sz), Color(0.8, 0.15, 0.15))
    for dx in [-4.0, 4.0]:
        for dz in [-4.0, 4.0]:
            _box(Vector3(0.4, 5.0, 0.4), Vector3(sx + dx, 2.5, sz + dz), Color(0.9, 0.9, 0.9))
            obstacles.append(Rect2(sx + dx - 0.5, sz + dz - 0.5, 1.0, 1.0))
    for dz in [-1.5, 1.5]:
        _box(Vector3(0.8, 1.5, 0.6), Vector3(sx - 2.0, 0.75, sz + dz), Color(0.9, 0.2, 0.1))
        obstacles.append(Rect2(sx - 2.4, sz + dz - 0.4, 0.8, 0.8))
    var lb = Label3D.new()
    lb.text = "FUEL"
    lb.pixel_size = 0.03
    lb.font_size = 128
    lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    lb.modulate = Color(1.0, 0.9, 0.2)
    lb.position = Vector3(sx, 6.6, sz)
    add_child(lb)

func _spawn_road(z):
    var scn = load(ROAD)
    if scn == null:
        print("missing: ", ROAD)
        return
    var holder = Node3D.new()
    add_child(holder)
    holder.rotation.y = ROAD_TURN
    var n = scn.instantiate()
    holder.add_child(n)
    var a = _bounds(n)
    var s = 1.0
    if a.size.z > 0.001:
        s = SEG / a.size.z
    road_half = a.size.x * s * 0.5
    n.scale = Vector3.ONE * s
    var c = a.position + a.size / 2.0
    var off = Vector3(-c.x * s, -a.position.y * s, -c.z * s)
    n.position = holder.transform.basis.inverse() * off
    holder.position = Vector3(0, 0, z)

func _spawn(path, pos, yaw, size, by_height, solid, sink):
    var scn = load(path)
    if scn == null:
        print("missing: ", path)
        return
    var holder = Node3D.new()
    add_child(holder)
    var n = scn.instantiate()
    holder.add_child(n)
    var a = _bounds(n)
    var longest = max(a.size.x, a.size.z)
    var measure = a.size.y if by_height else longest
    var s = 1.0
    if measure > 0.001:
        s = size / measure
    var c = a.position + a.size / 2.0
    n.scale = Vector3.ONE * s
    n.position = Vector3(-c.x * s, -a.position.y * s - sink, -c.z * s)
    holder.position = pos
    holder.rotation.y = yaw
    if solid == 1:
        var wb = _bounds(n)
        obstacles.append(Rect2(wb.position.x, wb.position.z, wb.size.x, wb.size.z))
    elif solid == 2:
        obstacles.append(Rect2(pos.x - 0.7, pos.z - 0.7, 1.4, 1.4))

func _bounds(node):
    var result = AABB()
    var first = true
    var stack = [node]
    while stack.size() > 0:
        var cur = stack.pop_back()
        if cur is MeshInstance3D and cur.mesh != null:
            var box = cur.global_transform * cur.get_aabb()
            if first:
                result = box
                first = false
            else:
                result = result.merge(box)
        for ch in cur.get_children():
            stack.append(ch)
    return result
