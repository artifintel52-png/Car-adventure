extends Node3D

const MX = 14000.0
const TS = 128.0
const CELL = 8.0
const NC = 16
const RADT = 2
const WATER_Y = -0.45

var main
var metro
var world
var prog
var race
var inited = false
var t0 = 0.0
var was_active = false
var edge = 1500.0
var noise
var vnoise
var fnoise
var road = []
var falls = []
var arena = Vector2.ZERO
var tchunks = {}
var tqueue = []
var tpos = {}
var cur_i = -9999
var cur_j = -9999
var mats = {}
var tmesh = []
var pine_lo = null
var density = 1.0
var near_rects = []
var scan_t = 0.0
var splash = null
var cur_y = 0.0
var cam_ground = 0.0
var pitch = 0.0
var roll = 0.0
var surf = 0
var fall_mats = []

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        metro = main.get_node("Metro")
        world = main.get_node("World")
        prog = main.get_node("Progress")
        race = main.get_node("Race")
        if not metro.built:
            return
        _setup()
        return
    if metro.active != was_active:
        was_active = metro.active
        if was_active:
            _on_enter()
        else:
            _on_leave()
    if not was_active:
        return
    scan_t -= delta
    if scan_t <= 0.0:
        scan_t = 0.5
        _tstream()
        _near_trees()
        _wet()
    _tgen_one()
    _fall_anim(delta)
    if not bool(Engine.get_meta("walk", false)):
        _car_tick(delta)

func _setup():
    inited = true
    var n2 = metro.xs.size() - 1
    edge = max(max(-metro.xs[0], metro.xs[n2]), max(-metro.zs[0], metro.zs[n2]))
    noise = FastNoiseLite.new()
    noise.seed = 31
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.frequency = 0.004
    noise.fractal_octaves = 4
    vnoise = FastNoiseLite.new()
    vnoise.seed = 77
    vnoise.frequency = 0.003
    fnoise = FastNoiseLite.new()
    fnoise.seed = 5
    fnoise.frequency = 0.006
    fnoise.fractal_octaves = 3
    var x0 = metro.xs[n2]
    var pts = [[0.0, 0.0, 0.0], [300.0, 0.0, 0.0], [560.0, 40.0, 14.0], [760.0, 150.0, 38.0], [900.0, 320.0, 62.0], [840.0, 500.0, 86.0], [680.0, 620.0, 110.0], [620.0, 800.0, 134.0], [760.0, 960.0, 158.0], [980.0, 1000.0, 178.0], [1180.0, 900.0, 196.0], [1350.0, 760.0, 210.0]]
    for p in pts:
        road.append(Vector3(x0 + p[0], p[2], p[1]))
    arena = Vector2(x0 + 600.0, -450.0)
    falls = [{"c": Vector2(x0 + 1100.0, -300.0), "d": Vector2(1.0, 0.0), "drop": 24.0}, {"c": Vector2(x0 + 800.0, -900.0), "d": Vector2(0.0, 1.0), "drop": 20.0}, {"c": Vector2(x0 + 1500.0, 300.0), "d": Vector2(-1.0, 0.0), "drop": 28.0}]
    _make_mats()
    _make_trees()
    _make_trees2()
    _make_falls()
    _make_backdrop()

func _tmat(tex, col, rough):
    var m = StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.albedo_color = col
    if tex != null:
        m.albedo_texture = tex
    m.roughness = rough
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

func _make_mats():
    mats["t_grass"] = _tmat(metro._tex("grass"), Color(1, 1, 1), 0.95)
    mats["t_mud"] = _tmat(metro._tex("ground"), Color(1, 1, 1), 0.95)
    mats["t_rock"] = _tmat(null, Color(1, 1, 1), 0.95)
    mats["t_snow"] = _tmat(null, Color(1, 1, 1), 0.8)
    metro._pbr(mats["t_grass"], "grass")
    metro._pbr(mats["t_mud"], "ground")
    var kit = main.get_node_or_null("EnvKit")
    mats["t_all"] = mats["t_grass"]
    if kit != null and kit.terrain != null:
        mats["t_all"] = kit.terrain
    var wm = StandardMaterial3D.new()
    wm.albedo_color = Color(0.15, 0.4, 0.6, 0.62)
    wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    wm.roughness = 0.05
    wm.metallic = 0.2
    wm.cull_mode = BaseMaterial3D.CULL_DISABLED
    mats["water"] = wm
    var pm = StandardMaterial3D.new()
    pm.albedo_color = Color(0.32, 0.22, 0.12, 1.0)
    pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    pm.roughness = 0.95
    pm.cull_mode = BaseMaterial3D.CULL_DISABLED
    mats["pit"] = pm

func _mat_of(k):
    if mats.has(k):
        return mats[k]
    return metro.mats[k]

func _commit(sts):
    var mesh = ArrayMesh.new()
    for k in sts.keys():
        var st = sts[k]
        if k == "t_grass" or k == "t_mud" or k == "road" or k == "water" or k == "t_all":
            st.generate_tangents()
        st.set_material(_mat_of(k))
        st.commit(mesh)
    return mesh

