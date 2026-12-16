extends Node3D

const JZ = -500.0
const DECK_Y = 7.0

var main
var world
var inited = false
var t0 = 0.0
var w = 17.2
var hwy = []
var rng = RandomNumberGenerator.new()
var lm_names = ["START - MARKED POINT", "NAYARA PETROL PUMP", "PAVAN SURYA PARTY HALL", "VEERASHAIVA KALYANA MANTAPA", "KABIR CONVENTION HALL", "NH 75 UNDERPASS", "SHANI MAHATMA TEMPLE", "KHATIJA MANZIL", "ALUR KSRTC BUS STAND"]
var lm_short = ["START", "PETROL PUMP", "PARTY HALL", "KALYANA MANTAPA", "CONVENTION HALL", "NH 75 UNDERPASS", "TEMPLE", "KHATIJA MANZIL", "BUS STAND"]
var lm_z = [-5.0, -145.0, -260.0, -340.0, -420.0, -500.0, -640.0, -880.0, -1000.0]
var lm_photo = [2, 4, 4, 4, 4, 3, 5, 5, 5]
var lm_info = [
    "The marked point. The Alur KSRTC Bus Stand is 1 km from here.",
    "A fuel station on the way to Alur.",
    "A party hall on the way to Alur.",
    "A wedding hall (kalyana mantapa) on the way to Alur.",
    "A convention hall in Alur.",
    "The Bangalore-Mangalore road (NH 75, Alur Bypass) passes over this junction on a raised deck. The local roads go under it.",
    "A temple near the bus stand.",
    "A building near the bus stand.",
    "Alur KSRTC Bus Stand, 1 km from the marked point."
]

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 3.0:
            return
        _setup()
        return
    for v in hwy:
        var n = v["node"]
        n.position.x += v["dir"] * v["speed"] * delta
        if n.position.x > 150.0:
            n.position.x = -150.0
        elif n.position.x < -150.0:
            n.position.x = 150.0

func _setup():
    inited = true
    main = get_parent()
    world = main.get_node("World")
    w = main.city_node.road_half
    rng.seed = 33
    _make_junction()
    _make_highway()
    _make_temple()
    _make_bus_stand()
    _make_signs()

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

func _obs(x, z, sx, sz):
    main.city_node.obstacles.append(Rect2(x - sx * 0.5, z - sz * 0.5, sx, sz))

func _sign(text, pos, fsize, wrap):
    var l = Label3D.new()
    l.text = text
    l.font_size = fsize
    l.pixel_size = 0.014
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.modulate = Color(1.0, 0.95, 0.6)
    l.outline_size = 14
    l.outline_modulate = Color(0, 0, 0, 1)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.width = wrap
    l.position = pos
    l.visibility_range_end = 170.0
    add_child(l)
    return l

func _make_junction():
    var conc = Color(0.62, 0.62, 0.6)
    var asph = Color(0.1, 0.1, 0.11)
    _box(Vector3(300.0, 0.04, 14.0), Vector3(0, 0.03, JZ - 25.0), asph)
    _box(Vector3(300.0, 0.04, 14.0), Vector3(0, 0.03, JZ + 25.0), asph)
    _box(Vector3(300.0, 1.4, 28.0), Vector3(0, DECK_Y, JZ), conc)
    _box(Vector3(300.0, 0.06, 24.0), Vector3(0, DECK_Y + 0.73, JZ), asph)
    _box(Vector3(300.0, 0.5, 0.6), Vector3(0, DECK_Y + 1.0, JZ), conc)
    for sz in [-1.0, 1.0]:
        _box(Vector3(300.0, 1.0, 0.4), Vector3(0, DECK_Y + 1.2, JZ + sz * 13.8), conc)
    for sx in [-1.0, 1.0]:
        _box(Vector3(130.0, DECK_Y - 0.7, 28.0), Vector3(sx * (w + 8.0 + 65.0), (DECK_Y - 0.7) * 0.5, JZ), Color(0.45, 0.4, 0.3))
        _obs(sx * (w + 8.0 + 65.0), JZ, 130.0, 28.0)
        for dz in [-6.0, 6.0]:
            _box(Vector3(1.6, 6.3, 1.6), Vector3(sx * (w - 1.0), 3.15, JZ + dz), conc)
            _obs(sx * (w - 1.0), JZ + dz, 1.6, 1.6)
    _sign("NH 75  BENGALURU - MANGALURU", Vector3(0, DECK_Y + 5.0, JZ + 16.0), 70, 900)

