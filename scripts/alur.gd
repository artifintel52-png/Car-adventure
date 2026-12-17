extends Node3D

const OX = 5000.0
const HW = 15.0
const TY = -6.0
const LB = 700.0

var main
var race
var prog
var world
var inited = false
var t0 = 0.0
var pm = {}
var pb = {}
var pw = {}
var cpt = Vector2(264.0, 726.0)
var bu = Vector2.ZERO
var bn = Vector2.ZERO
var bh = 0.0
var s_bus = 1000.0
var hw_cars = []
var rng = RandomNumberGenerator.new()
var btn_root
var rect_btn
var hud_label
var mat_v

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 4.0:
            return
        _setup()
        return
    if not prog.inited:
        return
    var st = race.state
    var in_alur = bool(Engine.get_meta("alur", false))
    btn_root.visible = (st == -1 and not race.credits_open and not prog.garage_open)
    hud_label.visible = (in_alur and st == 3)
    if in_alur and st == 3:
        _update_hud()
    if abs(main.pivot.global_position.x - OX) < 1200.0:
        for v in hw_cars:
            v["s"] += v["dir"] * v["speed"] * delta
            if v["s"] > LB * 0.5:
                v["s"] = -LB * 0.5
            elif v["s"] < -LB * 0.5:
                v["s"] = LB * 0.5
            var p = cpt + bu * v["s"] + bn * v["lane"]
            v["node"].position = _w(p, TY + 0.03)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    prog = main.get_node("Progress")
    world = main.get_node("World")
    rng.seed = 77
    mat_v = StandardMaterial3D.new()
    mat_v.vertex_color_use_as_albedo = true
    mat_v.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat_v.roughness = 1.0
    var m_ctrl = [Vector2(0, 0), Vector2(-4, 107), Vector2(26, 202), Vector2(92, 297), Vector2(157, 393), Vector2(217, 476), Vector2(246, 500), Vector2(324, 524), Vector2(407, 541), Vector2(514, 559), Vector2(645, 625), Vector2(735, 642)]
    pm = _make_path(m_ctrl)
    pb = _make_path([Vector2(246, 500), Vector2(252, 600), Vector2(264, 726), Vector2(268, 820), Vector2(270, 900)])
    pw = _make_path([Vector2(246, 500), Vector2(133, 505), Vector2(26, 545)])
    s_bus = pm["s"][_nearest(pm, Vector2(645.0, 625.0))]
    bh = deg_to_rad(65.5)
    bu = Vector2(sin(bh), cos(bh))
    bn = Vector2(cos(bh), -sin(bh))
    _build_roads()
    _build_ground()
    _build_trench()
    _build_bridge()
    _build_highway_cars()
    _make_ui()

func _cr(p0, p1, p2, p3, t):
    var t2 = t * t
    var t3 = t2 * t
    return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)

func _make_path(ctrl):
    var pts = []
    var n = ctrl.size()
    for i in range(n - 1):
        var p0 = ctrl[max(i - 1, 0)]
        var p1 = ctrl[i]
        var p2 = ctrl[i + 1]
        var p3 = ctrl[min(i + 2, n - 1)]
        var steps = max(int(p1.distance_to(p2) / 4.0), 2)
        for k in range(steps):
            pts.append(_cr(p0, p1, p2, p3, float(k) / float(steps)))
    pts.append(ctrl[n - 1])
    var s = [0.0]
    for i in range(1, pts.size()):
        s.append(s[i - 1] + pts[i].distance_to(pts[i - 1]))
    var h = []
    for i in range(pts.size()):
        var a = pts[max(i - 1, 0)]
        var b = pts[min(i + 1, pts.size() - 1)]
        var d = b - a
        h.append(atan2(d.x, d.y))
    return {"pts": pts, "s": s, "h": h}

func _nearest(path, p):
    var best = 0
    var bd = 1.0e9
    var pts = path["pts"]
    for i in range(pts.size()):
        var d = pts[i].distance_squared_to(p)
        if d < bd:
            bd = d
            best = i
    return best

func _at(path, sv):
    var s = path["s"]
    var pts = path["pts"]
    var n = s.size()
    var i = 0
    while i < n - 2 and s[i + 1] < sv:
        i += 1
    var seg = s[i + 1] - s[i]
    var t = 0.0
    if seg > 0.001:
        t = clamp((sv - s[i]) / seg, 0.0, 1.0)
    return [pts[i].lerp(pts[i + 1], t), path["h"][i]]

func _off(p, hd, t):
    return p + Vector2(cos(hd), -sin(hd)) * t

func _w(p, y):
    return Vector3(OX + p.x, y, -p.y)

func _tri(st, a, b, c, col):
    for v in [a, b, c]:
        st.set_normal(Vector3.UP)
        st.set_color(col)
        st.add_vertex(v)