func _make_trees():
    var sts = {}
    var st = metro._st(sts, "vc")
    metro._box(sts, "vc", -0.22, -0.22, 0.22, 0.22, 0.0, 3.2, Color(0.32, 0.22, 0.14), 4.0)
    _pine_layers(st, 8, 5)
    tmesh.append(_foliate(_commit(sts)))
    var sts2 = {}
    var st2 = metro._st(sts2, "vc")
    metro._box(sts2, "vc", -0.3, -0.3, 0.3, 0.3, 0.0, 3.6, Color(0.36, 0.26, 0.16), 4.0)
    metro._crown(st2, 0.0, 5.4, 0.0, 3.0, 2.6, Color(0.2, 0.46, 0.16))
    metro._crown(st2, 1.3, 4.7, 0.7, 2.0, 1.8, Color(0.25, 0.52, 0.18))
    tmesh.append(_foliate(_commit(sts2)))
    var sts3 = {}
    var st3 = metro._st(sts3, "vc")
    metro._crown(st3, 0.0, 0.7, 0.0, 1.0, 0.8, Color(0.18, 0.4, 0.14))
    tmesh.append(_foliate(_commit(sts3)))

func _tfac(x, z):
    var dx = max(abs(x) - edge, 0.0)
    var dz = max(abs(z) - edge, 0.0)
    var t = clamp(sqrt(dx * dx + dz * dz) / 600.0, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)

func _road(x, z):
    var best = 1.0e9
    var bh = 0.0
    var p = Vector2(x, z)
    for k in range(road.size() - 1):
        var a = road[k]
        var b = road[k + 1]
        var av = Vector2(a.x, a.z)
        var bv = Vector2(b.x, b.z)
        var ab = bv - av
        var t = clamp((p - av).dot(ab) / ab.length_squared(), 0.0, 1.0)
        var d = p.distance_to(av + ab * t)
        if d < best:
            best = d
            bh = lerp(a.y, b.y, t)
    return [best, bh]

func _pit(x, z, h, rd):
    if h > 90.0 or h < WATER_Y or rd < 22.0:
        return 0.0
    var tz = _tfac(x, z)
    if tz < 0.4:
        return 0.0
    var ci = int(floor(x / 36.0))
    var cj = int(floor(z / 36.0))
    var best = 0.0
    for a in range(ci - 1, ci + 2):
        for b in range(cj - 1, cj + 2):
            if metro._hash(a, b, 91) < 0.45:
                var cx = (float(a) + metro._hash(a, b, 92)) * 36.0
                var cz = (float(b) + metro._hash(a, b, 93)) * 36.0
                var r = 3.5 + 4.0 * metro._hash(a, b, 94)
                var d = Vector2(x - cx, z - cz).length()
                best = max(best, 1.0 - smoothstep(r * 0.4, r, d))
    return best * tz

func _mud(x, z):
    var d = Vector2(x, z).distance_to(arena)
    var a = 1.0 - smoothstep(85.0, 105.0, d)
    var m = 0.0
    if _tfac(x, z) > 0.4:
        if vnoise.get_noise_2d(x * 2.5 + 40.0, z * 2.5) > 0.55:
            m = 1.0
    return max(a, m)

func _h(x, z):
    var t = _tfac(x, z)
    if t <= 0.0:
        return 0.0
    var da = Vector2(x, z).distance_to(arena)
    var n1 = noise.get_noise_2d(x * 0.5, z * 0.5)
    var m = pow(clamp(n1 * 0.5 + 0.55, 0.0, 1.0), 1.7) * 240.0
    m *= smoothstep(160.0, 520.0, da)
    var h = m * t + noise.get_noise_2d(x * 3.0 + 77.0, z * 3.0) * 4.0 * t
    var v = vnoise.get_noise_2d(x, z)
    h -= max(v - 0.3, 0.0) * 70.0 * t
    for f in falls:
        var rx = x - f["c"].x
        var rz = z - f["c"].y
        var u = rx * f["d"].x + rz * f["d"].y
        var lat = abs(-rx * f["d"].y + rz * f["d"].x)
        h -= f["drop"] * smoothstep(-4.0, 4.0, u) * (1.0 - smoothstep(60.0, 100.0, u)) * (1.0 - smoothstep(14.0, 40.0, lat))
    h = lerp(h, 5.0, 1.0 - smoothstep(110.0, 160.0, da))
    var ri = _road(x, z)
    if ri[0] < 160.0:
        h = lerp(h, ri[1], 1.0 - smoothstep(14.0, 160.0, ri[0]))
    h -= 0.9 * _pit(x, z, h, ri[0])
    return h

func _surface(x, z, h):
    if h < WATER_Y + 0.05:
        return 2
    for f in falls:
        if Vector2(x, z).distance_to(f["pool"]) < 9.0:
            return 2
    var ri = _road(x, z)
    if ri[0] < 7.0:
        return 0
    if _pit(x, z, h + 0.9, ri[0]) > 0.2:
        if world.rain_amt > 0.25:
            return 2
        return 1
    if _mud(x, z) > 0.5:
        return 1
    return 0

func _inside_city(key):
    var x0 = float(key.x) * TS
    var z0 = float(key.y) * TS
    return max(abs(x0), abs(x0 + TS)) < edge and max(abs(z0), abs(z0 + TS)) < edge

