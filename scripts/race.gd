extends Node3D

const FINISH_Z = -300.0
const CPS = [-60.0, -120.0, -180.0, -240.0, -300.0]
const AI_SPEEDS = [34.0, 37.0]
const AI_LANES = [-6.0, 6.0]
const CAR = "res://Art/Cars/police_mike/scene.gltf"
const SND = "res://Audio/SFX"
const MUS = "res://Audio/Music"
const MAP_TOP = 20.0
const MAP_BOT = -340.0

var main
var inited = false
var state = -1
var count_t = 3.99
var last_n = 0
var race_t = 0.0
var best = 0.0
var next_cp = 0
var ais = []
var cp_mats = []
var msg_t = 0.0
var arch_root
var race_ui = []
var menu_root
var credits_root
var credits_label
var credits_open = false
var credits_y = 0.0
var ctrl_i = 3
var qual_i = 1
var ctrl_label
var qual_label
var time_label
var msg_label
var pos_label
var best_label
var sound_label
var rect_race
var rect_free
var rect_ctrl
var rect_qual
var rect_cred
var rect_back
var rect_restart
var rect_menu
var rect_sound
var rect_horn
var map_x = 0.0
var map_y0 = 0.0
var map_h = 0.0
var map_player
var map_ais = []
var map_cps = []
var engine
var screech
var crash
var horn
var beep
var coin
var click
var music
var prev_speed = 0.0
var crash_cd = 0.0
var muted = false

func _process(delta):
    if not inited:
        _setup()
        return
    if credits_open:
        credits_y -= 40.0 * delta
        credits_label.position = Vector2(120.0, credits_y)
    var pz = main.pivot.global_position.z
    crash_cd -= delta
    if state == 0:
        count_t -= delta
        var n = int(ceil(count_t))
        if n > 0:
            msg_label.text = str(n)
            if n != last_n:
                last_n = n
                _play(beep, 1.0)
        else:
            state = 1
            race_t = 0.0
            main.set_process(true)
            msg_label.text = "GO!"
            msg_t = 0.8
            _play(beep, 1.6)
    elif state == 1:
        race_t += delta
        _check_cp(pz)
        _move_ai(delta, pz)
    elif state == 2:
        _move_ai(delta, pz)
    if msg_t > 0.0:
        msg_t -= delta
        if msg_t <= 0.0 and state == 1:
            msg_label.text = ""
    time_label.text = "%.2f s" % race_t
    if state == 0 or state == 1:
        var rank = 1
        for a in ais:
            if a["node"].position.z < pz:
                rank += 1
        pos_label.text = "POS " + str(rank) + "/" + str(ais.size() + 1)
    _update_map(pz)
    _update_audio()

func _setup():
    inited = true
    main = get_parent()
    _load_best()
    arch_root = Node3D.new()
    add_child(arch_root)
    _make_arches()
    _make_ai()
    _make_audio()
    _make_ui()
    _show_menu()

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
            arch_root.add_child(post)
        var beam = MeshInstance3D.new()
        var bb = BoxMesh.new()
        bb.size = Vector3(16.6, 0.8, 0.6)
        beam.mesh = bb
        beam.material_override = mat
        beam.position = Vector3(0, 6.2, z)
        arch_root.add_child(beam)

func _make_ai():
    var scn = load(CAR)
    if scn == null:
        return
    for i in range(AI_SPEEDS.size()):
        var holder = Node3D.new()
        add_child(holder)
        holder.position = Vector3(AI_LANES[i], 0, 6.0)
        var inst = scn.instantiate()
        inst.transform = Transform3D(main.car_base_basis, Vector3.ZERO)
        holder.add_child(inst)
        var wz = main.get_node_or_null("Wheels")
        if wz != null:
            wz.rig(inst, main.car_base_basis.inverse(), "police", null)
        ais.append({"node": holder, "speed": 0.0, "vmax": AI_SPEEDS[i], "lane": AI_LANES[i], "finished": false})
        main.life_node.movers.append({"node": holder, "r": 1.6})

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

func _find_sound(folder, keys):
    var dir = DirAccess.open(folder)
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
                return load(folder + "/" + n)
    return null

