extends Node3D

const ROAD = "res://Art/City/Roads/road_gamedirection/scene.gltf"
const SHOP = "res://Art/City/Buildings/shop_anandmohan662/scene.gltf"
const HOUSE = "res://Art/City/Buildings/building_shantidas/scene.gltf"
const STALL = "res://Art/City/Props/stall_kiselevmiki/scene.gltf"
const BUS = "res://Art/City/Props/busstop_gamedevnick/scene.gltf"
const SIGNAL = "res://Art/City/Props/signal_afx_cgmotion/scene.gltf"
const TREE = "res://Art/Environment/tree_rodrigogelmi/scene.gltf"

const ROAD_TURN = 1.5708
const SHOP_TURN = 0.0
const HOUSE_TURN = 0.0
const SEG = 20.0
const SEGS = 20

var obstacles = []

func _ready():
    var rng = RandomNumberGenerator.new()
    rng.seed = 11
    for i in range(SEGS):
        _spawn_road(10.0 - i * SEG)
    for i in range(10):
        var z = -10.0 - i * 30.0
        var shop_left = (i % 2 == 0)
        var a = SHOP if shop_left else HOUSE
        var ta = SHOP_TURN if shop_left else HOUSE_TURN
        var b = HOUSE if shop_left else SHOP
        var tb = HOUSE_TURN if shop_left else SHOP_TURN
        _spawn(a, Vector3(-16.0, 0, z), ta, 12.0, false, 1)
        _spawn(b, Vector3(16.0, 0, z - 15.0), tb + PI, 12.0, false, 1)
    for i in range(4):
        _spawn(STALL, Vector3(-8.5, 0, -25.0 - i * 70.0), PI / 2.0, 3.5, false, 1)
    _spawn(BUS, Vector3(8.0, 0, -60.0), -PI / 2.0, 5.0, false, 1)
    _spawn(SIGNAL, Vector3(6.0, 0, -120.0), 0.0, 5.0, true, 2)
    _spawn(SIGNAL, Vector3(-6.0, 0, -240.0), 0.0, 5.0, true, 2)
    for i in range(16):
        var side = -1.0 if i % 2 == 0 else 1.0
        var pos = Vector3(side * rng.randf_range(24.0, 40.0), 0, rng.randf_range(-300.0, 10.0))
        _spawn(TREE, pos, rng.randf_range(0.0, TAU), rng.randf_range(6.0, 9.0), true, 2)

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
    n.scale = Vector3.ONE * s
    var c = a.position + a.size / 2.0
    var off = Vector3(-c.x * s, -a.position.y * s, -c.z * s)
    n.position = holder.transform.basis.inverse() * off
    holder.position = Vector3(0, 0, z)

func _spawn(path, pos, yaw, size, by_height, solid):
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
    n.position = Vector3(-c.x * s, -a.position.y * s, -c.z * s)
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