func _tstream():
    var ref = main.pivot.global_position
    if bool(Engine.get_meta("walk", false)):
        ref = Engine.get_meta("walk_pos", main.cam.global_position)
    var ci = int(floor((ref.x - MX) / TS))
    var cj = int(floor(ref.z / TS))
    if ci == cur_i and cj == cur_j:
        return
    cur_i = ci
    cur_j = cj
    tqueue.clear()
    for rr in range(RADT + 1):
        for da in range(-rr, rr + 1):
            for db in range(-rr, rr + 1):
                if max(abs(da), abs(db)) != rr:
                    continue
                var key = Vector2i(ci + da, cj + db)
                if not tchunks.has(key) and not _inside_city(key):
                    tqueue.append(key)
    var drop = []
    for key in tchunks.keys():
        if abs(key.x - ci) > RADT + 1 or abs(key.y - cj) > RADT + 1:
            drop.append(key)
    for key in drop:
        _tfree(key)

func _tgen_one():
    while tqueue.size() > 0:
        var key = tqueue.pop_front()
        if tchunks.has(key):
            continue
        if abs(key.x - cur_i) > RADT or abs(key.y - cur_j) > RADT:
            continue
        _tbuild(key)
        return

func _tfree(key):
    var c = tchunks[key]
    for n in c["nodes"]:
        n.queue_free()
    for rc in c["rects"]:
        main.city_node.obstacles.erase(rc)
    tpos.erase(key)
    tchunks.erase(key)

func _ttri(st, a, b, c, col, us):
    var n = -((b - a).cross(c - a)).normalized()
    for p in [a, b, c]:
        st.set_normal(n)
        st.set_color(col)
        st.set_uv(Vector2(p.x / us, p.z / us))
        st.add_vertex(p)

func _rq(st, c0, c1, y0, y1, nv, half, col, us):
    var a = Vector3(c0.x + nv.x * half, y0, c0.y + nv.y * half)
    var b = Vector3(c0.x - nv.x * half, y0, c0.y - nv.y * half)
    var c = Vector3(c1.x - nv.x * half, y1, c1.y - nv.y * half)
    var d = Vector3(c1.x + nv.x * half, y1, c1.y + nv.y * half)
    if (b - a).cross(c - a).y < 0.0:
        var t = b
        b = d
        d = t
    metro._q(st, a, b, c, d, Vector3.UP, Vector2(a.x / us, a.z / us), Vector2(b.x / us, b.z / us), Vector2(c.x / us, c.z / us), Vector2(d.x / us, d.z / us), col)

func _road_geo(sts, ox, oz):
    var rs = metro._st(sts, "road")
    var pst = metro._st(sts, "vc")
    var wh = Color(0.95, 0.95, 0.95)
    for k in range(road.size() - 1):
        var a = Vector2(road[k].x, road[k].z)
        var b = Vector2(road[k + 1].x, road[k + 1].z)
        var seg = b - a
        var ln = seg.length()
        var steps = int(ln / 6.0)
        var dirv = seg / ln
        var nv = Vector2(-dirv.y, dirv.x)
        for s in range(steps):
            var c0 = a + dirv * (float(s) * 6.0)
            var c1 = a + dirv * (float(s + 1) * 6.0)
            var cm = (c0 + c1) * 0.5
            if cm.x < ox or cm.x >= ox + TS or cm.y < oz or cm.y >= oz + TS:
                continue
            var y0 = _h(c0.x, c0.y) + 0.07
            var y1 = _h(c1.x, c1.y) + 0.07
            _rq(rs, c0, c1, y0, y1, nv, 6.0, Color(fposmod(atan2(dirv.y, dirv.x), PI) / PI, 0.0, 0.0, 1.0), 8.0)
            if s % 2 == 0:
                _rq(pst, c0, c0 + dirv * 3.0, y0 + 0.04, y0 + 0.04, nv, 0.09, wh, 4.0)
            _rq(pst, c0 + nv * 5.3, c1 + nv * 5.3, y0 + 0.04, y1 + 0.04, nv, 0.08, wh, 4.0)
            _rq(pst, c0 - nv * 5.3, c1 - nv * 5.3, y0 + 0.04, y1 + 0.04, nv, 0.08, wh, 4.0)

func _pits_geo(sts, ox, oz):
    var st = metro._st(sts, "pit")
    var ci0 = int(floor(ox / 36.0))
    var ci1 = int(floor((ox + TS) / 36.0))
    var cj0 = int(floor(oz / 36.0))
    var cj1 = int(floor((oz + TS) / 36.0))
    for a in range(ci0, ci1 + 1):
        for b in range(cj0, cj1 + 1):
            if metro._hash(a, b, 91) >= 0.45:
                continue
            var cx = (float(a) + metro._hash(a, b, 92)) * 36.0
            var cz = (float(b) + metro._hash(a, b, 93)) * 36.0
            if cx < ox or cx >= ox + TS or cz < oz or cz >= oz + TS:
                continue
            var rr = 3.5 + 4.0 * metro._hash(a, b, 94)
            var hc = _h(cx, cz)
            var ri = _road(cx, cz)
            if _pit(cx, cz, hc + 0.9, ri[0]) < 0.6:
                continue
            var py = hc + 0.55
            var c = Vector3(cx, py, cz)
            for k in range(10):
                var a0 = float(k) * TAU / 10.0
                var a1 = float(k + 1) * TAU / 10.0
                var p0 = Vector3(cx + cos(a0) * rr * 0.9, py, cz + sin(a0) * rr * 0.9)
                var p1 = Vector3(cx + cos(a1) * rr * 0.9, py, cz + sin(a1) * rr * 0.9)
                metro._tri(st, c, p0, p1, Color.WHITE)