func _make_audio():
    engine = _sound(_find_sound(SND, ["engine_rev", "rev", "engine"]), true, -10.0)
    screech = _sound(_find_sound(SND, ["screech", "tire", "skid"]), false, -6.0)
    crash = _sound(_find_sound(SND, ["crash", "impact"]), false, 0.0)
    horn = _sound(_find_sound(SND, ["horn"]), false, -3.0)
    beep = _sound(_find_sound(SND, ["countdown", "beep"]), false, -3.0)
    coin = _sound(_find_sound(SND, ["coin"]), false, -3.0)
    click = _sound(_find_sound(SND, ["click", "button"]), false, -3.0)
    music = _sound(_find_sound(MUS, [""]), true, -14.0)
    if music != null:
        music.play()

func _play(p, pitch):
    if p != null:
        p.pitch_scale = pitch
        p.play()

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

func _dot(layer, color):
    var d = ColorRect.new()
    d.size = Vector2(16.0, 16.0)
    d.color = color
    layer.add_child(d)
    return d

func _map_y(z):
    var t = clamp((MAP_TOP - z) / (MAP_TOP - MAP_BOT), 0.0, 1.0)
    return map_y0 + map_h * (1.0 - t)

func _load_credits():
    var txt = "Credits file is missing."
    if FileAccess.file_exists("res://credits.txt"):
        var f = FileAccess.open("res://credits.txt", FileAccess.READ)
        if f != null:
            txt = f.get_as_text()
    return txt

func _make_credits(layer, vp):
    credits_root = Control.new()
    credits_root.visible = false
    layer.add_child(credits_root)
    var bg = ColorRect.new()
    bg.size = vp
    bg.color = Color(0, 0, 0, 0.92)
    credits_root.add_child(bg)
    credits_label = Label.new()
    credits_label.text = _load_credits()
    credits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    credits_label.size = Vector2(vp.x - 240.0, 100.0)
    credits_label.add_theme_font_size_override("font_size", 28)
    credits_root.add_child(credits_label)
    var head = ColorRect.new()
    head.size = Vector2(vp.x, 150.0)
    head.color = Color(0, 0, 0, 1)
    credits_root.add_child(head)
    var t = _label(credits_root, Vector2(vp.x * 0.5 - 150.0, 40.0), 72)
    t.text = "CREDITS"
    var foot = ColorRect.new()
    foot.position = Vector2(0, vp.y - 170.0)
    foot.size = Vector2(vp.x, 170.0)
    foot.color = Color(0, 0, 0, 1)
    credits_root.add_child(foot)
    rect_back = Rect2(vp.x * 0.5 - 160.0, vp.y - 150.0, 320.0, 110.0)
    _button(credits_root, rect_back, "BACK", 44)

