extends Node3D

const MX = 14000.0
const PW = 480.0
const PH = 290.0
const TW = 64.0
const TH = 150.0
const GW = 160

var main
var race
var prog
var metro
var wild
var inited = false
var t0 = 0.0
var vp = Vector2(2340.0, 1080.0)
var bmin = Vector2.ZERO
var bmax = Vector2.ONE
var gh = 90
var img = null
var gen_row = 0
var gen_done = false
var layer
var panel
var mini_tex
var mini_ov
var tab
var tab_label
var slide = 0.0
var target = 0.0
var drag_idx = -1
var grab = 0.0
var moved = 0.0
var panel_idx = -1
var panel_start = Vector2.ZERO
var full_open = false
var full_layer
var full_tex
var full_ov
var full_rect = Rect2()
var close_rect = Rect2()
var clear_rect = Rect2()
var dist_label
var pin = null
var beacon = null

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
        if not metro.built or not wild.inited:
            return
        _setup()
        return
    if not gen_done:
        _gen_step()
    var ok = metro.active and race.state == 3 and not race.credits_open and not prog.garage_open
    var walking = bool(Engine.get_meta("walk", false))
    layer.visible = ok and not walking and not full_open
    full_layer.visible = full_open
    if full_open and not ok:
        _close_full()
    if drag_idx == -1:
        slide = move_toward(slide, target, 1500.0 * delta)
    _place()
    if layer.visible and slide > 1.0:
        mini_ov.queue_redraw()
    if full_open:
        full_ov.queue_redraw()
        dist_label.text = _dist_text()

func _setup():
    inited = true
    vp = get_viewport().get_visible_rect().size
    var n2 = metro.xs.size() - 1
    bmin = Vector2(metro.xs[0] - 250.0, min(metro.zs[0] - 250.0, -1300.0))
    bmax = Vector2(metro.xs[n2] + 2100.0, max(metro.zs[n2] + 250.0, 1400.0))
    gh = int(float(GW) * (bmax.y - bmin.y) / (bmax.x - bmin.x))
    img = Image.create_empty(GW, gh, false, Image.FORMAT_RGBA8)
    img.fill(Color(0.1, 0.12, 0.16, 1.0))
    _build_ui()

func _build_ui():
    layer = CanvasLayer.new()
    layer.layer = 9
    add_child(layer)
    panel = ColorRect.new()
    panel.size = Vector2(PW, PH)
    panel.color = Color(0, 0, 0, 0.6)
    layer.add_child(panel)
    mini_tex = TextureRect.new()
    mini_tex.position = Vector2(8.0, 8.0)
    mini_tex.size = Vector2(PW - 16.0, PH - 16.0)
    mini_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    mini_tex.stretch_mode = TextureRect.STRETCH_SCALE
    mini_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(mini_tex)
    mini_ov = Control.new()
    mini_ov.position = mini_tex.position
    mini_ov.size = mini_tex.size
    mini_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
    mini_ov.draw.connect(_draw_mini)
    panel.add_child(mini_ov)
    tab = ColorRect.new()
    tab.size = Vector2(TW, TH)
    tab.color = Color(0, 0, 0, 0.55)
    layer.add_child(tab)
    tab_label = Label.new()
    tab_label.size = tab.size
    tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tab_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    tab_label.add_theme_font_size_override("font_size", 56)
    tab_label.text = ">"
    tab.add_child(tab_label)
    full_layer = CanvasLayer.new()
    full_layer.layer = 12
    add_child(full_layer)
    var dim = ColorRect.new()
    dim.size = vp
    dim.color = Color(0, 0, 0, 0.82)
    full_layer.add_child(dim)
    var ar = (bmax.x - bmin.x) / (bmax.y - bmin.y)
    var fw = vp.x - 160.0
    var fh = fw / ar
    if fh > vp.y - 160.0:
        fh = vp.y - 160.0
        fw = fh * ar
    full_rect = Rect2((vp.x - fw) * 0.5, (vp.y - fh) * 0.5 + 20.0, fw, fh)
    full_tex = TextureRect.new()
    full_tex.position = full_rect.position
    full_tex.size = full_rect.size
    full_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    full_tex.stretch_mode = TextureRect.STRETCH_SCALE
    full_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
    full_layer.add_child(full_tex)
    full_ov = Control.new()
    full_ov.position = full_rect.position
    full_ov.size = full_rect.size
    full_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
    full_ov.draw.connect(_draw_full)
    full_layer.add_child(full_ov)
    close_rect = Rect2(vp.x - 150.0, 24.0, 110.0, 90.0)
    clear_rect = Rect2(vp.x - 400.0, 24.0, 230.0, 90.0)
    _btn(full_layer, "X", close_rect, 56)
    _btn(full_layer, "CLEAR", clear_rect, 36)
    dist_label = Label.new()
    dist_label.position = Vector2(60.0, 40.0)
    dist_label.add_theme_font_size_override("font_size", 40)
    full_layer.add_child(dist_label)
    full_layer.visible = false
    layer.visible = false

func _btn(parent, text, rect, fsize):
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
    l.add_theme_font_size_override("font_size", fsize)
    box.add_child(l)

