extends Node3D

const MX = 14000.0

var main
var race
var prog
var metro
var wild
var inited = false
var t0 = 0.0
var layer
var exit_box
var exit_rect
var enter_box
var enter_rect
var stick_base
var stick_knob
var stick_c = Vector2(330.0, 850.0)
var walking = false
var char = null
var legs = []
var arms = []
var pos = Vector3.ZERO
var cyaw = 0.0
var cpitch = 0.35
var face = 0.0
var anim_t = 0.0
var move_idx = -1
var look_idx = -1
var move_vec = Vector2.ZERO
var look_last = Vector2.ZERO
var vp = Vector2(2340.0, 1080.0)

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        metro = main.get_node("Metro")
        wild = main.get_node("Wild")
        vp = get_viewport().get_visible_rect().size
        _make_ui()
        inited = true
        return
    var ok = metro.active and race.state == 3 and not race.credits_open and not prog.garage_open
    exit_box.visible = ok and not walking and not bool(Engine.get_meta("walk", false)) and abs(main.speed) < 2.5
    enter_box.visible = walking
    stick_base.visible = walking
    stick_knob.visible = walking
    if walking:
        if not ok:
            _end_walk(false)
            return
        _walk_tick(delta)

func _make_ui():
    layer = CanvasLayer.new()
    layer.layer = 7
    add_child(layer)
    exit_rect = Rect2(vp.x * 0.5 - 190.0, 130.0, 380.0, 90.0)
    enter_rect = Rect2(vp.x - 400.0, 60.0, 360.0, 100.0)
    exit_box = _label_box("EXIT CAR", exit_rect, 34)
    enter_box = _label_box("ENTER CAR", enter_rect, 34)
    stick_c = Vector2(vp.x * 0.14, vp.y * 0.78)
    stick_base = TextureRect.new()
    stick_base.texture = _circle_tex(128, Color(1, 1, 1, 0.22))
    stick_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    stick_base.size = Vector2(240.0, 240.0)
    stick_base.position = stick_c - Vector2(120.0, 120.0)
    stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(stick_base)
    stick_knob = TextureRect.new()
    stick_knob.texture = _circle_tex(128, Color(1, 1, 1, 0.55))
    stick_knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    stick_knob.size = Vector2(100.0, 100.0)
    stick_knob.position = stick_c - Vector2(50.0, 50.0)
    stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(stick_knob)
    exit_box.visible = false
    enter_box.visible = false
    stick_base.visible = false
    stick_knob.visible = false

func _label_box(text, rect, fsize):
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
    l.add_theme_font_size_override("font_size", fsize)
    box.add_child(l)
    return box

func _circle_tex(n, col):
    var img = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
    var c = (n - 1) * 0.5
    for y in range(n):
        for x in range(n):
            var d = sqrt((x - c) * (x - c) + (y - c) * (y - c))
            if d < c - 1.0:
                img.set_pixel(x, y, col)
            elif d < c:
                img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * 0.5))
    return ImageTexture.create_from_image(img)

func _input(event):
    if not inited:
        return
    if event is InputEventScreenTouch:
        var p = event.position
        if event.pressed:
            if not walking:
                if exit_box.visible and exit_rect.has_point(p):
                    get_viewport().set_input_as_handled()
                    _begin_walk()
                return
            if enter_rect.has_point(p):
                get_viewport().set_input_as_handled()
                if pos.distance_to(main.pivot.global_position) > 8.0:
                    prog._toast("GET CLOSER TO YOUR CAR", 2.0)
                else:
                    _end_walk(true)
                return
            if p.distance_to(stick_c) < 220.0 and move_idx == -1:
                move_idx = event.index
            elif p.x > vp.x * 0.45 and look_idx == -1:
                look_idx = event.index
                look_last = p
        else:
            if event.index == move_idx:
                move_idx = -1
                move_vec = Vector2.ZERO
                stick_knob.position = stick_c - Vector2(50.0, 50.0)
            if event.index == look_idx:
                look_idx = -1
    elif event is InputEventScreenDrag and walking:
        if event.index == move_idx:
            var d = event.position - stick_c
            if d.length() > 110.0:
                d = d.normalized() * 110.0
            move_vec = d / 110.0
            stick_knob.position = stick_c + d - Vector2(50.0, 50.0)
        elif event.index == look_idx:
            var dl = event.position - look_last
            look_last = event.position
            cyaw -= dl.x * 0.006
            cpitch = clamp(cpitch + dl.y * 0.004, -0.2, 1.2)

func _begin_walk():
    walking = true
    Engine.set_meta("walk", true)
    main.set_process(false)
    var pv = main.pivot
    pos = pv.global_position + pv.global_transform.basis.x * 2.6
    pos.y = max(_gh(pos.x - MX, pos.z), -0.8)
    cyaw = pv.rotation.y
    cpitch = 0.35
    face = cyaw
    move_idx = -1
    look_idx = -1
    move_vec = Vector2.ZERO
    _make_char()
    prog._toast("WALKING - EXPLORE ON FOOT", 2.5)

