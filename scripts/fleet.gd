extends Node3D

const SAVE = "user://fleet.json"
const REG = {
    "police": {"path": "res://Art/Cars/police_mike/scene.gltf", "len": 4.5},
    "jeep": {"path": "res://Art/Cars/jeep/scene.gltf", "len": 4.2},
    "sedan": {"path": "res://Art/Cars/sedan/scene.gltf", "len": 4.7},
    "sports": {"path": "res://Art/Cars/sports/scene.gltf", "len": 4.4},
    "hatchback": {"path": "res://Art/Cars/hatchback/scene.gltf", "len": 3.9},
    "muscle": {"path": "res://Art/Cars/muscle/scene.gltf", "len": 4.8},
    "rickshaw": {"path": "res://Art/Traffic/rickshaw/scene.gltf", "len": 2.8},
    "bus": {"path": "res://Art/Traffic/bus/scene.gltf", "len": 10.5},
    "truck": {"path": "res://Art/Traffic/truck/scene.gltf", "len": 11.0},
    "tractor": {"path": "res://Art/Traffic/tractor/scene.gltf", "len": 4.2},
    "bike": {"path": "res://Art/Traffic/bike/scene.gltf", "len": 2.0},
    "van": {"path": "res://Art/Traffic/van/scene.gltf", "len": 5.0},
    "taxi": {"path": "res://Art/Traffic/taxi/scene.gltf", "len": 4.5}
}
const CARS = ["police", "hatchback", "jeep", "sedan", "muscle", "sports"]
const TITLES = ["POLICE CRUISER", "CITY HATCHBACK", "OFFROAD JEEP", "FAMILY SEDAN", "MUSCLE CAR", "SPORTS CAR"]
const PRICES = [0, 400, 600, 900, 1400, 1800]
const INFO = ["balanced starter car", "+10% acceleration, +8% handling, -5% top speed", "+15% grip, -20% crash damage, -5% top speed", "+8% top speed, +5% grip", "+12% top speed, +20% acceleration, -10% handling", "+18% top speed, +12% acceleration, -5% grip"]

var main
var prog
var race
var reg_ok = false
var inited = false
var t0 = 0.0
var turn = {}
var rng = RandomNumberGenerator.new()
var ymin_cache = {}
var skip_flat = false
var lower = {"sedan": 0.0}
var owned = [true, false, false, false, false, false]
var sel = 0
var orig = []
var holder = null
var cars_open = false
var btn_root
var rect_btn
var cars_root
var head
var msg
var row_labels = []
var row_btns = []
var row_rects = []
var rect_back
var bonus = [
    {"speed": 1.0, "accel": 1.0, "grip": 1.0, "brake": 1.0, "dmg": 1.0, "hand": 1.0},
    {"speed": 0.95, "accel": 1.1, "grip": 1.0, "brake": 1.0, "dmg": 1.0, "hand": 1.08},
    {"speed": 0.95, "accel": 1.0, "grip": 1.15, "brake": 1.0, "dmg": 0.8, "hand": 1.0},
    {"speed": 1.08, "accel": 1.0, "grip": 1.05, "brake": 1.0, "dmg": 1.0, "hand": 1.0},
    {"speed": 1.12, "accel": 1.2, "grip": 1.0, "brake": 1.0, "dmg": 1.0, "hand": 0.9},
    {"speed": 1.18, "accel": 1.12, "grip": 0.95, "brake": 1.0, "dmg": 1.0, "hand": 1.0}
]

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 3.0:
            return
        main = get_parent()
        prog = main.get_node("Progress")
        race = main.get_node("Race")
        if not prog.inited:
            return
        _setup()
        return
    btn_root.visible = (race.state == -1 and not race.credits_open and not prog.garage_open and not cars_open)

func _setup():
    inited = true
    _ensure()
    for ch in main.car.get_children():
        orig.append(ch)
    _load()
    _make_ui()
    _apply_selection()
    prog._apply_stats()

func _ensure():
    if reg_ok:
        return
    reg_ok = true
    rng.seed = 7
    turn["police"] = 0.0
    turn["jeep"] = 0.0
    turn["sedan"] = 3.14159
    turn["sports"] = 0.0
    turn["hatchback"] = 3.14159
    turn["muscle"] = 0.0
    turn["rickshaw"] = 0.0
    turn["bus"] = 3.14159
    turn["truck"] = 0.0
    turn["tractor"] = 0.0
    turn["bike"] = 0.0
    turn["van"] = 0.0
    turn["taxi"] = 0.0

func is_police():
    return sel == 0

func apply_bonus():
    var m = get_parent()
    var b = bonus[sel]
    m.speed_mult *= b["speed"]
    m.accel_mult *= b["accel"]
    m.tire_mult *= b["grip"]
    m.brake_mult *= b["brake"]
    m.dmg_mult *= b["dmg"]
    m.handling_mult *= b["hand"]

