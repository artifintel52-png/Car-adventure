extends Node3D

const TX = -6000.0
const K = 1.6
const LAPS = 2
const SAVE = "user://track.json"

var main
var race
var prog
var world
var inited = false
var t0 = 0.0
var pts = []
var sarr = []
var harr = []
var hwv = []
var curv = []
var total_len = 1000.0
var avg_ds = 4.0
var g0 = 0.0
var g1 = 0.0
var mat_v
var gate_s = []
var gate_mats = []
var obs_ai = []
var ais = []
var active = false
var state = 0
var count_t = 0.0
var race_t = 0.0
var p_idx = 0
var p_prev_s = 0.0
var p_total = 0.0
var last_pos = Vector3.ZERO
var best = 0.0
var msg_t = 0.0
var btn_root
var rect_btn
var rect_rst
var hud_root
var hud_lap
var hud_pos
var hud_time
var hud_best
var msg_label
var rng = RandomNumberGenerator.new()

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 4.5:
            return
        _setup()
        return
    if not prog.inited:
        return
    btn_root.visible = (race.state == -1 and not race.credits_open and not prog.garage_open)
    var on = bool(Engine.get_meta("trk", false)) and race.state == 3
    if on != active:
        active = on
        state = 0
        if not on:
            msg_label.text = ""
    hud_root.visible = on
    if on:
        _tick(delta)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    prog = main.get_node("Progress")
    world = main.get_node("World")
    rng.seed = 55
    mat_v = StandardMaterial3D.new()
    mat_v.vertex_color_use_as_albedo = true
    mat_v.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat_v.roughness = 1.0
    var raw = [Vector2(0, 100), Vector2(0, 250), Vector2(20, 380), Vector2(90, 470), Vector2(200, 510), Vector2(320, 490), Vector2(420, 420), Vector2(470, 320), Vector2(460, 210), Vector2(400, 120), Vector2(330, 70), Vector2(290, 55), Vector2(252, 79), Vector2(214, 55), Vector2(176, 79), Vector2(130, 50), Vector2(60, 22), Vector2(-10, 30), Vector2(-30, 70)]
    var ctrl = []
    for p in raw:
        ctrl.append((p - Vector2(0, 100)) * K)
    pts = _make_loop(ctrl)
    var m = pts.size()
    sarr = [0.0]
    for i in range(1, m):
        sarr.append(sarr[i - 1] + pts[i].distance_to(pts[i - 1]))
    total_len = sarr[m - 1] + pts[0].distance_to(pts[m - 1])
    avg_ds = total_len / float(m)
    for i in range(m):
        var d = pts[(i + 1) % m] - pts[(i + m - 1) % m]
        harr.append(atan2(d.x, d.y))
    for i in range(m):
        var h0 = harr[(i + m - 1) % m]
        var h1 = harr[(i + 1) % m]
        var span = pts[(i + m - 1) % m].distance_to(pts[(i + 1) % m])
        curv.append(abs(_adiff(h1, h0)) / max(span, 0.1))
    g0 = sarr[_nearest(ctrl[10])] - 8.0
    g1 = sarr[_nearest(ctrl[15])] + 8.0
    for i in range(m):
        var sv = sarr[i]
        var d_in = min(sv - g0, g1 - sv)
        var w = 6.0
        if d_in >= 25.0:
            w = 3.5
        elif d_in > 0.0:
            w = lerp(6.0, 3.5, d_in / 25.0)
        hwv.append(w)
    _build_road()
    _build_ground()
    _gantry()
    _gates()
    _make_ai()
    _load_best()
    _make_ui()

func _cr(p0, p1, p2, p3, t):
    var t2 = t * t
    var t3 = t2 * t
    return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)

func _make_loop(ctrl):
    var n = ctrl.size()
    var res = []
    for i in range(n):
        var p0 = ctrl[(i + n - 1) % n]
        var p1 = ctrl[i]
        var p2 = ctrl[(i + 1) % n]
        var p3 = ctrl[(i + 2) % n]
        var steps = max(int(p1.distance_to(p2) / 4.0), 2)
        for k in range(steps):
            res.append(_cr(p0, p1, p2, p3, float(k) / float(steps)))
    return res

func _adiff(a, b):
    return fposmod(a - b + PI, TAU) - PI

func _nearest(p):
    var best_i = 0
    var bd = 1.0e12
    for i in range(pts.size()):
        var d = pts[i].distance_squared_to(p)
        if d < bd:
            bd = d
            best_i = i
    return best_i