func _make_ui():
    var layer = CanvasLayer.new()
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    var s = min(vp.x, vp.y) * 0.26
    var m = s * 0.2
    time_label = _label(layer, Vector2(vp.x * 0.5 - 100.0, 130.0), 44)
    pos_label = _label(layer, Vector2(56.0, 120.0), 40)
    best_label = _label(layer, Vector2(56.0, 175.0), 30)
    msg_label = _label(layer, Vector2(vp.x * 0.5 - 250.0, vp.y * 0.22), 72)
    race_ui.append(time_label)
    race_ui.append(pos_label)
    race_ui.append(best_label)
    rect_restart = Rect2(56.0, 230.0, 220.0, 70.0)
    rect_sound = Rect2(56.0, 320.0, 220.0, 70.0)
    rect_menu = Rect2(56.0, 410.0, 220.0, 70.0)
    rect_horn = Rect2(vp.x - s - m, m + s * 0.6 + 20.0, s, s * 0.6)
    _button(layer, rect_restart, "RESTART", 30)
    sound_label = _button(layer, rect_sound, "SOUND ON", 30)
    _button(layer, rect_menu, "MENU", 30)
    _button(layer, rect_horn, "HORN", 34)

    map_x = vp.x - 360.0
    map_y0 = 450.0
    map_h = 250.0
    var bar = ColorRect.new()
    bar.position = Vector2(map_x - 4.0, map_y0)
    bar.size = Vector2(8.0, map_h)
    bar.color = Color(1, 1, 1, 0.3)
    layer.add_child(bar)
    for z in CPS:
        var t = ColorRect.new()
        t.size = Vector2(30.0, 4.0)
        t.position = Vector2(map_x - 15.0, _map_y(z) - 2.0)
        t.color = Color(1.0, 0.85, 0.1)
        layer.add_child(t)
        map_cps.append(t)
        race_ui.append(t)
    for i in range(ais.size()):
        var c = Color(1.0, 0.3, 0.3)
        if i == 1:
            c = Color(0.3, 0.6, 1.0)
        var d = _dot(layer, c)
        map_ais.append(d)
        race_ui.append(d)
    map_player = _dot(layer, Color(1, 1, 1))
    _show_best()

    menu_root = Control.new()
    layer.add_child(menu_root)
    var dim = ColorRect.new()
    dim.size = vp
    dim.color = Color(0.02, 0.03, 0.06, 0.92)
    menu_root.add_child(dim)
    var title = _label(menu_root, Vector2(vp.x * 0.5 - 420.0, 160.0), 96)
    title.text = "CAR ADVENTURE B34"
    rect_race = Rect2(vp.x * 0.5 - 360.0, 450.0, 320.0, 140.0)
    rect_free = Rect2(vp.x * 0.5 + 40.0, 450.0, 320.0, 140.0)
    _button(menu_root, rect_race, "RACE", 44)
    _button(menu_root, rect_free, "FREE ROAM", 44)
    var x0 = vp.x * 0.5 - 640.0
    rect_ctrl = Rect2(x0, 640.0, 400.0, 140.0)
    rect_qual = Rect2(x0 + 440.0, 640.0, 400.0, 140.0)
    rect_cred = Rect2(x0 + 880.0, 640.0, 400.0, 140.0)
    ctrl_label = _button(menu_root, rect_ctrl, "CONTROLS\nWHEEL", 34)
    qual_label = _button(menu_root, rect_qual, "QUALITY\nMEDIUM", 34)
    _button(menu_root, rect_cred, "CREDITS", 34)
    _make_credits(layer, vp)

func _show_best():
    if best > 0.0:
        best_label.text = "BEST " + ("%.2f s" % best)
    else:
        best_label.text = ""

func _input(event):
    if not inited:
        return
    if credits_open:
        if event is InputEventScreenDrag:
            credits_y += event.relative.y
        elif event is InputEventScreenTouch and event.pressed:
            if rect_back.has_point(event.position):
                _play(click, 1.0)
                credits_open = false
                credits_root.visible = false
        return
    if event is InputEventScreenTouch and event.pressed:
        var p = event.position
        if state == -1:
            if rect_race.has_point(p):
                _play(click, 1.0)
                _start_race()
            elif rect_free.has_point(p):
                _play(click, 1.0)
                _start_free()
            elif rect_ctrl.has_point(p):
                _play(click, 1.0)
                var cn = ["BUTTONS", "TILT", "SLIDER", "WHEEL"]
                ctrl_i = (ctrl_i + 1) % 4
                main.set_ctrl(ctrl_i)
                ctrl_label.text = "CONTROLS\n" + cn[ctrl_i]
            elif rect_qual.has_point(p):
                _play(click, 1.0)
                var qn = ["LOW", "MEDIUM", "HIGH"]
                qual_i = (qual_i + 2) % 3
                main.set_quality(qual_i)
                qual_label.text = "QUALITY\n" + qn[qual_i]
            elif rect_cred.has_point(p):
                _play(click, 1.0)
                credits_open = true
                credits_y = 170.0
                credits_label.position = Vector2(120.0, credits_y)
                credits_root.visible = true
            return
        if rect_horn.has_point(p):
            _play(horn, 1.0)
        elif rect_restart.has_point(p):
            _play(click, 1.0)
            if state == 3:
                _place_car()
            else:
                _reset()
        elif rect_menu.has_point(p):
            _play(click, 1.0)
            _show_menu()
        elif rect_sound.has_point(p):
            muted = not muted
            AudioServer.set_bus_mute(0, muted)
            if muted:
                sound_label.text = "SOUND OFF"
            else:
                sound_label.text = "SOUND ON"

