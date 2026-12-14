extends Node3D

const FINISH_Z = -300.0
const CPS = [-60.0, -120.0, -180.0, -240.0, -300.0]
const AI_SPEEDS = [29.0, 33.0]
const AI_LANES = [-3.5, 3.5]
const CAR = "res://Art/Cars/police_mike/scene.gltf"

var main
var inited = false
var state = 0
var count_t = 3.99
var race_t = 0.0
var best = 0.0
var next_cp = 0
var ais = []
var cp_mats = []
var msg_t = 0.0
var time_label
var msg_label
var pos_label
var best_label
var restart_rect

func _process(delta):
    if not inited:
        _setup()
        return
    var pz = main.pivot.global_position.z
    if state == 0:
        count_t -= delta
        var n = int(ceil(count_t))
        if n > 0:
            msg_label.text = str(n)
        else:
            state = 1
            race_t = 0.0
            main.set_process(true)
            msg_label.text = "GO!"
            msg_t = 0.8
    elif state == 1:
        race_t += delta
        _check_cp(pz)
        _move_ai(delta)
    else:
        _move_ai(delta)
    if msg_t > 0.0:
        msg_t -= delta
        if msg_t <= 0.0 and state == 1:
            msg_label.text = ""
    time_label.text = "%.2f s" % race_t
    if state < 2:
        var rank = 1
        for a in ais:
            if a["node"].position.z < pz:
                rank += 1
        pos_label.text = "POS " + str(rank) + "/" + str(ais.size() + 1)

func _setup():
    inited = true
    main = get_parent()
    _load_best()
    _make_arches()
    _make_ai()
    _make_ui()
    _reset()

func _make_arches():
    for z in CPS:
        var mat = StandardMaterial3D.new()
        mat.albedo_color = Color(1.0, 0.85, 0.1)
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        cp_mats.append(mat)
        for x in [-8.0, 8.0]:
            var post = MeshInstance3D.new()
            var b = BoxMesh.new()
            b.size = Vector3(0.6, 6.0, 0.6)
            post.mesh = b
            post.material_override = mat
            post.position = Vector3(x, 3.0, z)
            add_child(post)
        var beam = MeshInstance3D.new()
        var bb = BoxMesh.new()
        bb.size = Vector3(16.6, 0.8, 0.6)
        beam.mesh = bb
        beam.material_override = mat
        beam.position = Vector3(0, 6.2, z)
        add_child(beam)

func _make_ai():
    var scn = load(CAR)
    if scn == null:
        return
    for i in range(AI_SPEEDS.size()):
        var holder = Node3D.new()
        add_child(holder)
        var inst = scn.instantiate()
        inst.transform = Transform3D(main.car_base_basis, Vector3.ZERO)
        holder.add_child(inst)
        ais.append({"node": holder, "speed": 0.0, "vmax": AI_SPEEDS[i], "lane": AI_LANES[i], "finished": false})
        main.life_node.movers.append({"node": holder, "r": 1.6})

func _label(layer, pos, size):
    var l = Label.new()
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    layer.add_child(l)
    return l

func _make_ui():
    var layer = CanvasLayer.new()
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    time_label = _label(layer, Vector2(vp.x * 0.5 - 100.0, 130.0), 44)
    pos_label = _label(layer, Vector2(56.0, 120.0), 40)
    best_label = _label(layer, Vector2(56.0, 175.0), 30)
    msg_label = _label(layer, Vector2(vp.x * 0.5 - 250.0, vp.y * 0.22), 72)
    restart_rect = Rect2(56.0, 230.0, 220.0, 70.0)
    var box = ColorRect.new()
    box.position = restart_rect.position
    box.size = restart_rect.size
    box.color = Color(1, 1, 1, 0.25)
    layer.add_child(box)
    var l = Label.new()
    l.text = "RESTART"
    l.size = restart_rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", 30)
    box.add_child(l)
    _show_best()

func _show_best():
    if best > 0.0:
        best_label.text = "BEST " + ("%.2f s" % best)
    else:
        best_label.text = ""

func _input(event):
    if not inited:
        return
    if event is InputEventScreenTouch and event.pressed:
        if restart_rect.has_point(event.position):
            _reset()

func _reset():
    state = 0
    count_t = 3.99
    race_t = 0.0
    next_cp = 0
    for m in cp_mats:
        m.albedo_color = Color(1.0, 0.85, 0.1)
    main.pivot.global_position = Vector3(0, 0, 0)
    main.pivot.rotation = Vector3.ZERO
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    var back = main.pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    for a in ais:
        a["node"].position = Vector3(a["lane"], 0, 0)
        a["speed"] = 0.0
        a["finished"] = false
    main.set_process(false)
    msg_label.text = ""

func _check_cp(pz):
    if next_cp >= CPS.size():
        return
    if pz <= CPS[next_cp]:
        cp_mats[next_cp].albedo_color = Color(0.2, 1.0, 0.3)
        next_cp += 1
        if next_cp >= CPS.size():
            _finish()
        else:
            msg_label.text = "CHECKPOINT " + str(next_cp) + "/" + str(CPS.size() - 1)
            msg_t = 1.0

func _finish():
    state = 2
    var rank = 1
    for a in ais:
        if a["finished"]:
            rank += 1
    var names = ["", "1st", "2nd", "3rd"]
    var txt = "FINISH! " + names[rank] + "\n" + ("%.2f s" % race_t)
    if best <= 0.0 or race_t < best:
        best = race_t
        _save_best()
        txt += "\nNEW BEST!"
        _show_best()
    pos_label.text = "POS " + str(rank) + "/" + str(ais.size() + 1)
    msg_label.text = txt
    msg_t = 0.0

func _move_ai(delta):
    for a in ais:
        var n = a["node"]
        if n.position.z <= FINISH_Z - 40.0:
            a["speed"] = move_toward(a["speed"], 0.0, 12.0 * delta)
        else:
            a["speed"] = move_toward(a["speed"], a["vmax"], 10.0 * delta)
        n.position.z -= a["speed"] * delta
        if not a["finished"] and n.position.z <= FINISH_Z:
            a["finished"] = true

func _load_best():
    if FileAccess.file_exists("user://best.txt"):
        var f = FileAccess.open("user://best.txt", FileAccess.READ)
        if f != null:
            best = float(f.get_as_text())

func _save_best():
    var f = FileAccess.open("user://best.txt", FileAccess.WRITE)
    if f != null:
        f.store_string(str(best))
