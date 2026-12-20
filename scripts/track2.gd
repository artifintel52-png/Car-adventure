extends Node3D

const TX = -6000.0

var main
var trk
var world
var inited = false
var t0 = 0.0
var rng = RandomNumberGenerator.new()
var slow = []
var palette = [Color(0.85, 0.75, 0.6), Color(0.8, 0.55, 0.45), Color(0.7, 0.8, 0.85), Color(0.9, 0.85, 0.5), Color(0.75, 0.65, 0.75), Color(0.6, 0.75, 0.6)]

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 5.5:
            return
        if not get_parent().get_node("Track").inited:
            return
        _setup()
        return
    var on = trk.active
    for v in slow:
        var n = v["node"]
        if not on:
            n.position.x = 9000.0
            continue
        v["s"] += v["v"] * delta
        var a = trk._at(v["s"])
        var hw = trk.hwv[a[2]]
        var lat = v["side"] * min(hw * 0.7, hw - 1.6)
        n.position = trk._w(trk._off(a[0], a[1], lat), 0.0)
        n.rotation.y = -a[1]

func _setup():
    inited = true
    main = get_parent()
    trk = main.get_node("Track")
    world = main.get_node("World")
    rng.seed = 123
    _walls()
    _plan()
    _gully_sign()
    _scenery()
    _slow()

func _bbox(pos, size, yaw, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    m.rotation.y = yaw
    m.visibility_range_end = 260.0
    add_child(m)
    return m

func _cyl(pos, r, h, color):
    var m = MeshInstance3D.new()
    var c = CylinderMesh.new()
    c.top_radius = r
    c.bottom_radius = r
    c.height = h
    m.mesh = c
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    m.visibility_range_end = 260.0
    add_child(m)
    return m

func _cone(pos):
    var m = MeshInstance3D.new()
    var c = CylinderMesh.new()
    c.top_radius = 0.05
    c.bottom_radius = 0.35
    c.height = 0.8
    m.mesh = c
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.5, 0.1)
    m.material_override = mat
    m.position = pos
    m.visibility_range_end = 200.0
    add_child(m)

func _range(node, dist):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist
    for ch in node.get_children():
        _range(ch, dist)

func _obb(c, hd, ha, hx):
    var dv = Vector2(sin(hd), cos(hd))
    var rv = Vector2(cos(hd), -sin(hd))
    var mn = Vector2(1.0e9, 1.0e9)
    var mx = Vector2(-1.0e9, -1.0e9)
    for sa in [-1.0, 1.0]:
        for sx in [-1.0, 1.0]:
            var q = c + dv * (sa * ha) + rv * (sx * hx)
            mn = Vector2(min(mn.x, q.x), min(mn.y, q.y))
            mx = Vector2(max(mx.x, q.x), max(mx.y, q.y))
    main.city_node.obstacles.append(Rect2(TX + mn.x, -mx.y, mx.x - mn.x, mx.y - mn.y))

func _ai_obs(s, lat, half):
    trk.obs_ai.append({"s": s, "lat": lat, "half": half})

func _near_gate(s):
    for g in trk.gate_s:
        if abs(g - s) < 16.0:
            return true
    return false

func _plan():
    var L = trk.total_len
    var s = 140.0
    while s < L - 90.0:
        var in_g = s > trk.g0 - 30.0 and s < trk.g1 + 30.0
        if not in_g and not _near_gate(s):
            _obstacle(s)
        s += rng.randf_range(55.0, 100.0)
    var gs = trk.g0 + 35.0
    while gs < trk.g1 - 25.0:
        _gully_obstacle(gs)
        gs += rng.randf_range(45.0, 70.0)

func _obstacle(s):
    var a = trk._at(s)
    var hw = trk.hwv[a[2]]
    var side = 1.0
    if rng.randf() < 0.5:
        side = -1.0
    var k = rng.randi_range(0, 5)
    if k == 0:
        _barrels(a, hw, side, s)
    elif k == 1:
        _barriers(a, hw, side, s)
    elif k == 2:
        _hay(a, hw, side, s)
    elif k == 3:
        _parked(a, hw, side, s)
    elif k == 4:
        _rocks(a, hw, side, s)
    else:
        _cones(s, hw)

func _barrels(a, hw, side, s):
    var cols = [Color(0.85, 0.15, 0.1), Color(0.95, 0.95, 0.95), Color(0.15, 0.3, 0.8)]
    for k in range(4):
        var lat = side * (hw - 0.9 - 1.2 * float(k))
        var c = trk._off(a[0], a[1], lat)
        _cyl(trk._w(c, 0.5), 0.45, 1.0, cols[k % 3])
        _obb(c, a[1], 0.5, 0.5)
    _ai_obs(s, side * (hw - 2.7), 2.4)

