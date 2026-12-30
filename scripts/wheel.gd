extends Node3D

var main
var race
var prog
var inited = false
var t0 = 0.0
var layer
var wheel
var center = Vector2(365.0, 884.0)
var radius = 146.0
var touch_idx = -1
var grab_a = 0.0
var base_ang = 0.0
var ang = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 2.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        if not prog.inited:
            return
        inited = true
        _setup()
        return
    var vis = (main.ctrl_mode == 3 and not bool(Engine.get_meta("walk", false)) and race.state != -1 and not race.credits_open and not prog.garage_open)
    layer.visible = vis
    if not vis:
        touch_idx = -1
        ang = 0.0
    if touch_idx == -1:
        ang = move_toward(ang, 0.0, 5.0 * delta)
    wheel.rotation = ang
    if main.ctrl_mode == 3:
        main.wheel_val = clamp(ang / 1.5, -1.0, 1.0)

func _setup():
    var vp = get_viewport().get_visible_rect().size
    var s = min(vp.x, vp.y) * 0.26
    var m = s * 0.2
    center = Vector2(m + s * 1.1, vp.y - s * 0.5 - m)
    radius = s * 0.52
    layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    var sz = radius * 2.3
    wheel = TextureRect.new()
    wheel.texture = _make_tex(256)
    wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    wheel.stretch_mode = TextureRect.STRETCH_SCALE
    wheel.size = Vector2(sz, sz)
    wheel.position = center - Vector2(sz, sz) * 0.5
    wheel.pivot_offset = Vector2(sz, sz) * 0.5
    wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(wheel)
    prog._toast("STEERING WHEEL READY", 3.0)

func _make_tex(n):
    var img = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
    var c = (n - 1) * 0.5
    var ro = n * 0.48
    var ri = n * 0.38
    var hub = n * 0.15
    var sw = n * 0.045
    for y in range(n):
        for x in range(n):
            var dx = x - c
            var dy = y - c
            var d = sqrt(dx * dx + dy * dy)
            var col = Color(0.0, 0.0, 0.0, 0.0)
            if d <= ro and d >= ri:
                col = Color(0.1, 0.1, 0.12, 0.95)
                if d > ro - 5.0 or d < ri + 3.0:
                    col = Color(0.85, 0.85, 0.9, 0.95)
                if abs(dx) < n * 0.025 and dy < 0.0:
                    col = Color(1.0, 0.2, 0.2, 1.0)
            elif d < ri:
                col = Color(0.0, 0.0, 0.0, 0.18)
                if (abs(dy) < sw and abs(dx) > hub) or (abs(dx) < sw and dy > hub):
                    col = Color(0.1, 0.1, 0.12, 0.95)
                if d < hub:
                    col = Color(0.85, 0.85, 0.9, 0.95)
            img.set_pixel(x, y, col)
    return ImageTexture.create_from_image(img)

func _a(p):
    var v = p - center
    return atan2(v.x, -v.y)

func _input(event):
    if not inited or not layer.visible:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            var dd = event.position.distance_to(center)
            if touch_idx == -1 and dd < radius * 1.45 and dd > 25.0:
                touch_idx = event.index
                grab_a = _a(event.position)
                base_ang = ang
        elif event.index == touch_idx:
            touch_idx = -1
    elif event is InputEventScreenDrag and event.index == touch_idx:
        if event.position.distance_to(center) > 25.0:
            var d = wrapf(_a(event.position) - grab_a, -PI, PI)
            ang = clamp(base_ang + d, -1.5, 1.5)