func _trin(st, a, b, c, col, nrm):
    for v in [a, b, c]:
        st.set_normal(nrm)
        st.set_color(col)
        st.add_vertex(v)

func _quad(st, a, b, c, d, y, col):
    _tri(st, _w(a, y), _w(b, y), _w(c, y), col)
    _tri(st, _w(a, y), _w(c, y), _w(d, y), col)

func _bq(st, l0, l1, t0, t1, y, col):
    _quad(st, cpt + bu * l0 + bn * t0, cpt + bu * l0 + bn * t1, cpt + bu * l1 + bn * t1, cpt + bu * l1 + bn * t0, y, col)

func _strip(st, path, t0, t1, y, col, s_from, s_to):
    if s_to <= s_from:
        return
    var pts = path["pts"]
    var hh = path["h"]
    var sv = path["s"]
    for i in range(pts.size() - 1):
        if sv[i + 1] < s_from or sv[i] > s_to:
            continue
        var a0 = _w(_off(pts[i], hh[i], t0), y)
        var a1 = _w(_off(pts[i], hh[i], t1), y)
        var b0 = _w(_off(pts[i + 1], hh[i + 1], t0), y)
        var b1 = _w(_off(pts[i + 1], hh[i + 1], t1), y)
        _tri(st, a0, a1, b0, col)
        _tri(st, a1, b1, b0, col)

func _dashes(st, path, t, wd, y, col, period, dash, s_from, s_to):
    if s_to <= s_from:
        return
    var sv = s_from
    while sv < s_to:
        var a = _at(path, sv)
        var b = _at(path, min(sv + dash, s_to))
        var a0 = _w(_off(a[0], a[1], t - wd), y)
        var a1 = _w(_off(a[0], a[1], t + wd), y)
        var b0 = _w(_off(b[0], b[1], t - wd), y)
        var b1 = _w(_off(b[0], b[1], t + wd), y)
        _tri(st, a0, a1, b0, col)
        _tri(st, a1, b1, b0, col)
        sv += period

func _commit(st):
    var mi = MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = mat_v
    add_child(mi)
    return mi

func _road(st, path, y0, skip_a, skip_b):
    var asph = Color(0.13, 0.13, 0.14)
    var foot = Color(0.55, 0.55, 0.52)
    var line = Color(0.92, 0.92, 0.85)
    var yel = Color(0.95, 0.8, 0.2)
    var ml = path["s"][path["s"].size() - 1]
    _strip(st, path, -5.0, 5.0, y0, asph, 0.0, ml)
    for sgn in [-1.0, 1.0]:
        _strip(st, path, sgn * 5.2, sgn * 7.7, y0 + 0.1, foot, 0.0, skip_a)
        _strip(st, path, sgn * 5.2, sgn * 7.7, y0 + 0.1, foot, skip_b, ml)
        _strip(st, path, sgn * 4.65, sgn * 4.85, y0 + 0.01, line, 0.0, skip_a)
        _strip(st, path, sgn * 4.65, sgn * 4.85, y0 + 0.01, line, skip_b, ml)
    _dashes(st, path, 0.0, 0.12, y0 + 0.01, yel, 9.0, 4.0, 0.0, skip_a)
    _dashes(st, path, 0.0, 0.12, y0 + 0.01, yel, 9.0, 4.0, skip_b, ml)

func _build_roads():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sj = pm["s"][_nearest(pm, Vector2(246.0, 500.0))]
    _road(st, pm, 0.02, sj - 18.0, sj + 18.0)
    _road(st, pb, 0.025, 0.0, 14.0)
    _road(st, pw, 0.022, 0.0, 14.0)
    _commit(st)

func _build_ground():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var g = Color(0.34, 0.38, 0.2)
    var dd = 900.0
    _bq(st, -LB, LB, HW, dd, 0.0, g)
    _bq(st, -LB, LB, -dd, -HW, 0.0, g)
    _commit(st)