func _barriers(a, hw, side, s):
    var c1 = trk._off(a[0], a[1], side * hw * 0.35)
    _bbox(trk._w(c1, 0.5), Vector3(0.8, 1.0, 3.4), -a[1], Color(0.7, 0.7, 0.68))
    _obb(c1, a[1], 1.7, 0.4)
    _ai_obs(s, side * hw * 0.35, 1.6)
    var a2 = trk._at(s + 14.0)
    var c2 = trk._off(a2[0], a2[1], -side * hw * 0.35)
    _bbox(trk._w(c2, 0.5), Vector3(0.8, 1.0, 3.4), -a2[1], Color(0.7, 0.7, 0.68))
    _obb(c2, a2[1], 1.7, 0.4)
    _ai_obs(s + 14.0, -side * hw * 0.35, 1.6)

func _hay(a, hw, side, s):
    for k in range(2):
        var lat = side * (hw - 1.4 - 2.2 * float(k))
        var c = trk._off(a[0], a[1], lat)
        _bbox(trk._w(c, 0.5), Vector3(1.6, 1.0, 2.0), -a[1], Color(0.85, 0.7, 0.3))
        _obb(c, a[1], 1.0, 0.8)
    _ai_obs(s, side * (hw - 2.5), 2.3)

func _parked(a, hw, side, s):
    var kinds = ["car", "rick", "bus"]
    var kind = kinds[rng.randi_range(0, 2)]
    var v = world._build_vehicle(kind, rng)
    add_child(v)
    var lat = side * (hw - 1.5)
    var c = trk._off(a[0], a[1], lat)
    v.position = trk._w(c, 0.0)
    v.rotation.y = -a[1] + rng.randf_range(-0.15, 0.15)
    _range(v, 250.0)
    var ha = 2.2
    var hx = 1.0
    if kind == "rick":
        ha = 1.4
        hx = 0.8
    elif kind == "bus":
        ha = 5.2
        hx = 1.4
    _obb(c, a[1], ha, hx)
    _ai_obs(s, lat, hx + 0.6)

func _rocks(a, hw, side, s):
    for k in range(2):
        var sv = s + 9.0 * float(k)
        var a2 = trk._at(sv)
        var lat = side * hw * 0.55
        if k == 1:
            lat = -side * hw * 0.25
        var c = trk._off(a2[0], a2[1], lat)
        var m = MeshInstance3D.new()
        var sp = SphereMesh.new()
        sp.radius = 1.1
        sp.height = 2.2
        m.mesh = sp
        var mat = StandardMaterial3D.new()
        mat.albedo_color = Color(0.5, 0.5, 0.48)
        m.material_override = mat
        m.position = trk._w(c, 0.6)
        m.scale = Vector3(1.2, 0.7, 1.0)
        m.visibility_range_end = 260.0
        add_child(m)
        _obb(c, a2[1], 1.2, 1.2)
        _ai_obs(sv, lat, 1.4)

func _cones(s, hw):
    for k in range(5):
        var a = trk._at(s + 9.0 * float(k))
        var lat = hw * 0.35
        if k % 2 == 1:
            lat = -lat
        var c = trk._off(a[0], a[1], lat)
        _cone(trk._w(c, 0.4))

func _gully_obstacle(s):
    var a = trk._at(s)
    var hw = trk.hwv[a[2]]
    var side = 1.0
    if rng.randf() < 0.5:
        side = -1.0
    var k = rng.randi_range(0, 2)
    if k == 0:
        for j in range(2):
            var lat0 = side * (hw - 0.9 - 1.2 * float(j))
            var c0 = trk._off(a[0], a[1], lat0)
            _cyl(trk._w(c0, 0.5), 0.45, 1.0, Color(0.85, 0.15, 0.1))
            _obb(c0, a[1], 0.5, 0.5)
        _ai_obs(s, side * (hw - 1.5), 1.4)
    elif k == 1:
        var lat1 = side * (hw - 1.1)
        var c1 = trk._off(a[0], a[1], lat1)
        _bbox(trk._w(c1, 0.6), Vector3(1.2, 0.8, 2.2), -a[1], Color(0.45, 0.3, 0.15))
        _obb(c1, a[1], 1.1, 0.6)
        _ai_obs(s, lat1, 1.2)
    else:
        var v = world._build_vehicle("rick", rng)
        add_child(v)
        var lat2 = side * (hw - 1.0)
        var c2 = trk._off(a[0], a[1], lat2)
        v.position = trk._w(c2, 0.0)
        v.rotation.y = -a[1]
        _range(v, 260.0)
        _obb(c2, a[1], 1.4, 0.8)
        _ai_obs(s, lat2, 1.2)