func _scatter(sts, ox, oz, r, rects, ck):
    var vc = metro._st(sts, "vc")
    for k in range(r.randi_range(4, 10)):
        var rx = ox + r.randf() * TS
        var rz = oz + r.randf() * TS
        if _tfac(rx, rz) < 0.2:
            continue
        var rh = _h(rx, rz)
        if rh < WATER_Y + 0.3:
            continue
        if _road(rx, rz)[0] < 12.0:
            continue
        var s = r.randf_range(0.8, 2.6)
        var g = r.randf_range(0.35, 0.55)
        _rock(vc, rx, rh, rz, s, g)
        if s > 1.3:
            var rc = Rect2(MX + rx - s * 0.8, rz - s * 0.8, s * 1.6, s * 1.6)
            rects.append(rc)
            main.city_node.obstacles.append(rc)
    var lists = [[], [], [], [], [], [], []]
    var cols = [[], [], [], [], [], [], []]
    var plist = []
    for k in range(int(420.0 * density)):
        var x = ox + r.randf() * TS
        var z = oz + r.randf() * TS
        if _tfac(x, z) < 0.25:
            continue
        if fnoise.get_noise_2d(x, z) < -0.25 and r.randf() > 0.12:
            continue
        var h = _h(x, z)
        if h < WATER_Y + 0.3 or h > 150.0:
            continue
        if r.randf() < smoothstep(70.0, 140.0, h):
            continue
        var ri = _road(x, z)
        if ri[0] < 11.0:
            continue
        if Vector2(x, z).distance_to(arena) < 100.0:
            continue
        if _pit(x, z, h + 0.9, ri[0]) > 0.02:
            continue
        if abs(_h(x + 3.0, z) - h) / 3.0 > 0.8:
            continue
        var kind = _pick_kind(r, h)
        var sc = r.randf_range(0.8, 1.5)
        lists[kind].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.9, 1.2), sc)), Vector3(x, h, z)))
        cols[kind].append(Color(0.85 + r.randf() * 0.3, 0.85 + r.randf() * 0.3, 0.85 + r.randf() * 0.3))
        if kind < 2 or kind == 3 or kind == 4:
            plist.append(Vector3(x, h, z))
    tpos[ck] = plist
    var nodes = []
    for kind in range(7):
        if lists[kind].size() == 0:
            continue
        var mm = MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = tmesh[kind]
        mm.instance_count = lists[kind].size()
        for i in range(lists[kind].size()):
            mm.set_instance_transform(i, lists[kind][i])
            mm.set_instance_color(i, cols[kind][i])
        var mmi = MultiMeshInstance3D.new()
        mmi.multimesh = mm
        mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mmi.visibility_range_end = 320.0
        if kind == 0:
            mmi.visibility_range_end = 110.0
            nodes.append(_far_pine(lists[0]))
        metro.root.add_child(mmi)
        nodes.append(mmi)
    return nodes

func _tbuild(ck):
    var ox = float(ck.x) * TS
    var oz = float(ck.y) * TS
    var r = RandomNumberGenerator.new()
    r.seed = (ck.x + 500) * 7919 + (ck.y + 500) * 104729
    var hs = []
    var mn = 1.0e9
    var mx = -1.0e9
    for a in range(NC + 1):
        for b in range(NC + 1):
            var h = _h(ox + float(a) * CELL, oz + float(b) * CELL)
            hs.append(h)
            mn = min(mn, h)
            mx = max(mx, h)
    var sts = {}
    var rects = []
    if mx - mn > 0.02 or abs(mx) > 0.02:
        for a in range(NC):
            for b in range(NC):
                var x0 = ox + float(a) * CELL
                var z0 = oz + float(b) * CELL
                var h00 = hs[a * (NC + 1) + b]
                var h10 = hs[(a + 1) * (NC + 1) + b]
                var h01 = hs[a * (NC + 1) + b + 1]
                var h11 = hs[(a + 1) * (NC + 1) + b + 1]
                var avg = (h00 + h10 + h01 + h11) * 0.25
                var sl = max(max(abs(h10 - h00), abs(h01 - h00)), max(abs(h11 - h10), abs(h11 - h01))) / CELL
                var j = r.randf()
                var key = "t_grass"
                var col = Color(0.78 + 0.22 * j, 0.9 + 0.1 * j, 0.7 + 0.25 * j)
                if fnoise.get_noise_2d(x0, z0) > 0.15:
                    col = col * Color(0.72, 0.78, 0.62)
                if sl < 0.6 and _mud(x0 + CELL * 0.5, z0 + CELL * 0.5) > 0.5:
                    key = "t_mud"
                    col = Color(0.52 + 0.12 * j, 0.38 + 0.08 * j, 0.26 + 0.06 * j)
                elif avg > 150.0:
                    key = "t_snow"
                    col = Color(0.92 + 0.08 * j, 0.94 + 0.06 * j, 0.98)
                elif sl > 0.85 or avg > 105.0:
                    key = "t_rock"
                    var g = 0.38 + 0.16 * j
                    col = Color(g, g * 0.97, g * 0.92)
                var kv = 1.0
                if key == "t_mud":
                    kv = 0.75
                elif key == "t_rock":
                    kv = 0.5
                elif key == "t_snow":
                    kv = 0.25
                col.a = kv
                var st = metro._st(sts, "t_all")
                var p00 = Vector3(x0, h00, z0)
                var p10 = Vector3(x0 + CELL, h10, z0)
                var p01 = Vector3(x0, h01, z0 + CELL)
                var p11 = Vector3(x0 + CELL, h11, z0 + CELL)
                _ttri(st, p00, p10, p11, col, 8.0)
                _ttri(st, p00, p11, p01, col, 8.0)
    if mn < WATER_Y - 0.1:
        metro._flat(metro._st(sts, "water"), ox, oz, ox + TS, oz + TS, WATER_Y, 8.0, Color.WHITE)
    _road_geo(sts, ox, oz)
    _fence_geo(sts, ox, oz)
    _pits_geo(sts, ox, oz)
    _stream_geo(sts, ox, oz)
    var nodes = _scatter(sts, ox, oz, r, rects, ck)
    if sts.size() > 0:
        var mi = MeshInstance3D.new()
        mi.mesh = _commit(sts)
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mi.visibility_range_end = 420.0
        metro.root.add_child(mi)
        nodes.append(mi)
    tchunks[ck] = {"nodes": nodes, "rects": rects}