func make(kind):
    _ensure()
    var kinds = {"car": ["sedan", "hatchback", "taxi", "jeep", "sports", "muscle"], "pickup": ["van", "jeep"], "taxi": ["taxi"], "rick": ["rickshaw"], "bus": ["bus"], "truck": ["truck"], "van": ["van"], "bike": ["bike"], "tractor": ["tractor"]}
    if not kinds.has(kind):
        return null
    var cands = []
    for n in kinds[kind]:
        if ResourceLoader.exists(REG[n]["path"]):
            cands.append(n)
    if cands.size() == 0:
        return null
    return _model(cands[rng.randi() % cands.size()])

func _model(nm):
    var info = REG[nm]
    var scn = load(info["path"])
    if scn == null:
        return null
    var inst = scn.instantiate()
    var acc = []
    skip_flat = (nm == "sedan")
    _lb(inst, Transform3D.IDENTITY, acc)
    if acc.size() == 0:
        inst.queue_free()
        return null
    var box = acc[0]
    for b in acc:
        box = box.merge(b)
    var longest = max(box.size.x, box.size.z)
    var s = 1.0
    if longest > 0.001:
        s = info["len"] / longest
    var c = box.position + box.size * 0.5
    var h = Node3D.new()
    var wrap = Node3D.new()
    var sc = Node3D.new()
    h.add_child(wrap)
    wrap.add_child(sc)
    sc.add_child(inst)
    sc.scale = Vector3.ONE * s
    var ybase = box.position.y
    if nm in ["sedan"]:
        ybase = _ground_y(inst, box, ybase)
    sc.position = Vector3(-c.x * s, -ybase * s - float(lower.get(nm, 0.0)), -c.z * s)
    var yaw = PI
    if box.size.x > box.size.z:
        yaw = PI * 0.5
    wrap.rotation.y = yaw + turn[nm]
    _range(h, 200.0)
    _gloss(inst)
    var wz = get_parent().get_node_or_null("Wheels")
    if wz != null:
        wz.rig(h, Basis.IDENTITY, nm, null)
    return h

func _lb(node, xf, acc):
    var t = xf
    if node is Node3D:
        t = xf * node.transform
    if node is MeshInstance3D and node.mesh != null:
        var bb0 = node.get_aabb()
        if skip_flat and bb0.size.y < 0.03 * max(bb0.size.x, bb0.size.z):
            node.visible = false
        else:
            acc.append(t * bb0)
    for ch in node.get_children():
        _lb(ch, t, acc)

func _range(node, dist_end):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist_end
    for ch in node.get_children():
        _range(ch, dist_end)

func _apply_selection():
    for ch in main.car.get_children():
        if not orig.has(ch):
            ch.queue_free()
    if holder != null:
        holder.queue_free()
        holder = null
    for o in orig:
        o.visible = (sel == 0)
    _fit_len()
    if sel == 0:
        return
    var h = _model(CARS[sel])
    if h == null:
        for o in orig:
            o.visible = true
        return
    h.transform = Transform3D(main.car_base_basis.inverse(), Vector3.ZERO)
    main.car.add_child(h)
    holder = h

func _load():
    if not FileAccess.file_exists(SAVE):
        return
    var f = FileAccess.open(SAVE, FileAccess.READ)
    if f == null:
        return
    var d = JSON.parse_string(f.get_as_text())
    if typeof(d) != TYPE_DICTIONARY:
        return
    var o = d.get("owned", [])
    for i in range(6):
        if i < o.size():
            owned[i] = bool(o[i])
    owned[0] = true
    sel = clamp(int(d.get("sel", 0)), 0, 5)
    if not owned[sel]:
        sel = 0

func _save():
    var f = FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify({"owned": owned, "sel": sel}))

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

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 - 600.0, 950.0, 380.0, 110.0)
    _button(btn_root, rect_btn, "CARS", 44)
    var glayer = CanvasLayer.new()
    glayer.layer = 3
    add_child(glayer)
    cars_root = Control.new()
    cars_root.visible = false
    glayer.add_child(cars_root)
    var bg = ColorRect.new()
    bg.size = vp
    bg.color = Color(0.03, 0.04, 0.08, 0.96)
    cars_root.add_child(bg)
    head = _label(cars_root, Vector2(200.0, 30.0), 64)
    for i in range(CARS.size()):
        var y = 150.0 + i * 105.0
        row_labels.append(_label(cars_root, Vector2(200.0, y + 22.0), 28))
        var r = Rect2(1560.0, y, 520.0, 84.0)
        row_rects.append(r)
        row_btns.append(_button(cars_root, r, "", 32))
    msg = _label(cars_root, Vector2(200.0, 800.0), 30)
    rect_back = Rect2(vp.x * 0.5 - 160.0, 940.0, 320.0, 100.0)
    _button(cars_root, rect_back, "BACK", 44)

