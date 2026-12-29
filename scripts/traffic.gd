extends Node3D

const RX = 8000.0
const LANES = 4
const LANE_W = 3.8
const HW = 7.6
const SEG_LEN = 200.0
const NSEG = 8
const SAVE = "user://traffic.json"

var main
var race
var prog
var world
var inited = false
var t0 = 0.0
var rng = RandomNumberGenerator.new()
var active = false
var state = 0
var count_t = 0.0
var dist = 0.0
var score = 0
var bonus = 0
var combo = 0
var combo_t = 0.0
var best = 0
var lat_v = 0.0
var start_z = 0.0
var last_hp = 100.0
var segs = []
var props = []
var lamps = []
var signs = []
var vehs = []
var ground
var gmat
var gcol = Color(0.28, 0.42, 0.2)
var biome = 0
var msg_t = 0.0
var pop_t = 0.0
var btn_root
var rect_btn
var rect_rst
var hud_root
var hud_score
var hud_dist
var hud_best
var hud_combo
var msg_label
var pop_label

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 5.0:
            return
        _setup()
        return
    if not prog.inited:
        return
    btn_root.visible = (race.state == -1 and not race.credits_open and not prog.garage_open)
    var on = bool(Engine.get_meta("trf", false)) and race.state == 3
    if on != active:
        active = on
        if not on:
            _leave()
    hud_root.visible = on
    if on:
        _tick(delta)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    prog = main.get_node("Progress")
    world = main.get_node("World")
    rng.seed = 202
    _make_road()
    _make_ground()
    _make_props()
    _make_lamps()
    _make_signs()
    _make_vehicles()
    _load_best()
    _make_ui()
    for v in vehs:
        v["node"].position.x = 99999.0
    for p in props:
        p["node"].position.x = 99999.0

func _rect(st, x0, x1, z0, z1, y, col):
    var a = Vector3(x0, y, z0)
    var b = Vector3(x1, y, z0)
    var c = Vector3(x1, y, z1)
    var d = Vector3(x0, y, z1)
    for tri in [[a, b, c], [a, c, d]]:
        for v in tri:
            st.set_normal(Vector3.UP)
            st.set_color(col)
            st.add_vertex(v)

func _bx(parent, size, pos, col):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = col
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    return m

func _cyl(parent, pos, r, hgt, col):
    var m = MeshInstance3D.new()
    var c = CylinderMesh.new()
    c.top_radius = r
    c.bottom_radius = r
    c.height = hgt
    m.mesh = c
    var mat = StandardMaterial3D.new()
    mat.albedo_color = col
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    return m

func _sph(parent, pos, r, col, scl):
    var m = MeshInstance3D.new()
    var s = SphereMesh.new()
    s.radius = r
    s.height = r * 2.0
    m.mesh = s
    var mat = StandardMaterial3D.new()
    mat.albedo_color = col
    m.material_override = mat
    m.position = pos
    m.scale = scl
    parent.add_child(m)
    return m

func _cone(parent, pos, r, hgt, col):
    var m = MeshInstance3D.new()
    var c = CylinderMesh.new()
    c.top_radius = 0.0
    c.bottom_radius = r
    c.height = hgt
    m.mesh = c
    var mat = StandardMaterial3D.new()
    mat.albedo_color = col
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    return m

func _range(node, dist_end):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist_end
    for ch in node.get_children():
        _range(ch, dist_end)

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

func _make_road():
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var asph = Color(0.16, 0.16, 0.18)
    var shoulder = Color(0.42, 0.42, 0.4)
    var line = Color(0.93, 0.93, 0.88)
    var h = SEG_LEN * 0.5
    _rect(st, -HW, HW, -h, h, 0.02, asph)
    _rect(st, HW, HW + 2.2, -h, h, 0.02, shoulder)
    _rect(st, -HW - 2.2, -HW, -h, h, 0.02, shoulder)
    _rect(st, HW - 0.25, HW - 0.1, -h, h, 0.03, line)
    _rect(st, -HW + 0.1, -HW + 0.25, -h, h, 0.03, line)
    for k in range(1, LANES):
        var x = -HW + LANE_W * float(k)
        var z = -h
        while z < h:
            _rect(st, x - 0.1, x + 0.1, z, z + 3.0, 0.03, line)
            z += 12.0
    var mesh = st.commit()
    var mat = StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.roughness = 1.0
    var rmat = StandardMaterial3D.new()
    rmat.albedo_color = Color(0.7, 0.72, 0.75)
    for i in range(NSEG):
        var seg = Node3D.new()
        add_child(seg)
        var mi = MeshInstance3D.new()
        mi.mesh = mesh
        mi.material_override = mat
        seg.add_child(mi)
        for sd in [-1.0, 1.0]:
            var rail = MeshInstance3D.new()
            var b = BoxMesh.new()
            b.size = Vector3(0.3, 0.7, SEG_LEN)
            rail.mesh = b
            rail.material_override = rmat
            rail.position = Vector3(sd * (HW + 2.4), 0.5, 0.0)
            seg.add_child(rail)
        seg.position = Vector3(RX, 0.0, 100.0 - float(i) * SEG_LEN)
        segs.append(seg)