func _gen_step():
    for k in range(3):
        if gen_row >= gh:
            _finish_map()
            return
        var z = bmin.y + (float(gen_row) + 0.5) / float(gh) * (bmax.y - bmin.y)
        var hp = 0.0
        for px in range(GW):
            var x = bmin.x + (float(px) + 0.5) / float(GW) * (bmax.x - bmin.x)
            var h = wild._h(x, z)
            var col = _hcol(h)
            var shade = clamp(1.0 + (h - hp) * 0.04, 0.7, 1.3)
            if px == 0:
                shade = 1.0
            hp = h
            img.set_pixel(px, gen_row, Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
        gen_row += 1

func _hcol(h):
    if h < -0.45:
        return Color(0.2, 0.42, 0.65, 1.0)
    if h < 3.0:
        return Color(0.45, 0.62, 0.4, 1.0)
    if h < 40.0:
        return Color(0.3, 0.55, 0.3, 1.0)
    if h < 100.0:
        return Color(0.45, 0.5, 0.3, 1.0)
    if h < 160.0:
        return Color(0.5, 0.48, 0.45, 1.0)
    return Color(0.95, 0.95, 0.98, 1.0)

func _finish_map():
    gen_done = true
    var n2 = metro.xs.size() - 1
    var c0 = _m2p(Vector2(metro.xs[0], metro.zs[0]))
    var c1 = _m2p(Vector2(metro.xs[n2], metro.zs[n2]))
    img.fill_rect(Rect2i(int(c0.x), int(c0.y), max(1, int(c1.x - c0.x)), max(1, int(c1.y - c0.y))), Color(0.42, 0.44, 0.48, 1.0))
    for i in range(metro.xs.size()):
        var p = _m2p(Vector2(metro.xs[i], metro.zs[0]))
        var q = _m2p(Vector2(metro.xs[i], metro.zs[n2]))
        var vcol = Color(0.85, 0.85, 0.85, 1.0)
        if metro.rwx[i] >= 18.0:
            vcol = Color(1.0, 0.85, 0.3, 1.0)
        img.fill_rect(Rect2i(clamp(int(p.x), 0, GW - 1), clamp(int(p.y), 0, gh - 1), 1, max(1, int(q.y - p.y))), vcol)
    for j in range(metro.zs.size()):
        var p2 = _m2p(Vector2(metro.xs[0], metro.zs[j]))
        var q2 = _m2p(Vector2(metro.xs[n2], metro.zs[j]))
        var hcol = Color(0.85, 0.85, 0.85, 1.0)
        if metro.rwz[j] >= 18.0:
            hcol = Color(1.0, 0.85, 0.3, 1.0)
        img.fill_rect(Rect2i(clamp(int(p2.x), 0, GW - 1), clamp(int(p2.y), 0, gh - 1), max(1, int(q2.x - p2.x)), 1), hcol)
    for k in range(wild.road.size() - 1):
        var a = Vector2(wild.road[k].x, wild.road[k].z)
        var b = Vector2(wild.road[k + 1].x, wild.road[k + 1].z)
        var steps = int(a.distance_to(b) / 25.0) + 1
        for s in range(steps + 1):
            var pp = _m2p(a.lerp(b, float(s) / float(steps)))
            img.set_pixel(clamp(int(pp.x), 0, GW - 1), clamp(int(pp.y), 0, gh - 1), Color(1.0, 0.6, 0.2, 1.0))
    var ar = _m2p(wild.arena)
    img.fill_rect(Rect2i(clamp(int(ar.x) - 2, 0, GW - 1), clamp(int(ar.y) - 2, 0, gh - 1), 5, 5), Color(0.55, 0.38, 0.22, 1.0))
    for f in wild.falls:
        var fp = _m2p(f["c"])
        img.fill_rect(Rect2i(clamp(int(fp.x) - 1, 0, GW - 1), clamp(int(fp.y) - 1, 0, gh - 1), 3, 3), Color(0.3, 0.7, 1.0, 1.0))
    var t = ImageTexture.create_from_image(img)
    mini_tex.texture = t
    full_tex.texture = t

func _m2p(v):
    return Vector2((v.x - bmin.x) / (bmax.x - bmin.x) * float(GW), (v.y - bmin.y) / (bmax.y - bmin.y) * float(gh))

func _w2o(v, sz):
    return (v - bmin) / (bmax - bmin) * sz

func _ppos():
    var p = main.pivot.global_position
    if bool(Engine.get_meta("walk", false)):
        p = Engine.get_meta("walk_pos", p)
    return Vector2(p.x - MX, p.z)

func _in_city(v):
    var n2 = metro.xs.size() - 1
    return v.x > metro.xs[0] and v.x < metro.xs[n2] and v.y > metro.zs[0] and v.y < metro.zs[n2]

func _make_path():
    if pin == null:
        return []
    var pp = _ppos()
    if _in_city(pp) and _in_city(pin):
        var ia = metro._near_idx(metro.xs, pp.x)
        var ib = metro._near_idx(metro.zs, pp.y)
        var ja = metro._near_idx(metro.xs, pin.x)
        var jb = metro._near_idx(metro.zs, pin.y)
        return [pp, Vector2(metro.xs[ia], metro.zs[ib]), Vector2(metro.xs[ja], metro.zs[ib]), Vector2(metro.xs[ja], metro.zs[jb]), pin]
    return [pp, pin]

func _dist_text():
    if pin == null:
        return "TAP THE MAP TO SET A DESTINATION"
    var path = _make_path()
    var total = 0.0
    for i in range(path.size() - 1):
        total += path[i].distance_to(path[i + 1])
    return "DISTANCE " + str(snapped(total / 1000.0, 0.1)) + " KM"

func _draw_mini():
    _draw_layer(mini_ov, mini_ov.size, 1.0)

func _draw_full():
    _draw_layer(full_ov, full_ov.size, 1.8)

func _draw_layer(c, sz, k):
    var pp = _ppos()
    var path = _make_path()
    if path.size() > 1:
        for i in range(path.size() - 1):
            c.draw_line(_w2o(path[i], sz), _w2o(path[i + 1], sz), Color(0.2, 0.9, 1.0, 1.0), 3.0 * k)
    if pin != null:
        var q = _w2o(pin, sz)
        c.draw_circle(q, 9.0 * k, Color(1, 1, 1, 1))
        c.draw_circle(q, 6.0 * k, Color(1.0, 0.15, 0.2, 1.0))
    var hd = main.pivot.rotation.y
    var f = Vector2(-sin(hd), -cos(hd))
    var c0 = _w2o(pp, sz)
    var l = 11.0 * k
    var tip = c0 + f * l
    var left = c0 + f.rotated(2.5) * l * 0.7
    var right = c0 + f.rotated(-2.5) * l * 0.7
    c.draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(1.0, 0.85, 0.1, 1.0))
    c.draw_polyline(PackedVector2Array([tip, left, right, tip]), Color(0, 0, 0, 1), 2.0)

