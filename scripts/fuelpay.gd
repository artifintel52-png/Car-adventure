extends Node3D

var main
var prog
var race
var inited = false
var t0 = 0.0
var last = Vector3.ZERO
var acc = 0.0
var save_t = 0.0
var dirty = false
var box
var layer
var rect = Rect2(1400.0, 850.0, 260.0, 70.0)

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        prog = main.get_node("Progress")
        race = main.get_node("Race")
        _make_ui()
        last = main.pivot.global_position
        inited = true
        return
    var playing = (race.state == 3 or race.state == 1) and not bool(Engine.get_meta("walk", false))
    var pos = main.pivot.global_position
    var d = Vector2(pos.x - last.x, pos.z - last.z).length()
    last = pos
    if d > 6.0:
        d = 0.0
    box.visible = playing and main.fuel < 30.0 and abs(main.speed) < 3.0 and prog.coins >= 50 and not race.credits_open
    if playing and main.fuel < 0.6:
        if prog.coins > 0:
            main.fuel = 0.6
            acc += d
            while acc >= 10.0 and prog.coins > 0:
                acc -= 10.0
                prog.coins -= 1
                dirty = true
            main.info_label.text = "OUT OF FUEL - PAYING 1 COIN PER 10 M"
        else:
            main.fuel = 0.0
    save_t += delta
    if dirty and save_t > 5.0:
        save_t = 0.0
        dirty = false
        if prog.has_method("_save"):
            prog._save()

func _make_ui():
    layer = CanvasLayer.new()
    layer.layer = 3
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    rect = Rect2(vp.x * 0.5 + 230.0, vp.y - 230.0, 260.0, 70.0)
    box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    layer.add_child(box)
    var l = Label.new()
    l.text = "REFUEL 50"
    l.size = rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", 30)
    box.add_child(l)
    box.visible = false

func _input(event):
    if not inited or not box.visible:
        return
    if event is InputEventScreenTouch and event.pressed and rect.has_point(event.position):
        get_viewport().set_input_as_handled()
        if prog.coins >= 50:
            prog.coins -= 50
            main.fuel = 100.0
            dirty = true
            prog._toast("TANK FULL  -50 COINS", 2.0)
