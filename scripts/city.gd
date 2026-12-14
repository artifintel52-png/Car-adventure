extends Node3D

const ROAD = "res://Art/City/Roads/road_gamedirection/scene.gltf"
const SHOP = "res://Art/City/Buildings/shop_anandmohan662/scene.gltf"
const HOUSE = "res://Art/City/Buildings/building_shantidas/scene.gltf"
const STALL = "res://Art/City/Props/stall_kiselevmiki/scene.gltf"
const BUS = "res://Art/City/Props/busstop_gamedevnick/scene.gltf"
const SIGNAL = "res://Art/City/Props/signal_afx_cgmotion/scene.gltf"
const TREE = "res://Art/Environment/tree_rodrigogelmi/scene.gltf"

const SEG = 20.0
const SEGS = 20

func _ready():
    var rng = RandomNumberGenerator.new()
    rng.seed = 11
    for i in range(SEGS):
        _spawn(ROAD, Vector3(0, 0, 10.0 - i * SEG), 0.0, SEG, false, true)
    for i in range(10):
        var z = -10.0 - i * 30.0
        var a = SHOP if i % 2 == 0 else HOUSE
        var b = HOUSE if i % 2 == 0 else SHOP
        _spawn(a, Vector3(-16.0, 0, z), PI / 2.0, 12.0, false, false)
        _spawn(b, Vector3(16.0, 0, z - 15.0), -PI / 2.0, 12.0, false, false)
    for i in range(4):
        _spawn(STALL, Vector3(-8.5, 0, -25.0 - i * 70.0), PI / 2.0, 3.5, false, false)
    _spawn(BUS, Vector3(8.0, 0, -60.0), -PI / 2.0, 5.0, false, false)
    _spawn(SIGNAL, Vector3(6.0, 0, -120.0), 0.0, 5.0, true, false)
    _spawn(SIGNAL, Vector3(-6.0, 0, -240.0), 0.0, 5.0, true, false)
    for i in range(16):
        var side = -1.0 if i % 2 == 0 else 1.0
        var pos = Vector3(side * rng.randf_range(24.0, 40.0), 0, rng.randf_range(-300.0, 10.0))
        _spawn(TREE, pos, rng.randf_range(0.0, TAU), rng.randf_range(6.0, 9.0), true, false)

func _spawn(path, pos, yaw, size, by_height, align_z):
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
    var extra = 0.0
    if align_z and a.size.x > a.size.z:
        extra = PI / 2.0
    holder.position = pos
    holder.rotation.y = yaw + extra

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
