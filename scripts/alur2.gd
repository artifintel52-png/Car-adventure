extends Node3D

const OX = 5000.0
const HW = 15.0
const TURN = 0.0
const SHOP = "res://Art/City/Buildings/shop_anandmohan662/scene.gltf"
const HOUSE = "res://Art/City/Buildings/building_shantidas/scene.gltf"
const TREE = "res://Art/Environment/tree_rodrigogelmi/scene.gltf"

var main
var alur
var world
var inited = false
var t0 = 0.0
var rng = RandomNumberGenerator.new()
var sj = 578.0
var sbus = 1000.0
var queue = []
var reserved = []
var taken = []

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        if not get_parent().get_node("Alur").inited:
            return
        _setup()
        return
    for i in range(3):
        if queue.size() > 0:
            _place(queue.pop_front())

func _setup():
    inited = true
    main = get_parent()
    alur = main.get_node("Alur")
    world = main.get_node("World")
    rng.seed = 91
    sj = alur.pm["s"][alur._nearest(alur.pm, Vector2(246.0, 500.0))]
    sbus = alur.s_bus
    _landmarks()
    _plan_buildings()
    _plan_trees()

func _model(path, p2, hd, ye, size, by_height, solid, sink):
    if not ResourceLoader.exists(path):
        return null
    var scn = load(path)
    var holder = Node3D.new()
    add_child(holder)
    var n = scn.instantiate()
    holder.add_child(n)
    var a = _bounds(n)
    var m = max(a.size.x, a.size.z)
    if by_height:
        m = a.size.y
    var s = 1.0
    if m > 0.001:
        s = size / m
    var c = a.position + a.size / 2.0
    n.scale = Vector3.ONE * s
    n.position = Vector3(-c.x * s, -a.position.y * s - sink, -c.z * s)
    holder.position = alur._w(p2, 0.0)
    holder.rotation.y = -hd + ye
    _range(holder, 230.0)
    if solid:
        var wb = _bounds(n)
        main.city_node.obstacles.append(Rect2(wb.position.x, wb.position.z, wb.size.x, wb.size.z))
    return holder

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

func _range(node, dist):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist
    for ch in node.get_children():
        _range(ch, dist)