func _near_trees():
    for rc in near_rects:
        main.city_node.obstacles.erase(rc)
    near_rects.clear()
    var ref = main.pivot.global_position
    if bool(Engine.get_meta("walk", false)):
        ref = Engine.get_meta("walk_pos", ref)
    var px = ref.x - MX
    var pz = ref.z
    var ci = int(floor(px / TS))
    var cj = int(floor(pz / TS))
    for da in range(-1, 2):
        for db in range(-1, 2):
            var key = Vector2i(ci + da, cj + db)
            if not tpos.has(key):
                continue
            for p in tpos[key]:
                if abs(p.x - px) < 30.0 and abs(p.z - pz) < 30.0:
                    var rc = Rect2(MX + p.x - 0.4, p.z - 0.4, 0.8, 0.8)
                    near_rects.append(rc)
                    main.city_node.obstacles.append(rc)

func _wet():
    var rw = world.rain_amt
    if mats.has("t_all") and mats["t_all"] is ShaderMaterial:
        mats["t_all"].set_shader_parameter("wet", rw)
    mats["pit"].albedo_color = Color(0.32, 0.22, 0.12, 1.0).lerp(Color(0.2, 0.38, 0.55, 0.78), rw)
    mats["pit"].roughness = lerp(0.95, 0.05, rw)
    mats["t_mud"].albedo_color = Color(1, 1, 1).lerp(Color(0.6, 0.6, 0.62), rw)
    mats["t_mud"].roughness = lerp(0.95, 0.3, rw)

func _car_tick(delta):
    var pv = main.pivot
    var pp = pv.global_position
    var px = pp.x - MX
    var pz = pp.z
    var h = _h(px, pz)
    var fwd = -pv.global_transform.basis.z
    var rgt = pv.global_transform.basis.x
    var hf = _h(px + fwd.x * 2.2, pz + fwd.z * 2.2)
    var hb = _h(px - fwd.x * 2.2, pz - fwd.z * 2.2)
    var hr = _h(px + rgt.x, pz + rgt.z)
    var hl = _h(px - rgt.x, pz - rgt.z)
    var gy = max(h, WATER_Y)
    cur_y = lerp(cur_y, gy, clamp(14.0 * delta, 0.0, 1.0))
    if abs(cur_y - gy) > 2.0:
        cur_y = gy
    pv.global_position.y = cur_y
    cam_ground = lerp(cam_ground, cur_y, clamp(2.2 * delta, 0.0, 1.0))
    if abs(cam_ground - cur_y) > 12.0:
        cam_ground = cur_y
    if main.cam_mode == 0:
        main.cam.global_position.y = cam_ground + main.cam_off.y
        main.cam.look_at(Vector3(pp.x, cam_ground, pp.z) + main._look_off_now(), Vector3.UP)
    var sf = (hf - hb) / 4.4
    if main.speed > 0.0:
        if sf > 0.1:
            main.speed -= (sf - 0.1) * 26.0 * delta
        if sf > 0.6:
            main.speed = min(main.speed, 2.0)
    elif main.speed < 0.0 and sf < -0.1:
        main.speed += (-sf - 0.1) * 26.0 * delta
    pitch = lerp(pitch, atan2(hf - hb, 4.4), clamp(8.0 * delta, 0.0, 1.0))
    roll = lerp(roll, atan2(hr - hl, 2.0), clamp(8.0 * delta, 0.0, 1.0))
    var cb = main.car.transform
    main.car.transform = Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3(0.0, 0.0, 1.0), roll) * cb.basis, cb.origin)
    surf = _surface(px, pz, h)
    if surf == 1:
        main.grip_mult *= 0.55
        main.speed = move_toward(main.speed, 0.0, 5.0 * delta)
    elif surf == 2:
        main.grip_mult *= 0.45
        main.speed = move_toward(main.speed, 0.0, 12.0 * delta)
    _splash()

