extends Node3D

const CYCLE = 900.0
const ANIMAL_TURN = 0.0
const COW = "res://Art/Animals/cow_asheraf/scene.gltf"
const DOG = "res://Art/Animals/dog_victory_mirosya/scene.gltf"
const SND = "res://Audio/SFX"
const STOP_NEG = [-112.0, -232.0]
const STOP_POS = [-128.0, -248.0]

var main
var race
var inited = false
var tod = 0.25
var raining = false
var festival = true
var rain_amt = 0.0
var env
var rain_node
var rain_snd
var lamp_mats = []
var sig_t = 0.0
var sig_state = 0
var vehicles = []
var crossers = []
var spots = []
var fest_root
var w = 12.0
var btn_rects = {}
var btn_labels = {}
var traffic_on = false

func _process(delta):
    if not inited:
        _setup()
        return
    _update_rain(delta)
    _update_time(delta)
    _update_signals(delta)
    var active = (race.state == 3 and main.get_node("Missions").active != 3)
    if active != traffic_on:
        _set_traffic(active)
    if traffic_on:
        _move_traffic(delta)
        _move_crossers(delta)
    rain_node.global_position = main.cam.global_position + Vector3(0, 12, 0)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    w = main.city_node.road_half
    for c in main.get_children():
        if c is WorldEnvironment:
            env = c.environment
    _make_rain()
    _make_headlights()
    _make_signals()
    _make_vehicles()
    _make_crossers()
    _make_festival()
    _make_ui()
    _set_traffic(false)

func _update_rain(delta):
    var target = 0.0
    if raining:
        target = 1.0
    rain_amt = move_toward(rain_amt, target, delta * 0.3)
    rain_node.emitting = rain_amt > 0.05
    main.grip_mult = 1.0 - 0.4 * rain_amt
    if rain_snd != null:
        if rain_amt > 0.05:
            if not rain_snd.playing:
                rain_snd.play()
            rain_snd.volume_db = -20.0 + 14.0 * rain_amt
        elif rain_snd.playing:
            rain_snd.stop()

func _update_time(delta):
    tod = fposmod(tod + delta / CYCLE, 1.0)
    var s = sin(tod * TAU)
    var d = clamp(s * 2.5 + 0.25, 0.0, 1.0)
    var elev = max(s * 70.0, 8.0)
    main.sun.rotation_degrees = Vector3(-elev, -35.0, 0.0)
    main.sun.light_energy = max(1.1 * d * (1.0 - 0.5 * rain_amt), 0.3)
    var sky = Color(0.02, 0.03, 0.08)
    if env != null:
        var day_sky = Color(0.55, 0.75, 0.95).lerp(Color(0.5, 0.52, 0.56), rain_amt)
        sky = Color(0.02, 0.03, 0.08).lerp(day_sky, d)
        if abs(s) < 0.25 and rain_amt < 0.5:
            sky = sky.lerp(Color(0.95, 0.5, 0.25), (1.0 - abs(s) * 4.0) * 0.5)
        env.background_color = sky
        env.ambient_light_color = Color(0.30, 0.33, 0.50).lerp(Color(0.8, 0.8, 0.85), d)
    for sp in spots:
        if d < 0.45:
            sp.light_energy = 16.0
        else:
            sp.light_energy = 0.0

func _update_signals(delta):
    sig_t = fposmod(sig_t + delta, 28.0)
    if sig_t < 14.0:
        sig_state = 0
    elif sig_t < 17.0:
        sig_state = 1
    else:
        sig_state = 2
    var c = Color(0.1, 1.0, 0.2)
    if sig_state == 1:
        c = Color(1.0, 0.85, 0.1)
    elif sig_state == 2:
        c = Color(1.0, 0.1, 0.1)
    for m in lamp_mats:
        m.albedo_color = c

