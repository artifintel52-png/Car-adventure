extends Node3D

var main
var race
var prog
var mis
var town
var inited = false
var t0 = 0.0
var map_open = false
var sel = 0
var gps = -1
var btn_root
var rect_btn
var strip_root
var strip_x = 0.0
var strip_y0 = 450.0
var strip_h = 250.0
var player_dot
var gps_arrow
var gps_label
var map_root
var row_labels = []
var row_rects = []
var name_label
var info_label
var photo
var rect_travel
var rect_nav
var rect_clear
var rect_back
var photos = {}

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 3.5:
            return
        _setup()
        return
    if not mis.inited or not prog.inited:
        return
    var free = (race.state == 3)
    btn_root.visible = (free and mis.active < 0 and not map_open and not race.credits_open and not bool(Engine.get_meta("alur", false)) and not bool(Engine.get_meta("trk", false)) and not bool(Engine.get_meta("trf", false)) and not bool(Engine.get_meta("metro", false)))
    strip_root.visible = free
    gps_arrow.visible = (free and gps >= 0)
    gps_label.visible = gps_arrow.visible
    if free:
        _update_hud()

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    prog = main.get_node("Progress")
    mis = main.get_node("Missions")
    town = main.get_node("Town")
    _make_ui()
    _make_map_screen()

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

func _sy(z):
    var t = clamp((20.0 - z) / 1040.0, 0.0, 1.0)
    return strip_y0 + strip_h * (1.0 - t)

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 + 530.0, 56.0, 200.0, 70.0)
    _button(btn_root, rect_btn, "MAP", 30)
    strip_root = Control.new()
    layer.add_child(strip_root)
    strip_x = vp.x - 360.0
    var bar = ColorRect.new()
    bar.position = Vector2(strip_x - 4.0, strip_y0)
    bar.size = Vector2(8.0, strip_h)
    bar.color = Color(1, 1, 1, 0.3)
    strip_root.add_child(bar)
    for i in range(town.lm_z.size()):
        var t = ColorRect.new()
        t.size = Vector2(26.0, 5.0)
        t.position = Vector2(strip_x - 13.0, _sy(town.lm_z[i]) - 2.0)
        t.color = Color(0.3, 0.9, 1.0)
        strip_root.add_child(t)
    player_dot = ColorRect.new()
    player_dot.size = Vector2(16.0, 16.0)
    player_dot.color = Color(1, 1, 1)
    strip_root.add_child(player_dot)
    var pts = PackedVector2Array([Vector2(0, -62), Vector2(40, 0), Vector2(15, 0), Vector2(15, 52), Vector2(-15, 52), Vector2(-15, 0), Vector2(-40, 0)])
    gps_arrow = Polygon2D.new()
    gps_arrow.polygon = pts
    gps_arrow.color = Color(0.3, 0.7, 1.0)
    gps_arrow.scale = Vector2(0.45, 0.45)
    gps_arrow.position = Vector2(vp.x * 0.5 - 300.0, 250.0)
    layer.add_child(gps_arrow)
    gps_label = _label(layer, Vector2(vp.x * 0.5 - 470.0, 285.0), 26)

func _make_map_screen():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 3
    add_child(layer)
    map_root = Control.new()
    map_root.visible = false
    layer.add_child(map_root)
    var bg = ColorRect.new()
    bg.size = vp
    bg.color = Color(0.03, 0.04, 0.08, 0.97)
    map_root.add_child(bg)
    var t = _label(map_root, Vector2(120.0, 20.0), 52)
    t.text = "ALUR ROUTE MAP"
    var s = _label(map_root, Vector2(120.0, 84.0), 26)
    s.text = "From the marked point to Alur KSRTC Bus Stand: 1 km"
    for i in range(town.lm_names.size()):
        var r = Rect2(120.0, 135.0 + i * 92.0, 960.0, 82.0)
        row_rects.append(r)
        row_labels.append(_button(map_root, r, "", 30))
    photo = TextureRect.new()
    photo.position = Vector2(1150.0, 140.0)
    photo.size = Vector2(450.0, 700.0)
    photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    map_root.add_child(photo)
    name_label = _label(map_root, Vector2(1640.0, 140.0), 38)
    name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    name_label.size = Vector2(560.0, 100.0)
    info_label = _label(map_root, Vector2(1640.0, 300.0), 28)
    info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info_label.size = Vector2(560.0, 100.0)
    rect_travel = Rect2(1640.0, 600.0, 560.0, 100.0)
    rect_nav = Rect2(1640.0, 715.0, 560.0, 100.0)
    rect_clear = Rect2(1640.0, 830.0, 560.0, 70.0)
    rect_back = Rect2(1640.0, 940.0, 560.0, 100.0)
    _button(map_root, rect_travel, "TRAVEL HERE", 40)
    _button(map_root, rect_nav, "NAVIGATE (GPS)", 40)
    _button(map_root, rect_clear, "CLEAR GPS", 30)
    _button(map_root, rect_back, "BACK", 44)