func _at(s):
    s = fposmod(s, total_len)
    var m = pts.size()
    var i = clamp(int(s / avg_ds), 0, m - 1)
    while i > 0 and sarr[i] > s:
        i -= 1
    while i < m - 1 and sarr[i + 1] <= s:
        i += 1
    var j = (i + 1) % m
    var seg = total_len - sarr[m - 1]
    if i < m - 1:
        seg = sarr[i + 1] - sarr[i]
    var t = 0.0
    if seg > 0.001:
        t = clamp((s - sarr[i]) / seg, 0.0, 1.0)
    return [pts[i].lerp(pts[j], t), harr[i], i]

func _off(p, hd, t):
    return p + Vector2(cos(hd), -sin(hd)) * t

func _w(p, y):
    return Vector3(TX + p.x, y, -p.y)

func _tri(st, a, b, c, col):
    for v in [a, b, c]:
        st.set_normal(Vector3.UP)
        st.set_color(col)
        st.add_vertex(v)

func _band(st, i, j, a0, a1, b0, b1, y, col):
    var pa = pts[i]
    var pb = pts[j]
    var q00 = _w(_off(pa, harr[i], a0), y)
    var q01 = _w(_off(pa, harr[i], a1), y)
    var q10 = _w(_off(pb, harr[j], b0), y)
    var q11 = _w(_off(pb, harr[j], b1), y)
    _tri(st, q00, q01, q10, col)
    _tri(st, q01, q11, q10, col)

func _commit(st):
    var mi = MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = mat_v
    add_child(mi)
    return mi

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

func _range(node, dist):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist
    for ch in node.get_children():
        _range(ch, dist)

func _label(parent, pos, size):
    var l = Label.new()
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    parent.add_child(l)
    return l

func _button(parent, rect, text, size):
    var box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    parent.add_child(box)
    var l = Label.new()
    l.text = text
    l.size = rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", size)
    box.add_child(l)
    return l

func _build_road():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var m = pts.size()
    var asph = Color(0.14, 0.14, 0.15)
    var line = Color(0.92, 0.92, 0.85)
    var red = Color(0.85, 0.15, 0.15)
    var white = Color(0.95, 0.95, 0.95)
    for i in range(m):
        var j = (i + 1) % m
        var w0 = hwv[i]
        var w1 = hwv[j]
        _band(st, i, j, -w0, w0, -w1, w1, 0.02, asph)
        _band(st, i, j, -w0 + 0.2, -w0 + 0.45, -w1 + 0.2, -w1 + 0.45, 0.03, line)
        _band(st, i, j, w0 - 0.45, w0 - 0.2, w1 - 0.45, w1 - 0.2, 0.03, line)
        if w0 > 4.5 and w1 > 4.5:
            var kc = red
            if int(sarr[i] / 3.0) % 2 == 1:
                kc = white
            _band(st, i, j, w0, w0 + 0.9, w1, w1 + 0.9, 0.04, kc)
            _band(st, i, j, -w0 - 0.9, -w0, -w1 - 0.9, -w1, 0.04, kc)
        if int(sarr[i] / 6.0) % 2 == 0:
            _band(st, i, j, -0.1, 0.1, -0.1, 0.1, 0.03, line)
    _commit(st)

func _build_ground():
    var m = MeshInstance3D.new()
    var pl = PlaneMesh.new()
    pl.size = Vector2(3000.0, 3000.0)
    m.mesh = pl
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.3, 0.4, 0.2)
    m.material_override = mat
    m.position = _w(Vector2(350.0, 270.0), -0.03)
    add_child(m)

func _gantry():
    var a = _at(0.0)
    var hw = hwv[a[2]]
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var cells = 12
    for r in range(2):
        for c in range(cells):
            var t0l = -hw + (2.0 * hw) * float(c) / float(cells)
            var t1l = -hw + (2.0 * hw) * float(c + 1) / float(cells)
            var col = Color(0.05, 0.05, 0.05)
            if (r + c) % 2 == 0:
                col = Color(0.95, 0.95, 0.95)
            var pa = _at(float(r) - 1.0)
            var pb = _at(float(r))
            var q0 = _w(_off(pa[0], pa[1], t0l), 0.05)
            var q1 = _w(_off(pa[0], pa[1], t1l), 0.05)
            var q2 = _w(_off(pb[0], pb[1], t1l), 0.05)
            var q3 = _w(_off(pb[0], pb[1], t0l), 0.05)
            _tri(st, q0, q1, q2, col)
            _tri(st, q0, q2, q3, col)
    _commit(st)
    for sd in [-1.0, 1.0]:
        var c = _off(a[0], a[1], sd * (hw + 1.6))
        _box(Vector3(0.8, 7.0, 0.8), _w(c, 3.5), -a[1], Color(0.9, 0.9, 0.9))
    _box(Vector3(2.0 * (hw + 1.6), 1.6, 0.6), _w(a[0], 7.4), -a[1], Color(0.1, 0.1, 0.12))
    var l = Label3D.new()
    l.text = "START / FINISH"
    l.font_size = 90
    l.pixel_size = 0.014
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.modulate = Color(1.0, 0.95, 0.6)
    l.outline_size = 14
    l.outline_modulate = Color(0, 0, 0, 1)
    l.position = _w(a[0], 9.5)
    add_child(l)