func _make_rain():
    var p = CPUParticles3D.new()
    var m = BoxMesh.new()
    m.size = Vector3(0.02, 0.5, 0.02)
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.8, 0.85, 1.0, 0.5)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.material = mat
    p.mesh = m
    p.amount = 220
    p.lifetime = 0.6
    p.preprocess = 0.6
    p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    p.emission_box_extents = Vector3(25.0, 0.5, 25.0)
    p.direction = Vector3(0, -1, 0)
    p.spread = 2.0
    p.initial_velocity_min = 24.0
    p.initial_velocity_max = 28.0
    p.gravity = Vector3(0, -5.0, 0)
    p.emitting = false
    add_child(p)
    rain_node = p
    rain_snd = _sound(_find_sound(["rain"]), true, -14.0)

func _make_headlights():
    for x in [0.0]:
        var sp = SpotLight3D.new()
        sp.position = Vector3(x, 0.9, -2.2)
        sp.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
        sp.spot_range = 70.0
        sp.spot_angle = 55.0
        sp.light_energy = 0.0
        main.pivot.add_child(sp)
        spots.append(sp)

func _make_signals():
    var pts = [Vector3(w * 0.95, 5.6, -120.0), Vector3(-w * 0.95, 5.6, -240.0)]
    for p in pts:
        var m = MeshInstance3D.new()
        var s = SphereMesh.new()
        s.radius = 0.4
        s.height = 0.8
        m.mesh = s
        var mat = StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color(0.1, 1.0, 0.2)
        m.material_override = mat
        m.position = p
        add_child(m)
        lamp_mats.append(mat)

func _vbox(parent, size, pos, color):
    var m = MeshInstance3D.new()
    var b = BoxMesh.new()
    b.size = size
    m.mesh = b
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    m.position = pos
    parent.add_child(m)

func _wheels(parent, width, length):
    var cm = CylinderMesh.new()
    cm.top_radius = 0.4
    cm.bottom_radius = 0.4
    cm.height = 0.3
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.05, 0.05, 0.05)
    for sx in [-1.0, 1.0]:
        for sz in [-1.0, 1.0]:
            var m = MeshInstance3D.new()
            m.mesh = cm
            m.material_override = mat
            m.rotation_degrees = Vector3(0, 0, 90)
            m.position = Vector3(sx * width * 0.5, 0.4, sz * length * 0.32)
            parent.add_child(m)

func _build_vehicle(kind, rng):
    var fm = get_parent().get_node("Fleet").make(kind)
    if fm != null:
        return fm
    var h = Node3D.new()
    var col = Color.from_hsv(rng.randf(), 0.6, 0.85)
    var glass = Color(0.15, 0.2, 0.25)
    if kind == "car":
        _vbox(h, Vector3(1.8, 0.9, 4.2), Vector3(0, 0.75, 0), col)
        _vbox(h, Vector3(1.6, 0.7, 2.2), Vector3(0, 1.55, 0.2), glass)
        _wheels(h, 1.8, 4.2)
    elif kind == "bus":
        _vbox(h, Vector3(2.6, 3.0, 10.0), Vector3(0, 1.9, 0), Color(0.9, 0.45, 0.1))
        _vbox(h, Vector3(2.62, 0.9, 9.0), Vector3(0, 2.5, 0), glass)
        _wheels(h, 2.6, 10.0)
    else:
        _vbox(h, Vector3(1.4, 1.3, 2.4), Vector3(0, 0.95, 0), Color(0.95, 0.8, 0.1))
        _vbox(h, Vector3(1.5, 0.15, 1.6), Vector3(0, 1.75, -0.3), Color(0.1, 0.5, 0.2))
        _wheels(h, 1.4, 2.4)
    return h

func _make_vehicles():
    var rng = RandomNumberGenerator.new()
    rng.seed = 5
    var kinds = ["car", "bus", "rick", "car", "rick", "car"]
    for i in range(kinds.size()):
        var dir = -1.0
        if i % 2 == 1:
            dir = 1.0
        var kind = kinds[i]
        var holder = _build_vehicle(kind, rng)
        add_child(holder)
        var lane = w * 0.32
        if dir > 0.0:
            lane = -w * 0.32
        var row = floor(i / 2.0)
        var z = -20.0 - row * 70.0
        if dir > 0.0:
            z = -55.0 - row * 70.0
        holder.position = Vector3(lane, 0, z)
        if dir > 0.0:
            holder.rotation.y = PI
        var vlen = 4.5
        if kind == "bus":
            vlen = 10.0
        elif kind == "rick":
            vlen = 2.8
        vehicles.append({"node": holder, "dir": dir, "lane": lane, "speed": 0.0, "vmax": rng.randf_range(7.0, 13.0), "len": vlen})
        var offs = [0.0]
        if kind == "bus":
            offs = [-3.5, 0.0, 3.5]
        for o in offs:
            var pt = Node3D.new()
            pt.position = Vector3(0, 0, o)
            holder.add_child(pt)
            main.life_node.movers.append({"node": pt, "r": 1.0})