func _refresh():
    head.text = "CARS      COINS " + str(prog.coins)
    for i in range(CARS.size()):
        row_labels[i].text = TITLES[i] + "   -   " + INFO[i]
        if i == sel:
            row_btns[i].text = "SELECTED"
        elif owned[i]:
            row_btns[i].text = "SELECT"
        else:
            row_btns[i].text = "BUY  " + str(PRICES[i])

func _open():
    cars_open = true
    race.credits_open = true
    cars_root.visible = false
    main.get_node("Showroom").open()
    msg.text = ""
    _refresh()

func _close():
    cars_open = false
    race.credits_open = false
    cars_root.visible = false

func _buy(i):
    if not owned[i]:
        if prog.coins < PRICES[i]:
            msg.text = "Not enough coins (need " + str(PRICES[i]) + ")"
            return
        prog.coins -= PRICES[i]
        prog.dirty = true
        owned[i] = true
    sel = i
    _save()
    prog._apply_stats()
    _apply_selection()
    msg.text = TITLES[i] + " selected"
    _refresh()

func _input(event):
    if not inited:
        return
    if prog.garage_open:
        return
    if cars_open:
        get_viewport().set_input_as_handled()
    if not (event is InputEventScreenTouch and event.pressed):
        return
    var p = event.position
    if cars_open:
        if rect_back.has_point(p):
            _close()
            return
        for i in range(row_rects.size()):
            if row_rects[i].has_point(p):
                _buy(i)
                return
    elif race.state == -1 and not race.credits_open:
        if rect_btn.has_point(p):
            get_viewport().set_input_as_handled()
            _open()

func _fit_len():
    var ln = 4.6
    if sel > 0:
        var info = REG[CARS[sel]]
        ln = info["len"]
    main._fit_fx(ln)

func _true_min(nm, inst, fallback):
    if ymin_cache.has(nm):
        return ymin_cache[nm]
    var ys = PackedFloat32Array()
    _collect_y(inst, Transform3D.IDENTITY, ys)
    var res = fallback
    if ys.size() > 100:
        ys.sort()
        res = ys[int(float(ys.size()) * 0.004)]
    ymin_cache[nm] = res
    return res

func _collect_y(node, xf, ys):
    var t = xf
    if node is Node3D:
        t = xf * node.transform
    if node is MeshInstance3D and node.mesh != null:
        for si in range(node.mesh.get_surface_count()):
            var arr = node.mesh.surface_get_arrays(si)
            var vs = arr[Mesh.ARRAY_VERTEX]
            if vs != null:
                for v in vs:
                    ys.append((t * v).y)
    for ch in node.get_children():
        _collect_y(ch, t, ys)

func _ground_y(inst, box, fallback):
    var out = []
    _wheel_bottoms(inst, Transform3D.IDENTITY, box, out)
    if out.size() >= 2:
        var m = out[0]
        for v in out:
            m = min(m, v)
        return m
    return _true_min("sedan", inst, fallback)

func _wheel_bottoms(node, xf, box, out):
    var t = xf
    if node is Node3D:
        t = xf * node.transform
    if node is MeshInstance3D and node.mesh != null and node.visible:
        var bb = t * node.get_aabb()
        var big = max(box.size.x, box.size.z)
        var sy = bb.size.y
        var hmax = max(bb.size.x, bb.size.z)
        var hmin = min(bb.size.x, bb.size.z)
        if sy > big * 0.06 and sy < big * 0.22 and hmax > sy * 0.75 and hmax < sy * 1.3 and hmin < sy * 0.7 and bb.position.y < box.position.y + box.size.y * 0.35:
            out.append(bb.position.y)
    for ch in node.get_children():
        _wheel_bottoms(ch, t, box, out)

func _gloss(node):
    if node is MeshInstance3D and node.mesh != null:
        for i in range(node.mesh.get_surface_count()):
            var m = node.get_active_material(i)
            if m is StandardMaterial3D:
                var nm = String(m.resource_name).to_lower()
                if nm.contains("body") or nm.contains("paint") or nm.contains("car"):
                    m.clearcoat_enabled = true
                    m.clearcoat = 1.0
                    m.clearcoat_roughness = 0.08
                    m.metallic = max(m.metallic, 0.35)
                    m.roughness = min(m.roughness, 0.35)
                    var kit = get_parent().get_node_or_null("EnvKit")
                    if kit != null and kit.coat != null:
                        m.next_pass = kit.coat
    for ch in node.get_children():
        _gloss(ch)