func _end_walk(restore):
    walking = false
    Engine.set_meta("walk", false)
    if char != null:
        char.queue_free()
        char = null
    legs.clear()
    arms.clear()
    if restore:
        main.set_process(true)

func _make_char():
    char = Node3D.new()
    add_child(char)
    var skin = Color(0.85, 0.65, 0.5)
    var shirt = Color(0.2, 0.45, 0.8)
    var pants = Color(0.15, 0.15, 0.2)
    _part(char, Vector3(0, 1.05, 0), Vector3(0.5, 0.65, 0.28), shirt)
    _part(char, Vector3(0, 1.58, 0), Vector3(0.3, 0.3, 0.3), skin)
    for sx in [-0.14, 0.14]:
        var piv = Node3D.new()
        piv.position = Vector3(sx, 0.75, 0)
        char.add_child(piv)
        _part(piv, Vector3(0, -0.37, 0), Vector3(0.2, 0.75, 0.22), pants)
        legs.append(piv)
    for sx in [-0.34, 0.34]:
        var piv2 = Node3D.new()
        piv2.position = Vector3(sx, 1.35, 0)
        char.add_child(piv2)
        _part(piv2, Vector3(0, -0.3, 0), Vector3(0.16, 0.6, 0.18), shirt)
        arms.append(piv2)

func _part(parent, p, s, col):
    var mi = MeshInstance3D.new()
    var bm = BoxMesh.new()
    bm.size = s
    mi.mesh = bm
    var m = StandardMaterial3D.new()
    m.albedo_color = col
    mi.material_override = m
    mi.position = p
    parent.add_child(mi)

func _gh(x, z):
    if wild.inited:
        return wild._h(x, z)
    return 0.0

func _walk_tick(delta):
    var f = Vector3(-sin(cyaw), 0.0, -cos(cyaw))
    var rt = Vector3(cos(cyaw), 0.0, -sin(cyaw))
    var mag = clamp(move_vec.length(), 0.0, 1.0)
    var mv = f * (-move_vec.y) + rt * move_vec.x
    var h0 = _gh(pos.x - MX, pos.z)
    var spd = 3.0
    if mag > 0.85:
        spd = 6.2
    if h0 < -0.45:
        spd *= 0.5
    if mag > 0.1 and mv.length() > 0.01:
        var dirm = mv.normalized()
        var step = dirm * spd * mag * delta
        var np = pos + step
        var h1 = _gh(np.x - MX, np.z)
        var slope = (h1 - h0) / max(step.length(), 0.001)
        if slope < 1.4 and h1 > -2.2:
            pos.x = np.x
            pos.z = np.z
        face = lerp_angle(face, atan2(-dirm.x, -dirm.z), clamp(10.0 * delta, 0.0, 1.0))
        anim_t += delta * spd * 1.6
    _push_out()
    var gh = max(_gh(pos.x - MX, pos.z), -0.8)
    pos.y = lerp(pos.y, gh, clamp(16.0 * delta, 0.0, 1.0))
    Engine.set_meta("walk_pos", pos)
    char.position = pos
    char.rotation.y = face
    var sw = sin(anim_t) * 0.8 * mag
    legs[0].rotation.x = sw
    legs[1].rotation.x = -sw
    arms[0].rotation.x = -sw * 0.8
    arms[1].rotation.x = sw * 0.8
    var head = pos + Vector3(0.0, 1.5, 0.0)
    var off = Vector3(sin(cyaw) * cos(cpitch), sin(cpitch), cos(cyaw) * cos(cpitch)) * 5.2
    var cp = head + off
    var cg = _gh(cp.x - MX, cp.z) + 0.6
    if cp.y < cg:
        cp.y = cg
    main.cam.global_position = cp
    main.cam.look_at(head, Vector3.UP)
    main.cam.fov = 78.0

func _push_out():
    var p = Vector2(pos.x, pos.z)
    for rc in main.city_node.obstacles:
        if abs(rc.position.x + rc.size.x * 0.5 - p.x) > 40.0 or abs(rc.position.y + rc.size.y * 0.5 - p.y) > 40.0:
            continue
        var g = rc.grow(0.45)
        if g.has_point(p):
            var dl = p.x - g.position.x
            var dr = g.end.x - p.x
            var dt = p.y - g.position.y
            var db = g.end.y - p.y
            var m = min(min(dl, dr), min(dt, db))
            if m == dl:
                p.x = g.position.x
            elif m == dr:
                p.x = g.end.x
            elif m == dt:
                p.y = g.position.y
            else:
                p.y = g.end.y
    pos.x = p.x
    pos.z = p.y
