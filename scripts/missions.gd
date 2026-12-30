extends Node3D

const MIS_NAMES = ["DELIVERY", "TAXI", "TIME TRIAL", "POLICE CHASE"]
const MIS_INFO = ["carry a package across town", "pick up a passenger, ride smoothly", "hit all the gates before time runs out", "catch the fleeing car"]
const MIS_COINS = [250, 200, 300, 400]
const MIS_XP = [80, 70, 90, 120]
const SAVE = "user://missions.json"

var main
var race
var prog
var inited = false
var t0 = 0.0
var w = 12.0
var done = [false, false, false, false]
var active = -1
var points = []
var stage = 0
var timer_on = false
var time_left = 0.0
var limit = 40.0
var hp_start = 100.0
var board_open = false
var marker
var marker_mat
var chaser
var catch_t = 0.0
var chase_t = 0.0
var chase_dir = -1.0
var obj_label
var dist_label
var needle
var btn_root
var rect_btn
var board_root
var board_msg
var row_labels = []
var row_rects = []
var rect_cancel
var rect_back
var rng = RandomNumberGenerator.new()

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 1.0:
            return
        _setup()
        return
    if not prog.inited:
        return
    var st = race.state
    btn_root.visible = (st == 3 and not board_open and not prog.garage_open and not race.credits_open and not bool(Engine.get_meta("alur", false)) and not bool(Engine.get_meta("trk", false)) and not bool(Engine.get_meta("trf", false)) and not bool(Engine.get_meta("metro", false)))
    if active >= 0 and st != 3:
        _end()
    var on = active >= 0
    needle.visible = on
    dist_label.visible = on
    obj_label.visible = on
    if on and not board_open:
        _update_mission(delta)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    prog = main.get_node("Progress")
    w = main.city_node.road_half
    rng.randomize()
    _load()
    var cm = CylinderMesh.new()
    cm.top_radius = 1.6
    cm.bottom_radius = 1.6
    cm.height = 30.0
    marker_mat = StandardMaterial3D.new()
    marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    marker_mat.albedo_color = Color(1.0, 0.85, 0.1, 0.35)
    cm.material = marker_mat
    marker = MeshInstance3D.new()
    marker.mesh = cm
    marker.visible = false
    add_child(marker)
    chaser = _build_chaser()
    chaser.visible = false
    add_child(chaser)
    _make_ui()

func _load():
    if not FileAccess.file_exists(SAVE):
        return
    var f = FileAccess.open(SAVE, FileAccess.READ)
    if f == null:
        return
    var data = JSON.parse_string(f.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return
    var d = data.get("done", [false, false, false, false])
    for i in range(4):
        if i < d.size():
            done[i] = bool(d[i])

func _save():
    var f = FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify({"done": done}))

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

func _build_chaser():
    var h = Node3D.new()
    _vbox(h, Vector3(1.8, 0.9, 4.2), Vector3(0, 0.75, 0), Color(0.85, 0.1, 0.1))
    _vbox(h, Vector3(1.6, 0.7, 2.2), Vector3(0, 1.55, 0.2), Color(0.15, 0.2, 0.25))
    _vbox(h, Vector3(1.2, 0.15, 0.5), Vector3(0, 2.0, 0.2), Color(0.2, 0.4, 1.0))
    return h

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    obj_label = _label(layer, Vector2(56.0, 120.0), 34)
    dist_label = _label(layer, Vector2(vp.x * 0.5 - 40.0, 345.0), 32)
    needle = ColorRect.new()
    needle.size = Vector2(12.0, 90.0)
    needle.position = Vector2(vp.x * 0.5 - 6.0, 250.0)
    needle.pivot_offset = Vector2(6.0, 90.0)
    needle.color = Color(1.0, 0.85, 0.1, 0.9)
    needle.visible = false
    layer.add_child(needle)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 + 250.0, 56.0, 260.0, 70.0)
    _button(btn_root, rect_btn, "MISSIONS", 30)
    var glayer = CanvasLayer.new()
    glayer.layer = 3
    add_child(glayer)
    _make_board(glayer, vp)