func _gates():
    for k in range(1, 8):
        var sg = total_len * float(k) / 8.0
        if sg > g0 - 20.0 and sg < g1 + 20.0:
            continue
        var a = _at(sg)
        var hw = hwv[a[2]]
        var mat = StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color(1.0, 0.85, 0.1)
        for sd in [-1.0, 1.0]:
            var c = _off(a[0], a[1], sd * (hw + 1.4))
            var post = _box(Vector3(0.6, 6.0, 0.6), _w(c, 3.0), -a[1], Color(1, 1, 1))
            post.material_override = mat
        var beam = _box(Vector3(2.0 * (hw + 1.4), 0.8, 0.6), _w(a[0], 6.2), -a[1], Color(1, 1, 1))
        beam.material_override = mat
        gate_s.append(sg)
        gate_mats.append(mat)

func _make_ai():
    var vm = [34.0, 36.0, 32.0]
    var lanes = [2.4, -2.4, 0.0]
    for i in range(3):
        var h = world._build_vehicle("car", rng)
        add_child(h)
        _range(h, 300.0)
        h.position = Vector3(TX, 0.0, 0.0)
        ais.append({"node": h, "s": 0.0, "lat": lanes[i], "lane": lanes[i], "v": 0.0, "vmax": vm[i], "finished": false})

func _place_ai(ai):
    var p = _at(ai["s"])
    ai["node"].position = _w(_off(p[0], p[1], ai["lat"]), 0.0)
    ai["node"].rotation.y = -p[1]

func _update_ai(delta):
    for ai in ais:
        var cur = _at(ai["s"])
        var vt = ai["vmax"]
        var k = curv[cur[2]]
        if k > 0.001:
            vt = min(vt, sqrt(14.0 / k))
        var k2 = curv[_at(ai["s"] + 30.0)[2]]
        if k2 > 0.001:
            vt = min(vt, sqrt(14.0 / k2) + 4.0)
        ai["v"] = move_toward(ai["v"], vt, 14.0 * delta)
        ai["s"] += ai["v"] * delta
        var target = ai["lane"]
        for o in obs_ai:
            var ds = fposmod(o["s"] - ai["s"], total_len)
            if ds < 40.0 and abs(target - o["lat"]) < o["half"] + 1.8:
                var sgn = 1.0
                if o["lat"] > 0.0:
                    sgn = -1.0
                target = o["lat"] + sgn * (o["half"] + 2.2)
                break
        var maxl = hwv[cur[2]] - 1.6
        target = clamp(target, -maxl, maxl)
        ai["lat"] = move_toward(ai["lat"], target, 4.5 * delta)
        _place_ai(ai)
        if not ai["finished"] and ai["s"] >= LAPS * total_len:
            ai["finished"] = true

func _track_player():
    var pp = main.pivot.global_position
    var q = Vector2(pp.x - TX, -pp.z)
    var m = pts.size()
    var best_i = p_idx
    var bd = 1.0e12
    for k in range(-10, 50):
        var i = (p_idx + k + m) % m
        var d = pts[i].distance_squared_to(q)
        if d < bd:
            bd = d
            best_i = i
    p_idx = best_i
    var cur = sarr[best_i]
    var ds = cur - p_prev_s
    if ds < -total_len * 0.5:
        ds += total_len
    elif ds > total_len * 0.5:
        ds -= total_len
    p_total += ds
    p_prev_s = cur

func _start_race():
    state = 1
    count_t = 3.99
    race_t = 0.0
    msg_t = 0.0
    var s0 = total_len - 14.0
    var a = _at(s0)
    main.pivot.global_position = _w(a[0], 0.0)
    main.pivot.rotation = Vector3(0, -a[1], 0)
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    main.health = 100.0
    main.fuel = 100.0
    main.nitro = 60.0
    p_idx = a[2]
    p_prev_s = sarr[p_idx]
    p_total = -14.0
    last_pos = main.pivot.global_position
    var back = main.pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    var offs = [8.0, 8.0, 16.0]
    for i in range(ais.size()):
        var ai = ais[i]
        ai["s"] = -14.0 - offs[i]
        ai["lat"] = ai["lane"]
        ai["v"] = 0.0
        ai["finished"] = false
        _place_ai(ai)
    main.set_process(false)