func _splash():
    if splash == null:
        splash = CPUParticles3D.new()
        splash.amount = 24
        splash.lifetime = 0.7
        splash.direction = Vector3(0, 1, 1)
        splash.spread = 40.0
        splash.initial_velocity_min = 2.0
        splash.initial_velocity_max = 5.0
        splash.gravity = Vector3(0, -9.0, 0)
        splash.emitting = false
        main.pivot.add_child(splash)
        splash.position = Vector3(0, 0.3, 1.5)
        main._fx_apply(splash, "dirt_02.png", 0.9, Color(1, 1, 1, 1), false, 1.4)
    splash.emitting = surf > 0 and abs(main.speed) > 4.0
    if surf == 2:
        splash.color = Color(0.75, 0.88, 1.0)
    else:
        splash.color = Color(0.55, 0.4, 0.25)

func _fall_tex():
    var img = Image.create_empty(32, 128, false, Image.FORMAT_RGBA8)
    img.fill(Color(1, 1, 1, 0.15))
    var r = RandomNumberGenerator.new()
    r.seed = 3
    for k in range(10):
        img.fill_rect(Rect2i(r.randi_range(0, 30), r.randi_range(0, 100), 2, r.randi_range(20, 60)), Color(1, 1, 1, 0.9))
    img.generate_mipmaps()
    return ImageTexture.create_from_image(img)

func _make_falls():
    var tex = _fall_tex()
    for f in falls:
        var c = f["c"]
        var d = f["d"]
        var l = Vector2(-d.y, d.x)
        var top = _h(c.x - d.x * 5.0, c.y - d.y * 5.0)
        var bot = _h(c.x + d.x * 9.0, c.y + d.y * 9.0)
        f["pool"] = c + d * 9.0
        var pt = Vector3(c.x - d.x * 4.0, top + 0.4, c.y - d.y * 4.0)
        var pb = Vector3(c.x + d.x * 5.5, bot + 0.4, c.y + d.y * 5.5)
        var lv = Vector3(l.x, 0.0, l.y) * 4.5
        var st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        metro._q(st, pb + lv, pb - lv, pt - lv, pt + lv, Vector3.UP, Vector2(0, 2), Vector2(1, 2), Vector2(1, 0), Vector2(0, 0), Color.WHITE)
        var mat = StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.albedo_texture = tex
        mat.albedo_color = Color(0.85, 0.93, 1.0, 0.85)
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        st.set_material(mat)
        var mi = MeshInstance3D.new()
        mi.mesh = st.commit()
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        metro.root.add_child(mi)
        fall_mats.append(mat)
        var pst = SurfaceTool.new()
        pst.begin(Mesh.PRIMITIVE_TRIANGLES)
        var pc = Vector3(f["pool"].x, bot + 0.2, f["pool"].y)
        for k in range(12):
            var a0 = float(k) * TAU / 12.0
            var a1 = float(k + 1) * TAU / 12.0
            metro._tri(pst, pc, pc + Vector3(cos(a0) * 10.0, 0.0, sin(a0) * 10.0), pc + Vector3(cos(a1) * 10.0, 0.0, sin(a1) * 10.0), Color.WHITE)
        pst.set_material(mats["water"].duplicate())
        var pmi = MeshInstance3D.new()
        pmi.mesh = pst.commit()
        pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        metro.root.add_child(pmi)
        var mist = CPUParticles3D.new()
        mist.amount = 16
        mist.lifetime = 1.6
        mist.direction = Vector3(0, 1, 0)
        mist.spread = 25.0
        mist.initial_velocity_min = 1.0
        mist.initial_velocity_max = 2.5
        mist.gravity = Vector3(0, 0.2, 0)
        mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
        mist.emission_sphere_radius = 3.0
        mist.position = Vector3(pb.x, bot + 0.6, pb.z)
        metro.root.add_child(mist)
        main._fx_apply(mist, "smoke_03.png", 4.0, Color(0.9, 0.95, 1.0, 0.5), false, 1.8)

func _fall_anim(delta):
    for m in fall_mats:
        var o = m.uv1_offset
        o.y = fposmod(o.y - delta * 1.3, 1.0)
        m.uv1_offset = o

func _make_backdrop():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n = FastNoiseLite.new()
    n.seed = 9
    n.frequency = 0.35
    var seg = 96
    var rad = 3300.0
    for k in range(seg):
        var a0 = TAU * float(k) / float(seg)
        var a1 = TAU * float(k + 1) / float(seg)
        var h0 = 160.0 + 260.0 * (n.get_noise_1d(float(k)) * 0.5 + 0.5)
        var h1 = 160.0 + 260.0 * (n.get_noise_1d(float(k + 1)) * 0.5 + 0.5)
        var b0 = Vector3(cos(a0) * rad, -40.0, sin(a0) * rad)
        var b1 = Vector3(cos(a1) * rad, -40.0, sin(a1) * rad)
        var t0v = Vector3(cos(a0) * rad, h0, sin(a0) * rad)
        var t1v = Vector3(cos(a1) * rad, h1, sin(a1) * rad)
        var am = (a0 + a1) * 0.5
        var nv = Vector3(-cos(am), 0.0, -sin(am))
        metro._q(st, b0, b1, t1v, t0v, nv, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.4, 0.5, 0.62))
    st.set_material(metro.mats["vc"])
    var mi = MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    metro.root.add_child(mi)