func _show_menu():
    state = -1
    Engine.set_meta("ox", 0.0)
    Engine.set_meta("alur", false)
    Engine.set_meta("trk", false)
    Engine.set_meta("trf", false)
    menu_root.visible = true
    main.set_process(false)
    msg_label.text = ""
    for a in ais:
        a["speed"] = 0.0

func _start_race():
    menu_root.visible = false
    arch_root.visible = true
    for a in ais:
        a["node"].visible = true
    for l in race_ui:
        l.visible = true
    _reset()

func _start_free():
    menu_root.visible = false
    arch_root.visible = false
    for a in ais:
        a["node"].visible = false
        a["node"].position = Vector3(0, -50, 500)
    for l in race_ui:
        l.visible = false
    msg_label.text = ""
    state = 3
    _place_car()
    main.set_process(true)

func _place_car():
    main.pivot.global_position = Vector3(float(Engine.get_meta("ox", 0.0)), 0, 0)
    main.pivot.rotation = Vector3.ZERO
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    main.fuel = 100.0
    main.health = 100.0
    main.nitro = 60.0
    prev_speed = 0.0
    var back = main.pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)

func _reset():
    state = 0
    count_t = 3.99
    last_n = 0
    race_t = 0.0
    next_cp = 0
    for m in cp_mats:
        m.albedo_color = Color(1.0, 0.85, 0.1)
    for t in map_cps:
        t.color = Color(1.0, 0.85, 0.1)
    _place_car()
    for a in ais:
        a["node"].position = Vector3(a["lane"], 0, 6.0)
        a["speed"] = 0.0
        a["finished"] = false
    main.set_process(false)
    msg_label.text = ""

func _check_cp(pz):
    if next_cp >= CPS.size():
        return
    if pz <= CPS[next_cp]:
        cp_mats[next_cp].albedo_color = Color(0.2, 1.0, 0.3)
        map_cps[next_cp].color = Color(0.2, 1.0, 0.3)
        _play(coin, 1.0)
        next_cp += 1
        if next_cp >= CPS.size():
            _finish()
        else:
            msg_label.text = "CHECKPOINT " + str(next_cp) + "/" + str(CPS.size() - 1)
            msg_t = 1.0

func _finish():
    state = 2
    _play(coin, 1.4)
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

func _move_ai(delta, pz):
    for a in ais:
        var n = a["node"]
        var diff = n.position.z - pz
        var boost = 0.0
        if diff > 10.0:
            boost = min(diff * 0.1, 4.0)
        elif diff < -10.0:
            boost = max(diff * 0.05, -3.0)
        if n.position.z <= FINISH_Z - 40.0:
            a["speed"] = move_toward(a["speed"], 0.0, 12.0 * delta)
        else:
            a["speed"] = move_toward(a["speed"], a["vmax"] + boost, 14.0 * delta)
        n.position.z -= a["speed"] * delta
        if not a["finished"] and n.position.z <= FINISH_Z:
            a["finished"] = true

func _update_map(pz):
    map_player.position = Vector2(map_x - 8.0, _map_y(pz) - 8.0)
    for i in range(ais.size()):
        map_ais[i].position = Vector2(map_x - 8.0, _map_y(ais[i]["node"].position.z) - 8.0)

func _update_audio():
    if state == -1:
        if engine != null and engine.playing:
            engine.stop()
        return
    var spd = abs(main.speed)
    if engine != null:
        if not engine.playing:
            engine.play()
        engine.pitch_scale = 0.7 + spd / 38.0 * 1.5
        engine.volume_db = -14.0 + clamp(spd / 38.0, 0.0, 1.0) * 10.0
    if screech != null:
        if main.drifting and state != 0:
            if not screech.playing:
                screech.play()
        elif screech.playing:
            screech.stop()
    if state != 0:
        var drop = prev_speed - main.speed
        if drop > 3.0 and prev_speed > 6.0 and crash_cd <= 0.0:
            _play(crash, 1.0)
            crash_cd = 0.5
    prev_speed = main.speed

func _load_best():
    if FileAccess.file_exists("user://best.txt"):
        var f = FileAccess.open("user://best.txt", FileAccess.READ)
        if f != null:
            best = float(f.get_as_text())

func _save_best():
    var f = FileAccess.open("user://best.txt", FileAccess.WRITE)
    if f != null:
        f.store_string(str(best))