func _make_board(layer, vp):
    board_root = Control.new()
    board_root.visible = false
    layer.add_child(board_root)
    var bg = ColorRect.new()
    bg.size = vp
    bg.color = Color(0.03, 0.04, 0.08, 0.96)
    board_root.add_child(bg)
    var t = _label(board_root, Vector2(200.0, 30.0), 64)
    t.text = "MISSIONS"
    for i in range(4):
        var y = 170.0 + i * 130.0
        row_labels.append(_label(board_root, Vector2(200.0, y + 14.0), 34))
        var r = Rect2(1600.0, y, 420.0, 100.0)
        row_rects.append(r)
        _button(board_root, r, "START", 40)
    board_msg = _label(board_root, Vector2(200.0, 720.0), 32)
    rect_cancel = Rect2(200.0, 800.0, 420.0, 100.0)
    _button(board_root, rect_cancel, "CANCEL MISSION", 32)
    rect_back = Rect2(vp.x * 0.5 - 160.0, 940.0, 320.0, 100.0)
    _button(board_root, rect_back, "BACK", 44)

func _refresh_board():
    for i in range(4):
        var s = MIS_NAMES[i] + " - " + MIS_INFO[i] + "   +" + str(MIS_COINS[i])
        if done[i]:
            s += "  (DONE)"
        row_labels[i].text = s

func _bmsg(text):
    board_msg.text = text

func _open_board():
    board_open = true
    race.credits_open = true
    main.set_process(false)
    board_root.visible = true
    board_msg.text = ""
    _refresh_board()

func _close_board():
    board_open = false
    race.credits_open = false
    board_root.visible = false
    main.touches.clear()
    if race.state == 3:
        main.set_process(true)

func _input(event):
    if not inited or not prog.inited:
        return
    if prog.garage_open:
        return
    if board_open:
        get_viewport().set_input_as_handled()
    if not (event is InputEventScreenTouch and event.pressed):
        return
    var p = event.position
    if board_open:
        if rect_back.has_point(p):
            _close_board()
            return
        if rect_cancel.has_point(p):
            if active >= 0:
                _end()
                prog._toast("Mission cancelled", 2.0)
            _close_board()
            return
        for i in range(4):
            if row_rects[i].has_point(p):
                _start(i)
                return
    elif race.state == 3 and not race.credits_open:
        if rect_btn.has_point(p):
            get_viewport().set_input_as_handled()
            _open_board()

func _start(i):
    if race.state != 3:
        _bmsg("Start missions from FREE ROAM")
        return
    if active >= 0:
        _end()
    var pp = main.pivot.global_position
    active = i
    stage = 0
    timer_on = false
    points = []
    marker.visible = true
    if i == 3:
        _start_chase(pp)
        _close_board()
        return
    var xl = w * 0.3
    if rng.randf() < 0.5:
        xl = -xl
    var zp = clamp(pp.z - 120.0, -700.0, -30.0)
    var dz = -1.0
    if zp < -450.0:
        dz = 1.0
    if i == 0 or i == 1:
        var zd = zp + dz * 350.0
        points = [Vector3(xl, 0, zp), Vector3(-xl, 0, zd)]
        var est = 14.0
        if i == 1:
            est = 12.0
        limit = 350.0 / est + 15.0
    else:
        for k in range(5):
            var sx = xl
            if k % 2 == 1:
                sx = -xl
            points.append(Vector3(sx, 0, zp + dz * 150.0 * k))
        limit = 45.0
    _close_board()

func _start_chase(pp):
    chase_t = 0.0
    catch_t = 0.0
    chase_dir = -1.0
    timer_on = true
    time_left = 60.0
    chaser.visible = true
    chaser.position = Vector3(0, 0, max(pp.z - 90.0, -940.0))
    marker_mat.albedo_color = Color(1.0, 0.15, 0.15, 0.35)