func _on_enter():
    main.cam.far = 5000.0
    cur_i = -9999
    cur_j = -9999
    cur_y = main.pivot.global_position.y
    cam_ground = cur_y
    _wet()
    _tstream()

func _on_leave():
    for key in tchunks.keys().duplicate():
        _tfree(key)
    tqueue.clear()
    for rc in near_rects:
        main.city_node.obstacles.erase(rc)
    near_rects.clear()
    main.cam.far = 4000.0
    main.pivot.global_position.y = 0.0
    cur_y = 0.0
    pitch = 0.0
    roll = 0.0
    if splash != null:
        splash.emitting = false

func _make_trees2():
    var sts = {}
    var st = metro._st(sts, "vc")
    metro._box(sts, "vc", -0.18, -0.18, 0.18, 0.18, 0.0, 7.0, Color(0.45, 0.36, 0.25), 4.0)
    for k in range(7):
        var an = float(k) * TAU / 7.0
        var dx = cos(an)
        var dz = sin(an)
        var tip = Vector3(dx * 3.2, 6.2, dz * 3.2)
        var side = Vector3(-dz, 0.0, dx) * 0.45
        metro._tri(st, Vector3(0.0, 7.0, 0.0), tip + side, tip - side, Color(0.16, 0.5, 0.2))
    tmesh.append(_foliate(_commit(sts)))
    var sts2 = {}
    var st2 = metro._st(sts2, "vc")
    metro._box(sts2, "vc", -0.15, -0.15, 0.15, 0.15, 0.0, 1.5, Color(0.3, 0.22, 0.14), 4.0)
    metro._crown(st2, 0.0, 4.2, 0.0, 0.95, 3.4, Color(0.07, 0.27, 0.12))
    tmesh.append(_foliate(_commit(sts2)))
    var sts3 = {}
    var st3 = metro._st(sts3, "vc")
    metro._crown(st3, 0.0, 0.25, 0.0, 0.5, 0.2, Color(0.2, 0.45, 0.16))
    var fcols = [Color(0.95, 0.3, 0.5), Color(1.0, 0.85, 0.2), Color(0.95, 0.95, 0.95), Color(0.9, 0.2, 0.15), Color(0.6, 0.4, 0.9)]
    var rr = RandomNumberGenerator.new()
    rr.seed = 11
    for k in range(7):
        metro._crown(st3, rr.randf_range(-0.5, 0.5), 0.42, rr.randf_range(-0.5, 0.5), 0.13, 0.12, fcols[k % 5])
    tmesh.append(_foliate(_commit(sts3)))
    var sts4 = {}
    var st4 = metro._st(sts4, "vc")
    for k in range(6):
        var an2 = float(k) * TAU / 6.0
        var bx = cos(an2) * 0.18
        var bz = sin(an2) * 0.18
        var hh = 0.5 + 0.08 * float(k % 3)
        metro._tri(st4, Vector3(bx - 0.06, 0.0, bz), Vector3(bx + 0.06, 0.0, bz), Vector3(bx * 1.6, hh, bz * 1.6), Color(0.3 + 0.05 * float(k % 2), 0.55, 0.18))
    tmesh.append(_foliate(_commit(sts4)))
    pine_lo = _pine_mesh(5, 2)

func _pick_kind(r, h):
    var q = r.randf()
    if h > 100.0:
        if q < 0.75:
            return 0
        return 4
    if h > 70.0:
        if q < 0.55:
            return 0
        if q < 0.8:
            return 4
        return 2
    if q < 0.3:
        return 1
    if q < 0.52:
        return 0
    if q < 0.58 and h < 30.0:
        return 3
    if q < 0.68:
        return 4
    if q < 0.76:
        return 2
    if q < 0.84:
        return 5
    return 6

func _stream_geo(sts, ox, oz):
    var st = metro._st(sts, "water")
    for f in falls:
        if not f.has("pool"):
            continue
        var p0 = f["pool"]
        var dv = f["d"]
        var nv = Vector2(-dv.y, dv.x)
        for s in range(15):
            var c0 = p0 + dv * (float(s) * 6.0 + 6.0)
            var c1 = p0 + dv * (float(s + 1) * 6.0 + 6.0)
            var cm = (c0 + c1) * 0.5
            if cm.x < ox or cm.x >= ox + TS or cm.y < oz or cm.y >= oz + TS:
                continue
            var y0 = _h(c0.x, c0.y) + 0.1
            var y1 = _h(c1.x, c1.y) + 0.1
            _rq(st, c0, c1, y0, y1, nv, 2.2, Color.WHITE, 8.0)

func _foliate(mesh):
    var kit = get_parent().get_node_or_null("EnvKit")
    if kit != null and kit.foliage != null:
        for i in range(mesh.get_surface_count()):
            mesh.surface_set_material(i, kit.foliage)
    return mesh