func _make_ground():
    ground = MeshInstance3D.new()
    var pl = PlaneMesh.new()
    pl.size = Vector2(4000.0, 4000.0)
    ground.mesh = pl
    gmat = StandardMaterial3D.new()
    gmat.albedo_color = gcol
    ground.material_override = gmat
    ground.position = Vector3(RX, -0.05, -400.0)
    add_child(ground)

func _make_props():
    for i in range(70):
        var h = Node3D.new()
        add_child(h)
        var vs = []
        var v0 = Node3D.new()
        h.add_child(v0)
        _cyl(v0, Vector3(0, 1.5, 0), 0.35, 3.0, Color(0.4, 0.28, 0.15))
        _sph(v0, Vector3(0, 4.6, 0), 2.4, Color(0.2, 0.5, 0.2), Vector3.ONE)
        vs.append(v0)
        var v1 = Node3D.new()
        h.add_child(v1)
        _cyl(v1, Vector3(0, 2.0, 0), 0.5, 4.0, Color(0.25, 0.5, 0.25))
        _cyl(v1, Vector3(0.9, 2.8, 0), 0.3, 1.6, Color(0.25, 0.5, 0.25))
        vs.append(v1)
        var v2 = Node3D.new()
        h.add_child(v2)
        _cyl(v2, Vector3(0, 1.0, 0), 0.3, 2.0, Color(0.35, 0.25, 0.15))
        _cone(v2, Vector3(0, 4.5, 0), 2.0, 5.0, Color(0.12, 0.35, 0.2))
        _cone(v2, Vector3(0, 6.6, 0), 1.0, 1.4, Color(0.95, 0.97, 1.0))
        vs.append(v2)
        var v3 = Node3D.new()
        h.add_child(v3)
        _sph(v3, Vector3(0, 0.8, 0), 1.6, Color(0.5, 0.5, 0.48), Vector3(1.3, 0.8, 1.0))
        vs.append(v3)
        _range(h, 450.0)
        props.append({"node": h, "vars": vs})

func _prop_place(p, z):
    var side = 1.0
    if rng.randf() < 0.5:
        side = -1.0
    var n = p["node"]
    n.position = Vector3(RX + side * (HW + 5.0 + rng.randf() * 35.0), 0.0, z)
    n.rotation.y = rng.randf() * TAU
    var bi = _biome_at(-z)
    for k in range(4):
        p["vars"][k].visible = (k == bi)

func _biome_at(d):
    return int(floor(max(d, 0.0) / 1500.0)) % 4

func _make_lamps():
    var lm = StandardMaterial3D.new()
    lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lm.albedo_color = Color(1.0, 0.92, 0.65)
    for i in range(30):
        var h = Node3D.new()
        add_child(h)
        var side = 1.0
        if i % 2 == 1:
            side = -1.0
        _cyl(h, Vector3(0, 3.5, 0), 0.12, 7.0, Color(0.3, 0.3, 0.32))
        _bx(h, Vector3(1.8, 0.12, 0.12), Vector3(-side * 0.9, 7.0, 0), Color(0.3, 0.3, 0.32))
        var lamp = MeshInstance3D.new()
        var sp = SphereMesh.new()
        sp.radius = 0.3
        sp.height = 0.6
        lamp.mesh = sp
        lamp.material_override = lm
        lamp.position = Vector3(-side * 1.7, 6.9, 0)
        h.add_child(lamp)
        h.position = Vector3(RX + side * (HW + 3.0), 0.0, 30.0 - float(i) * 55.0)
        _range(h, 400.0)
        lamps.append(h)