func _update_mission(delta):
    var pp = main.pivot.global_position
    if active == 3:
        _update_chase(delta, pp)
        return
    if timer_on:
        time_left -= delta
        if time_left <= 0.0:
            _fail("TIME UP - MISSION FAILED")
            return
    var tgt = points[stage]
    var d = Vector2(pp.x - tgt.x, pp.z - tgt.z).length()
    marker.position = Vector3(tgt.x, 15.0, tgt.z)
    if stage == points.size() - 1:
        marker_mat.albedo_color = Color(0.2, 1.0, 0.3, 0.35)
    else:
        marker_mat.albedo_color = Color(1.0, 0.85, 0.1, 0.35)
    _set_pointer(pp, tgt, d)
    var reach = 7.0
    if active == 2:
        reach = 9.0
    var slow_ok = (active == 2) or abs(main.speed) < 14.0
    if d < reach and slow_ok:
        _reached()
    if active >= 0:
        _update_text()

func _update_chase(delta, pp):
    time_left -= delta
    chase_t += delta
    var sp = 29.0 + 3.0 * sin(chase_t * 0.5)
    chaser.position.z += chase_dir * sp * delta
    if chaser.position.z < -960.0:
        chase_dir = 1.0
    elif chaser.position.z > 20.0:
        chase_dir = -1.0
    chaser.position.x = sin(chase_t * 0.8) * w * 0.35
    if chase_dir > 0.0:
        chaser.rotation.y = PI
    else:
        chaser.rotation.y = 0.0
    marker.position = Vector3(chaser.position.x, 15.0, chaser.position.z)
    var d = Vector2(pp.x - chaser.position.x, pp.z - chaser.position.z).length()
    _set_pointer(pp, chaser.position, d)
    marker.visible = d > 25.0
    if d < 9.0:
        catch_t += delta
    else:
        catch_t = max(0.0, catch_t - delta * 0.5)
    obj_label.text = "POLICE CHASE\nTIME " + ("%.1f" % time_left) + "   CATCH " + ("%.1f" % catch_t) + "/2.5"
    if catch_t >= 2.5:
        _win()
    elif time_left <= 0.0:
        _fail("THE SUSPECT ESCAPED")

func _set_pointer(pp, tgt, d):
    var loc = main.pivot.global_transform.basis.inverse() * (tgt - pp)
    needle.rotation = atan2(loc.x, -loc.z)
    dist_label.text = str(int(d)) + " m"

func _update_text():
    var s = MIS_NAMES[active] + "\n"
    if active == 0:
        if stage == 0:
            s += "Pick up the package (slow down)"
        else:
            s += "Deliver it!  TIME " + ("%.1f" % time_left)
    elif active == 1:
        if stage == 0:
            s += "Pick up the passenger (slow down)"
        else:
            s += "Drop off, drive smoothly  TIME " + ("%.1f" % time_left)
    else:
        if stage == 0:
            s += "Reach the start gate"
        else:
            s += "GATE " + str(stage) + "/" + str(points.size() - 1) + "  TIME " + ("%.1f" % time_left)
    obj_label.text = s

func _reached():
    stage += 1
    if stage >= points.size():
        _win()
        return
    if stage == 1:
        timer_on = true
        time_left = limit
        hp_start = main.health
        prog._toast("GO!", 1.5)
    else:
        prog._toast("GATE " + str(stage - 1) + " CLEARED", 1.5)

func _win():
    var c = MIS_COINS[active]
    var x = MIS_XP[active]
    var extra = ""
    if active == 1 and main.health >= hp_start - 5.0:
        c += 100
        extra = "  +100 SMOOTH RIDE"
    if not done[active]:
        done[active] = true
        c += 100
        extra += "  +100 FIRST TIME"
        _save()
    prog.add_coins(c)
    prog._toast("MISSION COMPLETE  +" + str(c) + " COINS  +" + str(x) + " XP" + extra, 5.0)
    prog.add_xp(x)
    _end()

func _fail(msg):
    prog._toast(msg, 4.0)
    _end()

func _end():
    active = -1
    timer_on = false
    marker.visible = false
    chaser.visible = false
    obj_label.text = ""