func _photo(idx):
    if photos.has(idx):
        return photos[idx]
    var path = "res://Art/Photos/alur_" + str(idx) + ".jpg"
    var tex = null
    if ResourceLoader.exists(path):
        tex = load(path)
    photos[idx] = tex
    return tex

func _refresh():
    for i in range(town.lm_names.size()):
        row_labels[i].text = str(i + 1) + ".  " + town.lm_names[i] + "      " + str(int(-town.lm_z[i])) + " m"
        var box = row_labels[i].get_parent()
        if i == sel:
            box.color = Color(1.0, 0.85, 0.1, 0.45)
        else:
            box.color = Color(1, 1, 1, 0.25)
    name_label.text = town.lm_names[sel]
    var from_me = int(abs(main.pivot.global_position.z - town.lm_z[sel]))
    info_label.text = town.lm_info[sel] + "\n\nFrom the marked point: " + str(int(-town.lm_z[sel])) + " m\nFrom you: " + str(from_me) + " m"
    photo.texture = _photo(town.lm_photo[sel])

func _open_map():
    map_open = true
    race.credits_open = true
    main.set_process(false)
    map_root.visible = true
    _refresh()

func _close_map():
    map_open = false
    race.credits_open = false
    map_root.visible = false
    main.touches.clear()
    if race.state == 3:
        main.set_process(true)

func _travel(i):
    var z = min(town.lm_z[i] + 32.0, 0.0)
    main.pivot.global_position = Vector3(0, 0, z)
    main.pivot.rotation = Vector3.ZERO
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    var back = main.pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    prog._toast("TRAVELLED TO " + town.lm_names[i], 2.5)

func _update_hud():
    var pp = main.pivot.global_position
    player_dot.position = Vector2(strip_x - 8.0, _sy(pp.z) - 8.0)
    if gps >= 0:
        var tz = town.lm_z[gps]
        var loc = main.pivot.global_transform.basis.inverse() * (Vector3(0, 0, tz) - pp)
        gps_arrow.rotation = atan2(loc.x, -loc.z)
        var d = abs(pp.z - tz)
        gps_label.text = town.lm_short[gps] + "  " + str(int(d)) + " m"
        if d < 25.0:
            prog._toast("ARRIVED: " + town.lm_names[gps], 3.0)
            gps = -1

func _input(event):
    if not inited or not mis.inited:
        return
    if prog.garage_open or mis.board_open:
        return
    if map_open:
        get_viewport().set_input_as_handled()
    if not (event is InputEventScreenTouch and event.pressed):
        return
    var p = event.position
    if map_open:
        if rect_back.has_point(p):
            _close_map()
            return
        if rect_travel.has_point(p):
            _travel(sel)
            _close_map()
            return
        if rect_nav.has_point(p):
            gps = sel
            prog._toast("GPS: " + town.lm_short[sel], 2.5)
            _close_map()
            return
        if rect_clear.has_point(p):
            gps = -1
            _refresh()
            return
        for i in range(row_rects.size()):
            if row_rects[i].has_point(p):
                sel = i
                _refresh()
                return
    elif race.state == 3 and not race.credits_open and mis.active < 0:
        if rect_btn.has_point(p):
            get_viewport().set_input_as_handled()
            _open_map()