func _make_signs():
    for i in range(2):
        var h = Node3D.new()
        add_child(h)
        for sd in [-1.0, 1.0]:
            _cyl(h, Vector3(sd * (HW + 2.6), 3.5, 0), 0.25, 7.0, Color(0.5, 0.5, 0.52))
        _bx(h, Vector3(2.0 * (HW + 2.6), 2.4, 0.3), Vector3(0, 6.4, 0), Color(0.1, 0.45, 0.25))
        var l = Label3D.new()
        l.text = "NEXT EXIT 5 KM"
        l.font_size = 80
        l.pixel_size = 0.02
        l.modulate = Color(1, 1, 1)
        l.outline_size = 10
        l.position = Vector3(0, 6.4, 0.25)
        h.add_child(l)
        h.position = Vector3(RX, 0.0, -250.0 - float(i) * 700.0)
        _range(h, 600.0)
        signs.append({"node": h, "label": l})

func _truck():
    var h = Node3D.new()
    var cabc = Color(0.8, 0.15, 0.12)
    if rng.randf() < 0.5:
        cabc = Color(0.15, 0.3, 0.75)
    var contc = Color(0.9, 0.9, 0.92)
    if rng.randf() < 0.4:
        contc = Color(0.7, 0.75, 0.8)
    _bx(h, Vector3(2.5, 2.6, 2.4), Vector3(0, 1.9, -4.2), cabc)
    _bx(h, Vector3(2.6, 3.2, 8.0), Vector3(0, 2.6, 1.3), contc)
    _bx(h, Vector3(2.4, 0.5, 10.6), Vector3(0, 0.7, 0.0), Color(0.12, 0.12, 0.13))
    var cm = CylinderMesh.new()
    cm.top_radius = 0.5
    cm.bottom_radius = 0.5
    cm.height = 0.4
    var wmat = StandardMaterial3D.new()
    wmat.albedo_color = Color(0.05, 0.05, 0.05)
    for sx in [-1.3, 1.3]:
        for wz in [-4.0, -1.0, 2.0, 5.0]:
            var w = MeshInstance3D.new()
            w.mesh = cm
            w.material_override = wmat
            w.rotation_degrees = Vector3(0, 0, 90)
            w.position = Vector3(sx, 0.5, wz)
            h.add_child(w)
    return h

func _make_vehicles():
    var spec = ["car", "taxi", "car", "van", "car", "pickup", "truck", "truck", "bus", "tractor", "bike", "car"]
    for i in range(spec.size()):
        var kind = spec[i]
        var h = null
        var ln = 4.5
        if kind == "truck":
            h = main.get_node("Fleet").make("truck")
            if h == null:
                h = _truck()
            ln = 11.0
        elif kind == "bus":
            h = world._build_vehicle("bus", rng)
            ln = 10.0
        else:
            h = main.get_node("Fleet").make(kind)
            if h == null:
                h = world._build_vehicle("car", rng)
        add_child(h)
        _range(h, 350.0)
        var offs = [0.0]
        if ln > 8.0:
            offs = [-ln * 0.33, 0.0, ln * 0.33]
        for o in offs:
            var pt = Node3D.new()
            pt.position = Vector3(0, 0, o)
            h.add_child(pt)
            main.life_node.movers.append({"node": pt, "r": 1.1})
        vehs.append({"node": h, "kind": kind, "lane": 0, "v": 15.0, "len": ln, "prev": -100.0})

func _free_lane(z, me):
    var order = [0, 1, 2, 3]
    order.shuffle()
    for ln in order:
        var ok = true
        for o in vehs:
            if o != me and o["lane"] == ln and abs(o["node"].position.z - z) < 40.0:
                ok = false
                break
        if ok:
            return ln
    return order[0]

func _respawn(v, z):
    var ln = _free_lane(z, v)
    v["lane"] = ln
    var kind = v["kind"]
    if kind == "truck":
        v["v"] = rng.randf_range(12.0, 18.0)
    elif kind == "bus":
        v["v"] = rng.randf_range(15.0, 20.0)
    elif kind == "tractor":
        v["v"] = rng.randf_range(7.0, 11.0)
    elif kind == "pickup":
        v["v"] = rng.randf_range(15.0, 22.0)
    else:
        v["v"] = rng.randf_range(17.0, 27.0)
    v["node"].position = Vector3(RX + (float(ln) - 1.5) * LANE_W, 0.0, z)
    v["prev"] = -100.0