func _build_trench():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var floor_c = Color(0.12, 0.12, 0.13)
    var wall_c = Color(0.62, 0.62, 0.6)
    var line = Color(0.92, 0.92, 0.85)
    var asph = Color(0.13, 0.13, 0.14)
    _bq(st, -LB, LB, -HW, HW, TY + 0.02, floor_c)
    _bq(st, -LB, LB, -1.75, 1.75, TY + 0.4, Color(0.55, 0.55, 0.52))
    _bq(st, -LB, LB, 9.7, 9.9, TY + 0.03, line)
    _bq(st, -LB, LB, -9.9, -9.7, TY + 0.03, line)
    var l = -LB
    while l < LB:
        _bq(st, l, l + 4.0, 5.4, 5.6, TY + 0.03, line)
        _bq(st, l, l + 4.0, -5.6, -5.4, TY + 0.03, line)
        l += 10.0
    _bq(st, -LB, LB, HW + 4.5, HW + 10.5, 0.02, asph)
    _bq(st, -LB, LB, -(HW + 10.5), -(HW + 4.5), 0.02, asph)
    for sgn in [-1.0, 1.0]:
        var p1 = cpt + bu * LB + bn * (HW * sgn)
        var p2 = cpt - bu * LB + bn * (HW * sgn)
        var nrm = Vector3(-sgn * bn.x, 0.0, sgn * bn.y)
        _trin(st, _w(p1, TY), _w(p2, TY), _w(p1, 0.0), wall_c, nrm)
        _trin(st, _w(p2, TY), _w(p2, 0.0), _w(p1, 0.0), wall_c, nrm)
    _commit(st)
    for sgn in [-1.0, 1.0]:
        for seg in [-1.0, 1.0]:
            var c = cpt + bu * (seg * 182.0) + bn * (sgn * (HW + 0.3))
            _box(Vector3(0.35, 0.9, 336.0), _w(c, 0.45), -bh, Color(0.7, 0.7, 0.68))
        var k = -350
        while k <= 350:
            if abs(k) >= 14:
                _obs(cpt + bu * float(k) + bn * (sgn * (HW + 1.2)), 5.0, 5.0)
            k += 6
    _label3d("NH 75  BENGALURU - MANGALURU", _w(cpt, 9.0), 70, 900)

func _build_bridge():
    var idx = _nearest(pb, cpt)
    var p = pb["pts"][idx]
    var hd = pb["h"][idx]
    var dirv = Vector2(sin(hd), cos(hd))
    _box(Vector3(16.4, 1.0, 44.0), _w(p, -0.55), -hd, Color(0.55, 0.55, 0.53))
    for sgn in [-1.0, 1.0]:
        var q = _off(p, hd, sgn * 8.0)
        _box(Vector3(0.4, 1.0, 44.0), _w(q, 0.5), -hd, Color(0.7, 0.7, 0.68))
        var k = -20
        while k <= 20:
            _obs(q + dirv * float(k), 4.0, 4.0)
            k += 4

func _box(size, pos, yaw, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    m.rotation.y = yaw
    add_child(m)
    return m

func _obs(p, sx, sz):
    main.city_node.obstacles.append(Rect2(OX + p.x - sx * 0.5, -p.y - sz * 0.5, sx, sz))

func _label3d(text, pos, fsize, wrap):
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
    l.visibility_range_end = 200.0
    add_child(l)
    return l

func _build_highway_cars():
    var kinds = ["car", "bus", "car", "car", "bus", "car", "car", "car"]
    var lanes = [-7.5, -3.8, 3.8, 7.5]
    for i in range(kinds.size()):
        var h = world._build_vehicle(kinds[i], rng)
        add_child(h)
        var lane = lanes[i % 4]
        var dir = 1.0
        if lane > 0.0:
            dir = -1.0
        if dir > 0.0:
            h.rotation.y = -bh
        else:
            h.rotation.y = -bh + PI
        h.visibility_range_end = 300.0
        hw_cars.append({"node": h, "s": rng.randf_range(-300.0, 300.0), "lane": lane, "dir": dir, "speed": rng.randf_range(18.0, 28.0)})

func _enter():
    Engine.set_meta("ox", OX)
    Engine.set_meta("alur", true)
    race._start_free()
    main.pivot.rotation = Vector3(0, -pm["h"][0], 0)
    var back = main.pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    prog._toast("ALUR: MARKED POINT TO BUS STAND, 1 KM", 4.0)

func _input(event):
    if not inited or not prog.inited:
        return
    if not (event is InputEventScreenTouch and event.pressed):
        return
    if prog.garage_open:
        return
    if race.state == -1 and not race.credits_open:
        if rect_btn.has_point(event.position):
            get_viewport().set_input_as_handled()
            _enter()

func _update_hud():
    var pp = main.pivot.global_position
    var q = Vector2(pp.x - OX, -pp.z)
    var idx = _nearest(pm, q)
    var d = q.distance_to(pm["pts"][idx])
    if d > 120.0:
        hud_label.text = "ALUR   OFF ROUTE"
    else:
        hud_label.text = "ALUR   " + str(int(max(0.0, s_bus - pm["s"][idx]))) + " m TO BUS STAND"

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 + 200.0, 820.0, 380.0, 120.0)
    var box = ColorRect.new()
    box.position = rect_btn.position
    box.size = rect_btn.size
    box.color = Color(1, 1, 1, 0.25)
    btn_root.add_child(box)
    var l = Label.new()
    l.text = "ALUR MAP"
    l.size = rect_btn.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", 44)
    box.add_child(l)
    hud_label = Label.new()
    hud_label.position = Vector2(56.0, 120.0)
    hud_label.add_theme_font_size_override("font_size", 32)
    layer.add_child(hud_label)
