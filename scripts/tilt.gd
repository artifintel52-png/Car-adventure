extends Node3D

var main
var inited = false
var t0 = 0.0
var lab
var smooth = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 5.0:
            return
        main = get_parent()
        var layer = CanvasLayer.new()
        layer.layer = 8
        add_child(layer)
        var vp = get_viewport().get_visible_rect().size
        lab = Label.new()
        lab.position = Vector2(60.0, vp.y - 60.0)
        lab.add_theme_font_size_override("font_size", 26)
        layer.add_child(lab)
        inited = true
        return
    if main.ctrl_mode != 1 or bool(Engine.get_meta("walk", false)):
        lab.visible = false
        return
    lab.visible = true
    var g = Input.get_accelerometer()
    if g.length() < 0.5:
        g = Input.get_gravity()
    var tilt = 0.0
    if abs(g.y) >= abs(g.x):
        tilt = -g.x
    else:
        tilt = g.y
    smooth = lerp(smooth, tilt, clamp(10.0 * delta, 0.0, 1.0))
    var v = 0.0
    if abs(smooth) > 0.6:
        v = clamp((abs(smooth) - 0.6) / 3.0, 0.0, 1.0) * sign(smooth)
    main.wheel_val = v
    var txt = "TILT  x " + str(snapped(g.x, 0.1)) + "  y " + str(snapped(g.y, 0.1)) + "  steer " + str(snapped(v, 0.01))
    if g.length() < 0.5:
        txt += "   NO SENSOR DATA"
    lab.text = txt