func _hbox(parent, size, pos, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    return m

func _loc(c, hd, lx, lz):
    return c + Vector2(cos(hd), -sin(hd)) * lx + Vector2(sin(hd), cos(hd)) * (-lz)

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
    main.city_node.obstacles.append(Rect2(OX + mn.x, -mx.y, mx.x - mn.x, mx.y - mn.y))

func _clear(p, which, md):
    var dd = abs((p - alur.cpt).dot(alur.bn))
    if dd < HW + 12.0:
        return false
    var paths = [alur.pm, alur.pb, alur.pw]
    var m2 = md * md
    for i in range(3):
        if i == which:
            continue
        for q in paths[i]["pts"]:
            if q.distance_squared_to(p) < m2:
                return false
    return true

func _reserved(pi, sv, side):
    for r in reserved:
        if r[0] == pi and abs(sv - r[1]) < r[2]:
            if r[3] == 0.0 or r[3] == side:
                return true
    return false

func _plan_buildings():
    var paths = [alur.pm, alur.pb, alur.pw]
    var s_cross = alur.pb["s"][alur._nearest(alur.pb, alur.cpt)]
    for pi in range(3):
        var path = paths[pi]
        var ml = path["s"][path["s"].size() - 1]
        var sv = 36.0
        while sv < ml - 20.0:
            var step = 40.0
            if pi == 0:
                step = 34.0
                if sv > sj - 20.0:
                    step = 22.0
            if pi == 0 and abs(sv - sj) < 26.0:
                sv += step
                continue
            for side in [-1.0, 1.0]:
                if rng.randf() < 0.25:
                    continue
                if _reserved(pi, sv, side):
                    continue
                if pi == 0 and side < 0.0 and sv > sj - 100.0 and sv < sj + 34.0:
                    continue
                if pi == 1 and abs(sv - s_cross) < 48.0:
                    continue
                var a = alur._at(path, sv)
                var p = alur._off(a[0], a[1], side * (15.5 + rng.randf_range(0.0, 4.0)))
                if not _clear(p, pi, 11.0):
                    continue
                var kind = "house"
                if pi == 0 and sv > sj and rng.randf() < 0.6:
                    kind = "shop"
                var ye = TURN
                if side > 0.0:
                    ye = TURN + PI
                queue.append({"kind": kind, "p": p, "hd": a[1], "ye": ye, "size": 12.0})
                taken.append(p)
            sv += step

func _plan_trees():
    for i in range(70):
        var path = alur.pm
        if i % 4 == 3:
            path = alur.pb
        var ml = path["s"][path["s"].size() - 1]
        var sv = rng.randf_range(10.0, ml - 10.0)
        var a = alur._at(path, sv)
        var side = 1.0
        if rng.randf() < 0.5:
            side = -1.0
        var p = alur._off(a[0], a[1], side * rng.randf_range(13.5, 42.0))
        if not _clear(p, -1, 12.0):
            continue
        var ok = true
        for q in taken:
            if q.distance_to(p) < 14.0:
                ok = false
                break
        if not ok:
            continue
        queue.append({"kind": "tree", "p": p, "hd": 0.0, "ye": rng.randf_range(0.0, TAU), "size": rng.randf_range(6.0, 9.0)})
        taken.append(p)

func _place(e):
    var k = e["kind"]
    if k == "tree":
        var hh = e["size"]
        _model(TREE, e["p"], 0.0, e["ye"], hh, true, false, hh * 0.3)
        main.city_node.obstacles.append(Rect2(OX + e["p"].x - 0.7, -e["p"].y - 0.7, 1.4, 1.4))
    elif k == "shop":
        _model(SHOP, e["p"], e["hd"], e["ye"], e["size"], false, true, 0.0)
    else:
        _model(HOUSE, e["p"], e["hd"], e["ye"], e["size"], false, true, 0.0)

func _landmarks():
    _station(18.0, -1.0)
    _hall("PAVAN SURYA PARTY HALL", 105.0, -1.0, 24.0, 16.0, 10.0, Color(0.85, 0.35, 0.5), 6.0)
    _hall("VEERASHAIVA KALYANA MANTAPA", 322.0, 1.0, 26.0, 18.0, 11.0, Color(0.9, 0.55, 0.2), 6.0)
    _hall("SRI VENKATESHWARA GUN HOUSE", 430.0, -1.0, 12.0, 9.0, 6.0, Color(0.3, 0.5, 0.75), 2.0)
    _hall("KABIR CONVENTION HALL", 492.0, -1.0, 24.0, 16.0, 10.0, Color(0.25, 0.65, 0.45), 14.0)
    _hall("MUTHOOT FINCORP", 878.0, -1.0, 14.0, 10.0, 8.0, Color(0.95, 0.8, 0.15), 2.0)
    _hall("KHATIJA MANZIL", 972.0, 1.0, 16.0, 12.0, 9.0, Color(0.85, 0.85, 0.8), 2.0)
    _temple(935.0, -1.0)
    _bus_stand()
    _pole_sign(alur.pm, sj - 24.0, -1.0, "ALUR CIRCLE - NH 110")
    var sc = alur.pb["s"][alur._nearest(alur.pb, alur.cpt)]
    _
cd ~/Car-adventure
cat > scripts/alur2.gd << 'EOF'
extends Node3D

const OX = 5000.0
const HW = 15.0
const TURN = 0.0
const SHOP = "res://Art/City/Buildings/shop_anandmohan662/scene.gltf"
const HOUSE = "res://Art/City/Buildings/building_shantidas/scene.gltf"
const TREE = "res://Art/Environment/tree_rodrigogelmi/scene.gltf"

var main
var alur
var world
var inited = false
var t0 = 0.0
var rng = RandomNumberGenerator.new()
var sj = 578.0
var sbus = 1000.0
var queue = []
var reserved = []
var taken = []

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        if not get_parent().get_node("Alur").inited:
            return
        _setup()
        return
    for i in range(3):
        if queue.size() > 0:
            _place(queue.pop_front())

func _setup():
    inited = true
    main = get_parent()
    alur = main.get_node("Alur")
    world = main.get_node("World")
    rng.seed = 91
    sj = alur.pm["s"][alur._nearest(alur.pm, Vector2(246.0, 500.0))]
    sbus = alur.s_bus
    _landmarks()
    _plan_buildings()
    _plan_trees()

func _model(path, p2, hd, ye, size, by_height, solid, sink):
    if not ResourceLoader.exists(path):
        return null
    var scn = load(path)
    var holder = Node3D.new()
    add_child(holder)
    var n = scn.instantiate()
    holder.add_child(n)
    var a = _bounds(n)
    var m = max(a.size.x, a.size.z)
    if by_height:
        m = a.size.y
    var s = 1.0
    if m > 0.001:
        s = size / m
    var c = a.position + a.size / 2.0
    n.scale = Vector3.ONE * s
    n.position = Vector3(-c.x * s, -a.position.y * s - sink, -c.z * s)
    holder.position = alur._w(p2, 0.0)
    holder.rotation.y = -hd + ye
    _range(holder, 230.0)
    if solid:
        var wb = _bounds(n)
        main.city_node.obstacles.append(Rect2(wb.position.x, wb.position.z, wb.size.x, wb.size.z))
    return holder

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

func _range(node, dist):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist
    for ch in node.get_children():
        _range(ch, dist)

func _hbox(parent, size, pos, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    return m

func _loc(c, hd, lx, lz):
    return c + Vector2(cos(hd), -sin(hd)) * lx + Vector2(sin(hd), cos(hd)) * (-lz)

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
    main.city_node.obstacles.append(Rect2(OX + mn.x, -mx.y, mx.x - mn.x, mx.y - mn.y))

func _clear(p, which, md):
    var dd = abs((p - alur.cpt).dot(alur.bn))
    if dd < HW + 12.0:
        return false
    var paths = [alur.pm, alur.pb, alur.pw]
    var m2 = md * md
    for i in range(3):
        if i == which:
            continue
        for q in paths[i]["pts"]:
            if q.distance_squared_to(p) < m2:
                return false
    return true

func _reserved(pi, sv, side):
    for r in reserved:
        if r[0] == pi and abs(sv - r[1]) < r[2]:
            if r[3] == 0.0 or r[3] == side:
                return true
    return false

func _plan_buildings():
    var paths = [alur.pm, alur.pb, alur.pw]
    var s_cross = alur.pb["s"][alur._nearest(alur.pb, alur.cpt)]
    for pi in range(3):
        var path = paths[pi]
        var ml = path["s"][path["s"].size() - 1]
        var sv = 36.0
        while sv < ml - 20.0:
            var step = 40.0
            if pi == 0:
                step = 34.0
                if sv > sj - 20.0:
                    step = 22.0
            if pi == 0 and abs(sv - sj) < 26.0:
                sv += step
                continue
            for side in [-1.0, 1.0]:
                if rng.randf() < 0.25:
                    continue
                if _reserved(pi, sv, side):
                    continue
                if pi == 0 and side < 0.0 and sv > sj - 100.0 and sv < sj + 34.0:
                    continue
                if pi == 1 and abs(sv - s_cross) < 48.0:
                    continue
                var a = alur._at(path, sv)
                var p = alur._off(a[0], a[1], side * (15.5 + rng.randf_range(0.0, 4.0)))
                if not _clear(p, pi, 11.0):
                    continue
                var kind = "house"
                if pi == 0 and sv > sj and rng.randf() < 0.6:
                    kind = "shop"
                var ye = TURN
                if side > 0.0:
                    ye = TURN + PI
                queue.append({"kind": kind, "p": p, "hd": a[1], "ye": ye, "size": 12.0})
                taken.append(p)
            sv += step

func _plan_trees():
    for i in range(70):
        var path = alur.pm
        if i % 4 == 3:
            path = alur.pb
        var ml = path["s"][path["s"].size() - 1]
        var sv = rng.randf_range(10.0, ml - 10.0)
        var a = alur._at(path, sv)
        var side = 1.0
        if rng.randf() < 0.5:
            side = -1.0
        var p = alur._off(a[0], a[1], side * rng.randf_range(13.5, 42.0))
        if not _clear(p, -1, 12.0):
            continue
        var ok = true
        for q in taken:
            if q.distance_to(p) < 14.0:
                ok = false
                break
        if not ok:
            continue
        queue.append({"kind": "tree", "p": p, "hd": 0.0, "ye": rng.randf_range(0.0, TAU), "size": rng.randf_range(6.0, 9.0)})
        taken.append(p)

func _place(e):
    var k = e["kind"]
    if k == "tree":
        var hh = e["size"]
        _model(TREE, e["p"], 0.0, e["ye"], hh, true, false, hh * 0.3)
        main.city_node.obstacles.append(Rect2(OX + e["p"].x - 0.7, -e["p"].y - 0.7, 1.4, 1.4))
    elif k == "shop":
        _model(SHOP, e["p"], e["hd"], e["ye"], e["size"], false, true, 0.0)
    else:
        _model(HOUSE, e["p"], e["hd"], e["ye"], e["size"], false, true, 0.0)

func _landmarks():
    _station(18.0, -1.0)
    _hall("PAVAN SURYA PARTY HALL", 105.0, -1.0, 24.0, 16.0, 10.0, Color(0.85, 0.35, 0.5), 6.0)
    _hall("VEERASHAIVA KALYANA MANTAPA", 322.0, 1.0, 26.0, 18.0, 11.0, Color(0.9, 0.55, 0.2), 6.0)
    _hall("SRI VENKATESHWARA GUN HOUSE", 430.0, -1.0, 12.0, 9.0, 6.0, Color(0.3, 0.5, 0.75), 2.0)
    _hall("KABIR CONVENTION HALL", 492.0, -1.0, 24.0, 16.0, 10.0, Color(0.25, 0.65, 0.45), 14.0)
    _hall("MUTHOOT FINCORP", 878.0, -1.0, 14.0, 10.0, 8.0, Color(0.95, 0.8, 0.15), 2.0)
    _hall("KHATIJA MANZIL", 972.0, 1.0, 16.0, 12.0, 9.0, Color(0.85, 0.85, 0.8), 2.0)
    _temple(935.0, -1.0)
    _bus_stand()
    _pole_sign(alur.pm, sj - 24.0, -1.0, "ALUR CIRCLE - NH 110")
    var sc = alur.pb["s"][alur._nearest(alur.pb, alur.cpt)]
    _pole_sign(alur.pb, 110.0, 1.0, "BYRAPURA VILLAGE")
    _pole_sign(alur.pb, sc + 70.0, -1.0, "HEALTH CENTRE")
    _pole_sign(alur.pb, sc + 130.0, 1.0, "SV KIDS PUBLIC SCHOOL")

func _pole_sign(path, s, side, text):
    var a = alur._at(path, s)
    var p = alur._off(a[0], a[1], side * 9.2)
    alur._box(Vector3(0.3, 7.0, 0.3), alur._w(p, 3.5), 0.0, Color(0.3, 0.3, 0.3))
    alur._label3d(text, alur._w(p, 9.0), 56, 560)

func _hall(nm, s, side, wd, dp, ht, col, extra):
    var a = alur._at(alur.pm, s)
    var hd = a[1]
    var c = alur._off(a[0], hd, side * (7.7 + 4.0 + dp * 0.5 + extra))
    var h = Node3D.new()
    add_child(h)
    h.position = alur._w(c, 0.0)
    h.rotation.y = -hd
    _hbox(h, Vector3(dp, ht, wd), Vector3(0, ht * 0.5, 0), col)
    _hbox(h, Vector3(dp + 1.0, 0.8, wd + 1.0), Vector3(0, ht + 0.4, 0), col.darkened(0.35))
    _hbox(h, Vector3(0.3, ht * 0.6, wd * 0.5), Vector3(-side * (dp * 0.5 + 0.1), ht * 0.35, 0), Color(0.2, 0.2, 0.25))
    _obb(c, hd, wd * 0.5, dp * 0.5)
    alur._label3d(nm, alur._w(c, ht + 4.0), 60, 700)
    _range(h, 250.0)
    reserved.append([0, s, wd * 0.5 + 14.0, side])
    taken.append(c)

func _station(s, side):
    var a = alur._at(alur.pm, s)
    var hd = a[1]
    var c = alur._off(a[0], hd, side * 19.0)
    var h = Node3D.new()
    add_child(h)
    h.position = alur._w(c, 0.0)
    h.rotation.y = -hd
    _hbox(h, Vector3(15.0, 0.06, 16.0), Vector3(0, 0.04, 0), Color(0.35, 0.35, 0.38))
    _hbox(h, Vector3(12.0, 0.4, 9.0), Vector3(0, 5.0, 0), Color(0.1, 0.25, 0.7))
    for px in [-5.0, 5.0]:
        for pz in [-3.5, 3.5]:
            _hbox(h, Vector3(0.4, 5.0, 0.4), Vector3(px, 2.5, pz), Color(0.9, 0.9, 0.9))
            _obb(_loc(c, hd, px, pz), hd, 0.5, 0.5)
    for pz in [-1.5, 1.5]:
        _hbox(h, Vector3(0.8, 1.5, 0.6), Vector3(0, 0.75, pz), Color(0.9, 0.2, 0.1))
        _obb(_loc(c, hd, 0.0, pz), hd, 0.5, 0.5)
    var zp = alur._off(a[0], hd, side * 10.5)
    main.city_node.stations.append(Vector2(OX + zp.x, -zp.y))
    alur._label3d("NAYARA ENERGY", alur._w(c, 8.0), 60, 600)
    _range(h, 250.0)
    reserved.append([0, s, 24.0, side])
    taken.append(c)

func _temple(s, side):
    var a = alur._at(alur.pm, s)
    var hd = a[1]
    var c = alur._off(a[0], hd, side * 21.0)
    var h = Node3D.new()
    add_child(h)
    h.position = alur._w(c, 0.0)
    h.rotation.y = -hd
    _hbox(h, Vector3(12.0, 1.0, 12.0), Vector3(0, 0.5, 0), Color(0.75, 0.72, 0.65))
    _hbox(h, Vector3(8.0, 5.0, 8.0), Vector3(0, 3.5, 0), Color(0.95, 0.92, 0.85))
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
    roof.position = Vector3(0, 9.5, 0)
    roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
    h.add_child(roof)
    var sp = SphereMesh.new()
    sp.radius = 0.6
    sp.height = 1.2
    var gm = StandardMaterial3D.new()
    gm.albedo_color = Color(1.0, 0.85, 0.2)
    var top = MeshInstance3D.new()
    top.mesh = sp
    top.material_override = gm
    top.position = Vector3(0, 13.3, 0)
    h.add_child(top)
    _obb(c, hd, 6.0, 6.0)
    alur._label3d("SHANI MAHATMA TEMPLE", alur._w(c, 15.5), 60, 600)
    _range(h, 250.0)
    reserved.append([0, s, 26.0, side])
    taken.append(c)

func _bus_stand():
    var a = alur._at(alur.pm, sbus - 20.0)
    var hd = a[1]
    var c = alur._off(a[0], hd, -33.0)
    var h = Node3D.new()
    add_child(h)
    h.position = alur._w(c, 0.0)
    h.rotation.y = -hd
    _hbox(h, Vector3(44.0, 0.05, 64.0), Vector3(0, 0.03, 0), Color(0.42, 0.42, 0.44))
    _hbox(h, Vector3(30.0, 0.5, 44.0), Vector3(0, 6.2, 0), Color(0.15, 0.35, 0.65))
    for px in [-12.0, 12.0]:
        for pz in [-18.0, 0.0, 18.0]:
            _hbox(h, Vector3(0.8, 6.0, 0.8), Vector3(px, 3.0, pz), Color(0.85, 0.85, 0.85))
            _obb(_loc(c, hd, px, pz), hd, 0.6, 0.6)
    for bz in [-15.0, -5.0, 5.0, 15.0]:
        var bus = world._build_vehicle("bus", rng)
        h.add_child(bus)
        bus.position = Vector3(0, 0, bz)
        bus.rotation.y = PI * 0.5
        _obb(_loc(c, hd, 0.0, bz), hd, 1.6, 5.4)
    alur._label3d("ALUR KSRTC BUS STAND", alur._w(c, 11.0), 90, 800)
    _range(h, 260.0)
    reserved.append([0, sbus - 20.0, 70.0, -1.0])
    taken.append(c)