func _enter():
    Engine.set_meta("ox", TX)
    Engine.set_meta("trk", true)
    race._start_free()
    active = true
    _start_race()
    prog._toast("TRACK RACE - " + str(LAPS) + " LAPS", 3.0)

func _tick(delta):
    var pp = main.pivot.global_position
    if state != 1 and pp.distance_to(last_pos) > 25.0:
        _start_race()
        return
    last_pos = pp
    if msg_t > 0.0:
        msg_t -= delta
        if msg_t <= 0.0 and state == 2:
            msg_label.text = ""
    if state == 1:
        count_t -= delta
        var n = int(ceil(count_t))
        if n > 0:
            msg_label.text = str(n)
        else:
            state = 2
            race_t = 0.0
            main.set_process(true)
            msg_label.text = "GO!"
            msg_t = 0.8
    elif state == 2:
        race_t += delta
        main.fuel = 100.0
        _track_player()
        _update_ai(delta)
        if p_total >= LAPS * total_len:
            _finish()
    elif state == 3:
        _update_ai(delta)
    _hud()

func _finish():
    state = 3
    var rank = 1
    for ai in ais:
        if ai["finished"]:
            rank += 1
    var names = ["", "1st", "2nd", "3rd", "4th"]
    var c = [600, 350, 200, 100]
    var x = [200, 120, 70, 30]
    var i = min(rank, 4) - 1
    hud_pos.text = "POS " + str(rank) + "/" + str(ais.size() + 1)
    var txt = "FINISH! " + names[min(rank, 4)] + "\n" + _fmt(race_t)
    if best <= 0.0 or race_t < best:
        best = race_t
        _save_best()
        txt += "\nNEW BEST!"
    msg_label.text = txt
    msg_t = 0.0
    prog.add_coins(c[i])
    prog._toast("TRACK REWARD  +" + str(c[i]) + " COINS  +" + str(x[i]) + " XP", 5.0)
    prog.add_xp(x[i])

func _fmt(t):
    var mn = int(t / 60.0)
    var sc = t - mn * 60.0
    return str(mn) + ":" + ("%04.1f" % sc)

func _hud():
    var lap = clamp(int(floor(max(p_total, 0.0) / total_len)) + 1, 1, LAPS)
    hud_lap.text = "LAP " + str(lap) + "/" + str(LAPS)
    if state != 3:
        var rank = 1
        for ai in ais:
            if ai["s"] > p_total:
                rank += 1
        hud_pos.text = "POS " + str(rank) + "/" + str(ais.size() + 1)
    hud_time.text = _fmt(race_t)
    if best > 0.0:
        hud_best.text = "BEST " + _fmt(best)
    else:
        hud_best.text = ""
    var ls = fposmod(max(p_total, 0.0), total_len)
    for i in range(gate_s.size()):
        if ls >= gate_s[i] and p_total >= 0.0:
            gate_mats[i].albedo_color = Color(0.2, 1.0, 0.3)
        else:
            gate_mats[i].albedo_color = Color(1.0, 0.85, 0.1)

func _load_best():
    if FileAccess.file_exists(SAVE):
        var f = FileAccess.open(SAVE, FileAccess.READ)
        if f != null:
            var d = JSON.parse_string(f.get_as_text())
            if typeof(d) == TYPE_DICTIONARY:
                best = float(d.get("best", 0.0))

func _save_best():
    var f = FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify({"best": best}))

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 - 580.0, 820.0, 380.0, 120.0)
    _button(btn_root, rect_btn, "TRACK RACE", 44)
    hud_root = Control.new()
    hud_root.visible = false
    layer.add_child(hud_root)
    hud_lap = _label(hud_root, Vector2(56.0, 110.0), 36)
    hud_pos = _label(hud_root, Vector2(56.0, 152.0), 36)
    hud_best = _label(hud_root, Vector2(56.0, 194.0), 28)
    hud_time = _label(hud_root, Vector2(vp.x * 0.5 - 100.0, 130.0), 44)
    msg_label = _label(hud_root, Vector2(vp.x * 0.5 - 300.0, vp.y * 0.22), 72)
    rect_rst = Rect2(vp.x * 0.5 + 250.0, 56.0, 260.0, 70.0)
    _button(hud_root, rect_rst, "RESTART", 30)

func _input(event):
    if not inited or not prog.inited:
        return
    if not (event is InputEventScreenTouch and event.pressed):
        return
    if prog.garage_open:
        return
    var p = event.position
    if race.state == -1 and not race.credits_open:
        if rect_btn.has_point(p):
            get_viewport().set_input_as_handled()
            _enter()
    elif active and rect_rst.has_point(p):
        get_viewport().set_input_as_handled()
        _start_race()