func _reset_world():
    for i in range(segs.size()):
        segs[i].position.z = 100.0 - float(i) * SEG_LEN
    for i in range(props.size()):
        _prop_place(props[i], 40.0 - float(i) * 22.0)
    for i in range(lamps.size()):
        lamps[i].position.z = 30.0 - float(i) * 55.0
    for i in range(signs.size()):
        signs[i]["node"].position.z = -250.0 - float(i) * 700.0
    for i in range(vehs.size()):
        _respawn(vehs[i], -90.0 - float(i) * 45.0 - rng.randf_range(0.0, 15.0))

func _enter():
    Engine.set_meta("ox", RX)
    Engine.set_meta("trf", true)
    race._start_free()
    active = true
    world.tod = 0.22
    _start_run()
    prog._toast("TRAFFIC RACER - OVERTAKE CLOSE FOR COMBOS", 3.5)

func _start_run():
    state = 1
    count_t = 3.99
    dist = 0.0
    score = 0
    bonus = 0
    combo = 0
    combo_t = 0.0
    lat_v = 0.0
    msg_t = 0.0
    pop_t = 0.0
    start_z = 0.0
    biome = 0
    gcol = Color(0.28, 0.42, 0.2)
    main.pivot.global_position = Vector3(RX + LANE_W * 0.5, 0.0, 0.0)
    main.pivot.rotation = Vector3.ZERO
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    main.health = 100.0
    main.fuel = 100.0
    main.nitro = 60.0
    main.lock_turn = true
    main.cam_off = Vector3(0, 4.4, 9.5)
    main.look_off = Vector3(0, 1.0, -7.0)
    main.speed_mult = 1.5
    main.accel_mult = 1.3
    last_hp = 100.0
    _reset_world()
    main.cam.global_position = main.pivot.global_position + main.cam_off
    main.cam.look_at(main.pivot.global_position + main.look_off, Vector3.UP)
    msg_label.text = ""
    pop_label.text = ""
    main.set_process(false)

func _leave():
    state = 0
    main.lock_turn = false
    main.cam_off = Vector3(0, 2.2, 5.5)
    main.look_off = Vector3(0, 1.0, 0)
    prog._apply_stats()
    msg_label.text = ""
    for v in vehs:
        v["node"].position.x = 99999.0
    for p in props:
        p["node"].position.x = 99999.0

func _tick(delta):
    var pz = main.pivot.global_position.z
    if msg_t > 0.0:
        msg_t -= delta
        if msg_t <= 0.0 and state == 2:
            msg_label.text = ""
    if pop_t > 0.0:
        pop_t -= delta
        if pop_t <= 0.0:
            pop_label.text = ""
    if state == 1:
        count_t -= delta
        var n = int(ceil(count_t))
        if n > 0:
            msg_label.text = str(n)
        else:
            state = 2
            main.set_process(true)
            msg_label.text = "GO!"
            msg_t = 0.8
    elif state == 2:
        _lateral(delta)
        main.fuel = 100.0
        dist = max(0.0, start_z - pz)
        if combo_t > 0.0:
            combo_t -= delta
            if combo_t <= 0.0:
                combo = 0
        if main.health < last_hp - 0.1:
            combo = 0
            combo_t = 0.0
        last_hp = main.health
        _update_vehicles(delta, pz)
        score = int(dist / 10.0) + bonus
        if main.health <= 0.0:
            _over()
    elif state == 3:
        main.speed = move_toward(main.speed, 0.0, 25.0 * delta)
        _update_vehicles(delta, pz)
    _update_world(delta, pz)
    _hud()
    var fov_t = 68.0 + 24.0 * clamp(abs(main.speed) / 55.0, 0.0, 1.0)
    main.cam.fov = lerp(main.cam.fov, fov_t, clamp(4.0 * delta, 0.0, 1.0))

func _lateral(delta):
    var pv = main.pivot
    var lat = pv.global_position.x - RX
    var steer = main.steer_in
    var target_v = steer * 9.5
    if abs(steer) < 0.12:
        var best_c = 0.0
        var bd = 1.0e9
        for i in range(LANES):
            var c = (float(i) - 1.5) * LANE_W
            if abs(c - lat) < bd:
                bd = abs(c - lat)
                best_c = c
        target_v = clamp((best_c - lat) * 2.2, -3.0, 3.0)
    lat_v = move_toward(lat_v, target_v, 34.0 * delta)
    lat += lat_v * delta
    var lim = HW - 1.4
    if lat > lim:
        lat = lim
        lat_v = min(lat_v, 0.0)
    elif lat < -lim:
        lat = -lim
        lat_v = max(lat_v, 0.0)
    pv.global_position.x = RX + lat
    pv.rotation = Vector3.ZERO
    main.car.rotate_y(-lat_v / 9.5 * 0.12)