func _place():
    panel.position = Vector2(slide - PW, vp.y * 0.5 - PH * 0.5)
    tab.position = Vector2(slide, vp.y * 0.5 - TH * 0.5)
    if slide < PW * 0.5:
        tab_label.text = ">"
    else:
        tab_label.text = "<"

func _open_full():
    full_open = true
    Engine.set_meta("walk", true)
    Engine.set_meta("walk_pos", main.pivot.global_position)
    main.set_process(false)
    full_layer.visible = true

func _close_full():
    full_open = false
    full_layer.visible = false
    Engine.set_meta("walk", false)
    main.set_process(true)

func _set_pin(v):
    pin = v
    if beacon == null:
        beacon = MeshInstance3D.new()
        var cm = CylinderMesh.new()
        cm.top_radius = 0.5
        cm.bottom_radius = 0.5
        cm.height = 120.0
        beacon.mesh = cm
        var m = StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.albedo_color = Color(1.0, 0.3, 0.2, 0.55)
        beacon.material_override = m
        beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        metro.root.add_child(beacon)
    if pin == null:
        beacon.visible = false
    else:
        beacon.visible = true
        beacon.position = Vector3(pin.x, wild._h(pin.x, pin.y) + 60.0, pin.y)

func _input(event):
    if not inited:
        return
    if full_open:
        if event is InputEventScreenTouch and event.pressed:
            get_viewport().set_input_as_handled()
            var p = event.position
            if close_rect.has_point(p):
                _close_full()
            elif clear_rect.has_point(p):
                _set_pin(null)
            elif full_rect.has_point(p):
                var u = (p - full_rect.position) / full_rect.size
                _set_pin(bmin + u * (bmax - bmin))
        elif event is InputEventScreenDrag:
            get_viewport().set_input_as_handled()
        return
    if not layer.visible:
        return
    if event is InputEventScreenTouch:
        var p2 = event.position
        if event.pressed:
            var trect = Rect2(slide, vp.y * 0.5 - TH * 0.5, TW, TH)
            var prect = Rect2(slide - PW, vp.y * 0.5 - PH * 0.5, PW, PH)
            if trect.has_point(p2) and drag_idx == -1:
                drag_idx = event.index
                grab = p2.x - slide
                moved = 0.0
                get_viewport().set_input_as_handled()
            elif prect.has_point(p2) and slide > PW * 0.9 and panel_idx == -1:
                panel_idx = event.index
                panel_start = p2
                get_viewport().set_input_as_handled()
        else:
            if event.index == drag_idx:
                drag_idx = -1
                if moved < 12.0:
                    if slide < PW * 0.5:
                        target = PW
                    else:
                        target = 0.0
                elif slide > PW * 0.4:
                    target = PW
                else:
                    target = 0.0
                get_viewport().set_input_as_handled()
            elif event.index == panel_idx:
                panel_idx = -1
                if p2.distance_to(panel_start) < 14.0:
                    _open_full()
                get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == drag_idx:
        moved += abs(event.relative.x) + abs(event.relative.y)
        slide = clamp(event.position.x - grab, 0.0, PW)
        get_viewport().set_input_as_handled()