func _move_traffic(delta):
    for v in vehicles:
        var n = v["node"]
        var dir = v["dir"]
        var vlen = v["len"]
        var target = v["vmax"]
        if sig_state != 0:
            var lines = STOP_NEG
            if dir > 0.0:
                lines = STOP_POS
            for sz in lines:
                var dist = (sz - n.position.z) * dir
                if dist > 0.0 and dist < 28.0 + vlen * 0.5:
                    target = min(target, max(0.0, (dist - vlen * 0.5 - 2.0) * 0.6))
        for o in vehicles:
            if o["node"] != n and o["dir"] == dir:
                var gap = (o["node"].position.z - n.position.z) * dir - (o["len"] + vlen) * 0.5
                if gap < 14.0 and (o["node"].position.z - n.position.z) * dir > 0.0:
                    target = min(target, max(0.0, (gap - 3.0) * 0.8))
        v["speed"] = move_toward(v["speed"], target, 8.0 * delta)
        n.position.z += dir * v["speed"] * delta
        if dir < 0.0 and n.position.z < -995.0:
            n.position.z = _spawn_z(n, dir, 25.0)
        elif dir > 0.0 and n.position.z > 35.0:
            n.position.z = -985.0

func _set_traffic(on):
    traffic_on = on
    for v in vehicles:
        v["speed"] = 0.0
        if on:
            v["node"].position.x = v["lane"]
        else:
            v["node"].position.x = 5000.0
        v["node"].visible = on
    for c in crossers:
        c["state"] = 0
        c["t"] = randf_range(3.0, 8.0)
        c["node"].visible = on
        if on:
            c["dir"] = 1.0
            c["node"].position = Vector3(-w * 0.95, 0, randf_range(-900.0, -30.0))
        else:
            c["node"].position.x = 5000.0

func _make_crossers():
    var specs = [[COW, 2.2, 0.9, 1.2], [DOG, 1.1, 0.6, 2.5]]
    for sp in specs:
        if not ResourceLoader.exists(sp[0]):
            continue
        var inst = load(sp[0]).instantiate()
        var holder = _place(inst, sp[1], false)
        var ap = _play_first(inst)
        crossers.append({"node": holder, "ap": ap, "state": 0, "t": 5.0, "dir": 1.0, "speed": sp[3]})
        main.life_node.movers.append({"node": holder, "r": sp[2]})

func _move_crossers(delta):
    for c in crossers:
        var n = c["node"]
        var edge = w * 0.95
        n.rotation.y = ANIMAL_TURN
        if c["dir"] > 0.0:
            n.rotation.y += PI / 2.0
        else:
            n.rotation.y -= PI / 2.0
        if c["state"] == 0:
            c["t"] -= delta
            if c["t"] <= 0.0:
                c["state"] = 1
        else:
            n.position.x += c["dir"] * c["speed"] * delta
            if abs(n.position.x) >= edge:
                n.position.x = sign(n.position.x) * edge
                c["state"] = 0
                c["t"] = randf_range(8.0, 18.0)
                c["dir"] = -c["dir"]
                n.position.z = randf_range(-900.0, -30.0)
        if c["ap"] != null:
            if c["state"] == 1:
                c["ap"].speed_scale = 1.0
            else:
                c["ap"].speed_scale = 0.0

