extends Node3D

const SR = Vector3(-30000.0, 0.0, 0.0)

var main
var race
var prog
var fleet
var inited = false
var t0 = 0.0
var is_open = false
var was_game = false
var room
var turntable
var car_node = null
var view = 0
var cam_yaw = 0.6
var cam_pitch = 0.16
var drag_idx = -1
var root
var lbl_title
var lbl_info
var lbl_state
var lbl_coins
var lbl_msg
var act_label
var bars = {}
var rects = {}
var vp = Vector2(2340.0, 1080.0)

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        fleet = main.get_node("Fleet")
        if not fleet.inited or not prog.inited:
            return
        vp = get_viewport().get_visible_rect().size
        _make_room()
        _make_ui()
        inited = true
        return
    if not is_open:
        return
    race.credits_open = true
    fleet.cars_open = true
    root.visible = not prog.garage_open
    if drag_idx == -1:
        turntable.rotation.y += delta * 0.5
    var tgt = SR + Vector3(0.0, 0.9, 0.0)
    var cp = tgt + Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * 7.0
    main.cam.global_position = cp
    main.cam.look_at(tgt, Vector3.UP)
    main.cam.fov = 50.0
    lbl_coins.text = "COINS " + str(prog.coins)

func _slab(pos, size, col, rough, metal, glow):
    var mi = MeshInstance3D.new()
    var bm = BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var m = StandardMaterial3D.new()
    m.albedo_color = col
    m.roughness = rough
    m.metallic = metal
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    if glow:
        m.emission_enabled = true
        m.emission = col
        m.emission_energy_multiplier = 2.0
    mi.material_override = m
    mi.position = pos
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    room.add_child(mi)
    return mi

func _make_room():
    room = Node3D.new()
    room.position = SR
    room.visible = false
    add_child(room)
    _slab(Vector3(0, -0.1, 0), Vector3(34, 0.2, 34), Color(0.09, 0.09, 0.11), 0.3, 0.3, false)
    _slab(Vector3(0, 4, -17), Vector3(34, 8, 0.4), Color(0.13, 0.13, 0.16), 0.9, 0.0, false)
    _slab(Vector3(0, 4, 17), Vector3(34, 8, 0.4), Color(0.13, 0.13, 0.16), 0.9, 0.0, false)
    _slab(Vector3(-17, 4, 0), Vector3(0.4, 8, 34), Color(0.12, 0.12, 0.15), 0.9, 0.0, false)
    _slab(Vector3(17, 4, 0), Vector3(0.4, 8, 34), Color(0.12, 0.12, 0.15), 0.9, 0.0, false)
    _slab(Vector3(0, 8.1, 0), Vector3(34, 0.2, 34), Color(0.1, 0.1, 0.12), 0.9, 0.0, false)
    for k in range(5):
        _slab(Vector3(-12.0 + float(k) * 6.0, 7.9, 0), Vector3(0.6, 0.1, 28), Color(0.9, 0.95, 1.0), 0.5, 0.0, true)
    _slab(Vector3(0, 1.2, -16.7), Vector3(30, 0.15, 0.1), Color(0.1, 0.8, 1.0), 0.5, 0.0, true)
    _slab(Vector3(0, 3.2, -16.7), Vector3(30, 0.15, 0.1), Color(1.0, 0.2, 0.6), 0.5, 0.0, true)
    turntable = Node3D.new()
    room.add_child(turntable)
    var disc = MeshInstance3D.new()
    var cm = CylinderMesh.new()
    cm.top_radius = 3.6
    cm.bottom_radius = 3.6
    cm.height = 0.3
    disc.mesh = cm
    var dm = StandardMaterial3D.new()
    dm.albedo_color = Color(0.25, 0.25, 0.3)
    dm.roughness = 0.35
    dm.metallic = 0.6
    disc.material_override = dm
    disc.position = Vector3(0, 0.15, 0)
    turntable.add_child(disc)
    var ring = MeshInstance3D.new()
    var rm = CylinderMesh.new()
    rm.top_radius = 3.7
    rm.bottom_radius = 3.7
    rm.height = 0.06
    ring.mesh = rm
    var rmat = StandardMaterial3D.new()
    rmat.albedo_color = Color(0.1, 0.8, 1.0)
    rmat.emission_enabled = true
    rmat.emission = Color(0.1, 0.8, 1.0)
    rmat.emission_energy_multiplier = 2.5
    ring.material_override = rmat
    ring.position = Vector3(0, 0.3, 0)
    turntable.add_child(ring)
    var s1 = SpotLight3D.new()
    s1.light_energy = 8.0
    s1.spot_range = 25.0
    s1.spot_angle = 45.0
    room.add_child(s1)
    s1.look_at_from_position(room.global_position + Vector3(0, 7, 5), room.global_position + Vector3(0, 0.5, 0), Vector3.UP)
    var s2 = SpotLight3D.new()
    s2.light_energy = 5.0
    s2.spot_range = 25.0
    s2.spot_angle = 45.0
    room.add_child(s2)
    s2.look_at_from_position(room.global_position + Vector3(0, 6, -8), room.global_position + Vector3(0, 0.5, 0), Vector3.UP)
    var o = OmniLight3D.new()
    o.position = Vector3(0, 6, 0)
    o.light_energy = 1.2
    o.omni_range = 20.0
    room.add_child(o)

func _lab(pos, size, width):
    var l = Label.new()
    l.position = pos
    l.size = Vector2(width, size * 1.4)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", size)
    root.add_child(l)
    return l

func _btn(key, text, rect, fsize):
    var box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    root.add_child(box)
    var l = Label.new()
    l.text = text
    l.size = rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", fsize)
    box.add_child(l)
    rects[key] = rect
    return l