func _make_highway():
    var kinds = ["car", "bus", "car", "car", "bus", "car", "car", "car"]
    for i in range(kinds.size()):
        var h = world._build_vehicle(kinds[i], rng)
        add_child(h)
        var dir = 1.0
        var lane = JZ - 9.0 + (i % 2) * 5.0
        if i >= 4:
            dir = -1.0
            lane = JZ + 4.0 + (i % 2) * 5.0
        h.position = Vector3(rng.randf_range(-140.0, 140.0), DECK_Y + 0.78, lane)
        if dir > 0.0:
            h.rotation.y = -PI / 2.0
        else:
            h.rotation.y = PI / 2.0
        hwy.append({"node": h, "dir": dir, "speed": rng.randf_range(18.0, 30.0)})

func _make_temple():
    var x = -(w + 14.0)
    var z = -640.0
    _box(Vector3(12.0, 1.0, 12.0), Vector3(x, 0.5, z), Color(0.75, 0.72, 0.65))
    _box(Vector3(8.0, 5.0, 8.0), Vector3(x, 3.5, z), Color(0.95, 0.92, 0.85))
    var cm = CylinderMesh.new()
    cm.top_radius = 0.0
    cm.bottom_radius = 6.0
    cm.height = 7.0
    cm.radial_segments = 4
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.95, 0.5, 0.15)
    var roof = MeshInstance3D.new()
    roof.mesh = cm
    roof.material_override = mat
    roof.position = Vector3(x, 9.5, z)
    roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
    add_child(roof)
    var sp = SphereMesh.new()
    sp.radius = 0.6
    sp.height = 1.2
    var gm = StandardMaterial3D.new()
    gm.albedo_color = Color(1.0, 0.85, 0.2)
    var top = MeshInstance3D.new()
    top.mesh = sp
    top.material_override = gm
    top.position = Vector3(x, 13.3, z)
    add_child(top)
    _obs(x, z, 12.0, 12.0)

func _make_bus_stand():
    var z0 = -1010.0
    _box(Vector3(140.0, 0.05, 50.0), Vector3(0, 0.03, z0), Color(0.42, 0.42, 0.44))
    _box(Vector3(80.0, 0.6, 18.0), Vector3(0, 6.2, z0 - 4.0), Color(0.15, 0.35, 0.65))
    for x in [-36.0, -12.0, 12.0, 36.0]:
        for dz in [-11.0, 3.0]:
            _box(Vector3(0.8, 6.0, 0.8), Vector3(x, 3.0, z0 + dz), Color(0.85, 0.85, 0.85))
            _obs(x, z0 + dz, 0.8, 0.8)
    for i in range(4):
        var bx = -27.0 + i * 18.0
        var bus = world._build_vehicle("bus", rng)
        add_child(bus)
        bus.position = Vector3(bx, 0, z0 - 4.0)
        _obs(bx, z0 - 4.0, 2.8, 11.0)
    _sign("ALUR KSRTC BUS STAND", Vector3(0, 10.0, z0 + 20.0), 90, 800)

func _make_signs():
    for i in range(lm_names.size()):
        if i == 8:
            continue
        var side = 1.0
        if i % 2 == 0:
            side = -1.0
        var x = side * w * 0.97
        _box(Vector3(0.3, 7.0, 0.3), Vector3(x, 3.5, lm_z[i]), Color(0.3, 0.3, 0.3))
        _sign(lm_names[i], Vector3(x, 9.0, lm_z[i]), 56, 560)
        _obs(x, lm_z[i], 0.6, 0.6)