func _make_festival():
    fest_root = Node3D.new()
    add_child(fest_root)
    var rng = RandomNumberGenerator.new()
    rng.seed = 9
    var mesh = SphereMesh.new()
    mesh.radius = 0.2
    mesh.height = 0.4
    var mats = []
    for i in range(6):
        var m = StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.albedo_color = Color.from_hsv(float(i) / 6.0, 0.85, 1.0)
        mats.append(m)
    for z in []:
        for i in range(17):
            var t = float(i) / 16.0
            var b = MeshInstance3D.new()
            b.mesh = mesh
            b.material_override = mats[rng.randi() % 6]
            b.position = Vector3(lerp(-(w + 2.0), w + 2.0, t), 7.5 - 1.5 * sin(t * PI), z)
            fest_root.add_child(b)

func _btn(layer, key, text, rect):
    var box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    layer.add_child(box)
    var l = Label.new()
    l.text = text
    l.size = rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", 28)
    box.add_child(l)
    btn_rects[key] = rect
    btn_labels[key] = l

func _make_ui():
    var layer = CanvasLayer.new()
    layer.layer = 0
    add_child(layer)
    _btn(layer, "time", "TIME", Rect2(56.0, 490.0, 220.0, 60.0))
    _btn(layer, "rain", "RAIN: OFF", Rect2(56.0, 560.0, 220.0, 60.0))
    _btn(layer, "fest", "FESTIVAL: ON", Rect2(56.0, 630.0, 220.0, 60.0))

func _input(event):
    if not inited:
        return
    if race.state == -1 or race.credits_open:
        return
    if event is InputEventScreenTouch and event.pressed:
        var p = event.position
        if btn_rects["time"].has_point(p):
            tod = fposmod(tod + 0.25, 1.0)
        elif btn_rects["rain"].has_point(p):
            raining = not raining
            if raining:
                btn_labels["rain"].text = "RAIN: ON"
            else:
                btn_labels["rain"].text = "RAIN: OFF"
        elif btn_rects["fest"].has_point(p):
            festival = not festival
            fest_root.visible = festival
            if festival:
                btn_labels["fest"].text = "FESTIVAL: ON"
            else:
                btn_labels["fest"].text = "FESTIVAL: OFF"

func _sound(stream, loop, db):
    if stream == null:
        return null
    if loop and "loop" in stream:
        stream.loop = true
    var p = AudioStreamPlayer.new()
    p.stream = stream
    p.volume_db = db
    add_child(p)
    return p

func _find_sound(keys):
    var dir = DirAccess.open(SND)
    if dir == null:
        return null
    var names = []
    for f in dir.get_files():
        var n = f
        if n.ends_with(".import"):
            n = n.substr(0, n.length() - 7)
        elif n.ends_with(".remap"):
            n = n.substr(0, n.length() - 6)
        if n.ends_with(".mp3") or n.ends_with(".wav") or n.ends_with(".ogg"):
            if not names.has(n):
                names.append(n)
    for k in keys:
        for n in names:
            if n.to_lower().contains(k):
                return load(SND + "/" + n)
    return null

func _place(inst, target, by_height):
    var holder = Node3D.new()
    add_child(holder)
    holder.add_child(inst)
    var a = _bounds(inst)
    var m = max(a.size.x, a.size.z)
    if by_height:
        m = a.size.y
    var s = 1.0
    if m > 0.001:
        s = target / m
    var c = a.position + a.size / 2.0
    inst.scale = Vector3.ONE * s
    inst.position = Vector3(-c.x * s, -a.position.y * s, -c.z * s)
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

func _find_player(node):
    if node is AnimationPlayer:
        return node
    for ch in node.get_children():
        var r = _find_player(ch)
        if r != null:
            return r
    return null

func _play_first(inst):
    var ap = _find_player(inst)
    if ap == null:
        return null
    for nm in ap.get_animation_list():
        if nm != "RESET":
            var a = ap.get_animation(nm)
            a.loop_mode = Animation.LOOP_LINEAR
            ap.play(nm)
            return ap
    return ap

func _spawn_z(n, dir, z0):
    var z = z0
    for k in range(10):
        var ok = true
        for o in vehicles:
            if o["node"] != n and o["dir"] == dir and abs(o["node"].position.z - z) < 16.0:
                ok = false
                break
        if ok:
            return z
        z -= dir * 16.0
    return z