func _make_ui():
    var layer = CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    root = Control.new()
    root.visible = false
    layer.add_child(root)
    lbl_title = _lab(Vector2(vp.x * 0.5 - 450.0, 24.0), 64, 900.0)
    lbl_info = _lab(Vector2(vp.x * 0.5 - 600.0, 110.0), 30, 1200.0)
    lbl_state = _lab(Vector2(vp.x * 0.5 - 300.0, 160.0), 34, 600.0)
    lbl_coins = _lab(Vector2(vp.x - 460.0, 30.0), 38, 420.0)
    lbl_msg = _lab(Vector2(vp.x * 0.5 - 500.0, vp.y - 290.0), 28, 1000.0)
    _btn("back", "BACK", Rect2(40.0, 40.0, 260.0, 90.0), 38)
    _btn("prev", "<", Rect2(60.0, vp.y * 0.5 - 90.0, 140.0, 180.0), 70)
    _btn("next", ">", Rect2(vp.x - 200.0, vp.y * 0.5 - 90.0, 140.0, 180.0), 70)
    act_label = _btn("act", "SELECT", Rect2(vp.x - 520.0, vp.y - 170.0, 460.0, 120.0), 44)
    _btn("upg", "UPGRADES", Rect2(60.0, vp.y - 170.0, 460.0, 120.0), 40)
    var keys = ["SPEED", "ACCEL", "GRIP"]
    for i in range(3):
        var y = vp.y - 230.0 + float(i) * 56.0
        var l = Label.new()
        l.text = keys[i]
        l.position = Vector2(vp.x * 0.5 - 420.0, y - 6.0)
        l.add_theme_font_size_override("font_size", 28)
        root.add_child(l)
        var back = ColorRect.new()
        back.position = Vector2(vp.x * 0.5 - 260.0, y)
        back.size = Vector2(520.0, 22.0)
        back.color = Color(0, 0, 0, 0.5)
        root.add_child(back)
        var fill = ColorRect.new()
        fill.position = back.position
        fill.size = Vector2(300.0, 22.0)
        fill.color = Color(0.1, 0.8, 1.0, 0.95)
        root.add_child(fill)
        bars[keys[i]] = fill

func _bar(key, v):
    bars[key].size.x = 520.0 * clamp((v - 0.8) / 0.45, 0.05, 1.0)

func _refresh():
    lbl_title.text = fleet.TITLES[view]
    lbl_info.text = fleet.INFO[view]
    var b = fleet.bonus[view]
    _bar("SPEED", b["speed"])
    _bar("ACCEL", b["accel"])
    _bar("GRIP", b["grip"] * b["hand"])
    if view == fleet.sel:
        act_label.text = "SELECTED"
        lbl_state.text = "YOUR CAR"
    elif fleet.owned[view]:
        act_label.text = "SELECT"
        lbl_state.text = "OWNED"
    else:
        act_label.text = "BUY  " + str(fleet.PRICES[view])
        lbl_state.text = "PRICE " + str(fleet.PRICES[view])
    lbl_msg.text = fleet.msg.text

func _show_car():
    if car_node != null:
        car_node.queue_free()
        car_node = null
    var h = fleet._model(fleet.CARS[view])
    if h == null:
        h = MeshInstance3D.new()
        var bm = BoxMesh.new()
        bm.size = Vector3(1.9, 1.2, 4.4)
        h.mesh = bm
    turntable.add_child(h)
    h.position = Vector3(0, 0.3, 0)
    car_node = h
    if prog.paint_colors.size() > 0:
        prog._tint(h, prog.paint_colors[prog.paint_sel])

func open():
    if not inited or is_open:
        return
    is_open = true
    was_game = (race.state == 3)
    if was_game:
        Engine.set_meta("walk", true)
        Engine.set_meta("walk_pos", main.pivot.global_position)
        main.set_process(false)
    race.menu_root.visible = false
    race.credits_open = true
    fleet.cars_open = true
    room.visible = true
    root.visible = true
    view = fleet.sel
    _show_car()
    _refresh()

func close():
    is_open = false
    room.visible = false
    root.visible = false
    if car_node != null:
        car_node.queue_free()
        car_node = null
    fleet._close()
    race.menu_root.visible = (race.state == -1)
    if was_game:
        Engine.set_meta("walk", false)
        main.set_process(true)
    main.cam.fov = 78.0
    var pv = main.pivot
    main.cam.global_position = pv.global_position + pv.global_transform.basis * main.cam_off
    main.cam.look_at(pv.global_position + main.look_off, Vector3.UP)

func _input(event):
    if not inited or not is_open or prog.garage_open:
        return
    if event is InputEventScreenTouch:
        get_viewport().set_input_as_handled()
        var p = event.position
        if event.pressed:
            if rects["back"].has_point(p):
                close()
            elif rects["prev"].has_point(p):
                view = (view + fleet.CARS.size() - 1) % fleet.CARS.size()
                _show_car()
                _refresh()
            elif rects["next"].has_point(p):
                view = (view + 1) % fleet.CARS.size()
                _show_car()
                _refresh()
            elif rects["act"].has_point(p):
                fleet._buy(view)
                _refresh()
            elif rects["upg"].has_point(p):
                prog._open_garage()
            else:
                drag_idx = event.index
        elif event.index == drag_idx:
            drag_idx = -1
    elif event is InputEventScreenDrag:
        get_viewport().set_input_as_handled()
        if event.index == drag_idx:
            cam_yaw -= event.relative.x * 0.01
            cam_pitch = clamp(cam_pitch + event.relative.y * 0.004, 0.02, 0.6)