func _walls():
    var m = trk.pts.size()
    for i in range(0, m, 2):
        var sv = trk.sarr[i]
        if sv < trk.g0 + 12.0 or sv > trk.g1 - 12.0:
            continue
        for side in [-1.0, 1.0]:
            var hw = trk.hwv[i]
            var hd = trk.harr[i]
            var c = trk._off(trk.pts[i], hd, side * (hw + 0.5))
            var ht = rng.randf_range(4.0, 7.5)
            var col = palette[rng.randi() % palette.size()]
            _bbox(trk._w(c, ht * 0.5), Vector3(0.9, ht, 8.6), -hd, col)
            _obb(c, hd, 4.3, 0.45)

func _gully_sign():
    var a = trk._at(trk.g0 - 10.0)
    var l = Label3D.new()
    l.text = "GULLY ROAD - SLOW DOWN"
    l.font_size = 90
    l.pixel_size = 0.014
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.modulate = Color(1.0, 0.85, 0.2)
    l.outline_size = 14
    l.outline_modulate = Color(0, 0, 0, 1)
    l.position = trk._w(a[0], 7.5)
    l.visibility_range_end = 260.0
    add_child(l)
    for sd in [-1.0, 1.0]:
        var c = trk._off(a[0], a[1], sd * 7.5)
        _bbox(trk._w(c, 2.0), Vector3(0.3, 4.0, 0.3), 0.0, Color(0.9, 0.5, 0.1))

func _scenery():
    var m = trk.pts.size()
    var i = 0
    while i < m:
        var sv = trk.sarr[i]
        if sv > trk.g0 - 30.0 and sv < trk.g1 + 30.0:
            i += 5
            continue
        for side in [-1.0, 1.0]:
            var r = rng.randf()
            var hw = trk.hwv[i]
            if r < 0.5:
                _tree(i, side, hw)
            elif r < 0.65:
                _house(i, side, hw)
        i += rng.randi_range(4, 8)

func _tree(i, side, hw):
    var hd = trk.harr[i]
    var lat = side * (hw + 4.0 + rng.randf() * 20.0)
    var c = trk._off(trk.pts[i], hd, lat)
    _cyl(trk._w(c, 1.5), 0.35, 3.0, Color(0.4, 0.28, 0.15))
    var r = rng.randf_range(2.0, 3.0)
    var m = MeshInstance3D.new()
    var sp = SphereMesh.new()
    sp.radius = r
    sp.height = r * 2.0
    m.mesh = sp
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.15 + rng.randf() * 0.15, 0.4 + rng.randf() * 0.25, 0.15)
    m.material_override = mat
    m.position = trk._w(c, 3.0 + r * 0.8)
    m.visibility_range_end = 220.0
    add_child(m)
    _obb(c, hd, 0.6, 0.6)

func _house(i, side, hw):
    var hd = trk.harr[i]
    var lat = side * (hw + 16.0 + rng.randf() * 12.0)
    var c = trk._off(trk.pts[i], hd, lat)
    var col = palette[rng.randi() % palette.size()]
    _bbox(trk._w(c, 3.0), Vector3(9.0, 6.0, 9.0), -hd, col)
    _bbox(trk._w(c, 6.4), Vector3(9.8, 0.8, 9.8), -hd, col.darkened(0.4))
    _obb(c, hd, 4.5, 4.5)

func _slow():
    var specs = [["rick", 400.0, 6.0, 1.0], ["bus", 900.0, 5.0, -1.0], ["car", 1500.0, 7.0, 1.0], ["rick", 2300.0, 6.5, -1.0]]
    for sp in specs:
        var v = world._build_vehicle(sp[0], rng)
        add_child(v)
        _range(v, 280.0)
        var offs = [0.0]
        if sp[0] == "bus":
            offs = [-3.5, 0.0, 3.5]
        for o in offs:
            var pt = Node3D.new()
            pt.position = Vector3(0, 0, o)
            v.add_child(pt)
            main.life_node.movers.append({"node": pt, "r": 1.0})
        v.position.x = 9000.0
        slow.append({"node": v, "s": sp[1], "v": sp[2], "side": sp[3]})