func _update_world(delta, pz):
    for sg in segs:
        if sg.position.z > pz + 300.0:
            sg.position.z -= SEG_LEN * float(NSEG)
    for p in props:
        if p["node"].position.z > pz + 60.0:
            _prop_place(p, p["node"].position.z - 1540.0)
    for l in lamps:
        if l.position.z > pz + 60.0:
            l.position.z -= 1650.0
    for sn in signs:
        var n = sn["node"]
        if n.position.z > pz + 60.0:
            n.position.z -= 1400.0
            sn["label"].text = "NEXT EXIT " + str(int(-n.position.z / 100.0) + 5) + " KM"
    biome = _biome_at(dist)
    var cols = [Color(0.28, 0.42, 0.2), Color(0.72, 0.62, 0.4), Color(0.9, 0.93, 0.96), Color(0.4, 0.38, 0.34)]
    gcol = gcol.lerp(cols[biome], clamp(delta * 0.8, 0.0, 1.0))
    gmat.albedo_color = gcol
    ground.position = Vector3(RX, -0.05, pz - 400.0)

func _update_vehicles(delta, pz):
    var px = main.pivot.global_position.x
    for v in vehs:
        var n = v["node"]
        n.position.z -= v["v"] * delta
        var dz = n.position.z - pz
        var prev = v["prev"]
        v["prev"] = dz
        if state == 2 and prev < 0.0 and dz >= 0.0 and prev > -30.0:
            var gap = abs(n.position.x - px) - 1.95
            if gap < 2.4 and main.hit_cd <= 0.0:
                combo += 1
                combo_t = 4.0
                var gain = 50 * combo
                bonus += gain
                _pop("NEAR MISS +" + str(gain))
        if dz > 70.0 or dz < -800.0:
            _respawn(v, pz - rng.randf_range(450.0, 700.0))

func _over():
    state = 3
    var c = int(score / 25)
    var x = int(score / 120)
    var txt = "GAME OVER\nSCORE " + str(score) + "\n" + ("%.2f" % (dist / 1000.0)) + " KM"
    if score > best:
        best = score
        _save_best()
        txt += "\nNEW BEST!"
    msg_label.text = txt
    msg_t = 0.0
    prog.add_coins(c)
    prog._toast("TRAFFIC REWARD  +" + str(c) + " COINS  +" + str(x) + " XP", 5.0)
    prog.add_xp(x)

func _hud():
    hud_score.text = "SCORE " + str(score)
    hud_dist.text = "DISTANCE " + ("%.2f" % (dist / 1000.0)) + " KM"
    hud_best.text = "BEST " + str(best)
    if combo >= 2 and state == 2:
        hud_combo.text = "COMBO x" + str(combo)
    else:
        hud_combo.text = ""

func _pop(text):
    pop_label.text = text
    pop_t = 1.3

func _load_best():
    if FileAccess.file_exists(SAVE):
        var f = FileAccess.open(SAVE, FileAccess.READ)
        if f != null:
            var d = JSON.parse_string(f.get_as_text())
            if typeof(d) == TYPE_DICTIONARY:
                best = int(d.get("best", 0))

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
    rect_btn = Rect2(vp.x * 0.5 - 190.0, 950.0, 380.0, 110.0)
    _button(btn_root, rect_btn, "TRAFFIC RACER", 38)
    hud_root = Control.new()
    hud_root.visible = false
    layer.add_child(hud_root)
    hud_score = _label(hud_root, Vector2(56.0, 110.0), 38)
    hud_dist = _label(hud_root, Vector2(56.0, 156.0), 30)
    hud_best = _label(hud_root, Vector2(56.0, 198.0), 28)
    hud_combo = _label(hud_root, Vector2(vp.x * 0.5 - 140.0, 120.0), 52)
    pop_label = _label(hud_root, Vector2(vp.x * 0.5 - 220.0, 210.0), 44)
    msg_label = _label(hud_root, Vector2(vp.x * 0.5 - 300.0, vp.y * 0.28), 72)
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
        _start_run()