func _pine_layers(st, seg, layers):
    var y = 2.6
    var r = 2.3
    for i in range(layers):
        var hgt = 2.4 - float(i) * 0.25
        var col = Color(0.08 + 0.015 * float(i), 0.27 + 0.03 * float(i), 0.12 + 0.01 * float(i))
        _cone(st, y, y + hgt + 0.6, r, col, seg)
        y += hgt * 0.62
        r *= 0.78

func _cone(st, y0, y1, r, col, seg):
    var apex = Vector3(0.0, y1, 0.0)
    for k in range(seg):
        var a0 = float(k) * TAU / float(seg)
        var a1 = float(k + 1) * TAU / float(seg)
        var p0 = Vector3(cos(a0) * r, y0 - 0.25, sin(a0) * r)
        var p1 = Vector3(cos(a1) * r, y0 - 0.25, sin(a1) * r)
        var ym = y0 + (y1 - y0) * 0.5
        var m0 = Vector3(cos(a0) * r * 0.55, ym, sin(a0) * r * 0.55)
        var m1 = Vector3(cos(a1) * r * 0.55, ym, sin(a1) * r * 0.55)
        metro._tri(st, m0, p0, p1, col)
        metro._tri(st, m0, p1, m1, col)
        metro._tri(st, apex, m0, m1, col * 1.08)

func _pine_mesh(seg, layers):
    var sts = {}
    var st = metro._st(sts, "vc")
    metro._box(sts, "vc", -0.22, -0.22, 0.22, 0.22, 0.0, 3.2, Color(0.32, 0.22, 0.14), 4.0)
    _pine_layers(st, seg, layers)
    return _foliate(_commit(sts))

func _far_pine(tl):
    var mm = MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = pine_lo
    mm.instance_count = tl.size()
    for i in range(tl.size()):
        mm.set_instance_transform(i, tl[i])
    var mmi = MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mmi.visibility_range_begin = 100.0
    mmi.visibility_range_end = 320.0
    metro.root.add_child(mmi)
    return mmi

func _rock(st, x, y, z, s, g):
    var vs = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
    var faces = [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]]
    for f in faces:
        var a = vs[f[0]]
        var b = vs[f[1]]
        var c = vs[f[2]]
        var ab = (a + b).normalized()
        var bc = (b + c).normalized()
        var ca = (c + a).normalized()
        var subs = [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]
        for t in subs:
            var pts = []
            for v in t:
                var d = 0.78 + 0.35 * fposmod(sin(v.x * 12.9898 + v.y * 78.233 + v.z * 37.719) * 43758.5453, 1.0)
                var q = v * d
                q.y = max(q.y, -0.35)
                pts.append(Vector3(x + q.x * s, y + (q.y + 0.35) * s * 0.7, z + q.z * s))
            var cen = (pts[0] + pts[1] + pts[2]) / 3.0 - Vector3(x, y + 0.2 * s, z)
            var n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
            var k = 0.9 + 0.2 * fposmod(sin(cen.x * 91.7 + cen.z * 37.1) * 4375.5, 1.0)
            var cc = Color(g * k, g, g * 0.94)
            if n.dot(cen) > 0.0:
                metro._tri(st, pts[0], pts[2], pts[1], cc)
            else:
                metro._tri(st, pts[0], pts[1], pts[2], cc)

func _fence_geo(sts, ox, oz):
    var st = metro._st(sts, "vc")
    var post = Color(0.55, 0.5, 0.42)
    var rail = Color(0.78, 0.8, 0.82)
    for k in range(road.size() - 1):
        var a = Vector2(road[k].x, road[k].z)
        var b = Vector2(road[k + 1].x, road[k + 1].z)
        var seg = b - a
        var ln = seg.length()
        var steps = int(ln / 6.0)
        var dirv = seg / ln
        var nv = Vector2(-dirv.y, dirv.x)
        for s in range(steps):
            var c0 = a + dirv * (float(s) * 6.0)
            var c1 = a + dirv * (float(s + 1) * 6.0)
            var cm = (c0 + c1) * 0.5
            if cm.x < ox or cm.x >= ox + TS or cm.y < oz or cm.y >= oz + TS:
                continue
            for sd in [-1.0, 1.0]:
                var p0 = c0 + nv * 7.2 * sd
                var p1 = c1 + nv * 7.2 * sd
                var y0 = _h(p0.x, p0.y)
                var y1 = _h(p1.x, p1.y)
                if s % 2 == 0:
                    metro._box(sts, "vc", p0.x - 0.07, p0.y - 0.07, p0.x + 0.07, p0.y + 0.07, y0, y0 + 0.95, post, 4.0)
                var n3 = Vector3(nv.x * sd, 0.0, nv.y * sd)
                metro._q(st, Vector3(p0.x, y0 + 0.55, p0.y), Vector3(p1.x, y1 + 0.55, p1.y), Vector3(p1.x, y1 + 0.85, p1.y), Vector3(p0.x, y0 + 0.85, p0.y), n3, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, rail)

func _flush():
    for key in tchunks.keys().duplicate():
        _tfree(key)
    tqueue.clear()
    cur_i = -9999
