extends Node3D

const OFF = Rect2(-4000.0, -4000.0, 10.0, 10.0)

var main
var race
var prog
var world
var fleet
var inited = false
var clock = 0.0
var layer
var is_open = false
var sub_open = false
var collapse_t = -1.0
var tog_box
var tog_label
var tog_rect = Rect2(12.0, 6.0, 250.0, 52.0)
var set_box
var gar_box
var ctl_box
var ctl_label
var rects = {"set": OFF, "gar": OFF, "ctl": OFF}
var it_restart
var it_menu
var it_rain
var sub_items = []

func _process(delta):
    clock += delta
    if not inited:
        if clock < 9.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        world = main.get_node("World")
        fleet = main.get_node("Fleet")
        if not prog.inited or not world.inited:
            return
        _setup()
        return
    if collapse_t > 0.0:
        collapse_t -= delta
        if collapse_t <= 0.0:
            is_open = false
            sub_open = false
    _layout()

func _setup():
    inited = true
    layer = CanvasLayer.new()
    layer.layer = 6
    add_child(layer)
    tog_box = _mk("MENU", tog_rect, 28)
    tog_label = tog_box.get_child(0)
    set_box = _mk("SETTINGS", Rect2(12.0, 118.0, 250.0, 56.0), 26)
    gar_box = _mk("GARAGE", Rect2(12.0, 118.0, 250.0, 56.0), 26)
    ctl_box = _mk("CONTROLS", Rect2(272.0, 118.0, 250.0, 56.0), 22)
    ctl_label = ctl_box.get_child(0)
    set_box.visible = false
    gar_box.visible = false
    ctl_box.visible = false
    it_restart = _adopt(race, "rect_restart", false, "", "RESTART")
    it_menu = _adopt(race, "rect_menu", false, "", "MAIN MENU")
    it_rain = _adopt(world, "", true, "rain", "")
    sub_items.append(_adopt(race, "rect_sound", false, "", ""))
    sub_items.append(_adopt(world, "", true, "time", ""))
    sub_items.append(_adopt(world, "", true, "fest", ""))
    _upd_ctl()

func _mk(text, rect, fsize):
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

func _adopt(obj, vname, isdict, key, title):
    var rect = OFF
    var box = null
    if isdict:
        rect = obj.btn_rects[key]
        box = obj.btn_labels[key].get_parent()
    else:
        rect = obj.get(vname)
        box = _find_box(obj, rect)
    var it = {"obj": obj, "var": vname, "dict": isdict, "key": key, "box": box, "cur": OFF, "lab": null}
    if box != null:
        box.reparent(layer, false)
        for ch in box.get_children():
            if ch is Label:
                it["lab"] = ch
        if it["lab"] != null:
            it["lab"].add_theme_font_size_override("font_size", 26)
            if title != "":
                it["lab"].text = title
        box.visible = false
    _set_rect(it, OFF)
    return it

func _find_box(n, rect):
    for ch in n.get_children():
        if ch is ColorRect and ch.position.is_equal_approx(rect.position) and ch.size.is_equal_approx(rect.size):
            return ch
        if ch is CanvasLayer or ch is Control:
            var f = _find_box(ch, rect)
            if f != null:
                return f
    return null

func _set_rect(it, r):
    it["cur"] = r
    if it["dict"]:
        it["obj"].btn_rects[it["key"]] = r
    else:
        it["obj"].set(it["var"], r)

func _place(it, shown, y, x):
    var box = it["box"]
    if box == null:
        return y
    if shown:
        var r = Rect2(x, y, 250.0, 56.0)
        if it["cur"] != r:
            _set_rect(it, r)
            box.position = r.position
            box.size = r.size
            if it["lab"] != null:
                it["lab"].size = r.size
        box.visible = true
        return y + 62.0
    if it["cur"] != OFF:
        _set_rect(it, OFF)
    box.visible = false
    return y

func _own(box, key, shown, y, x):
    if shown:
        rects[key] = Rect2(x, y, 250.0, 56.0)
        box.position = rects[key].position
        box.visible = true
        return y + 62.0
    rects[key] = OFF
    box.visible = false
    return y

func _layout():
    var base = (race.state != -1 and not race.credits_open and not prog.garage_open and not fleet.cars_open and not bool(Engine.get_meta("walk", false)))
    tog_box.visible = base
    if not base:
        is_open = false
        sub_open = false
    if is_open:
        tog_label.text = "CLOSE"
    else:
        tog_label.text = "MENU"
    var sh = base and is_open
    var y = 118.0
    y = _place(it_restart, sh, y, 12.0)
    y = _own(gar_box, "gar", sh, y, 12.0)
    y = _place(it_menu, sh, y, 12.0)
    y = _place(it_rain, sh, y, 12.0)
    y = _own(set_box, "set", sh, y, 12.0)
    var y2 = 118.0
    for it in sub_items:
        y2 = _place(it, sh and sub_open, y2, 272.0)
    y2 = _own(ctl_box, "ctl", sh and sub_open, y2, 272.0)

func _input(event):
    if not inited:
        return
    if event is InputEventScreenTouch and event.pressed:
        var p = event.position
        if tog_box.visible and tog_rect.has_point(p):
            is_open = not is_open
            if not is_open:
                sub_open = false
            get_viewport().set_input_as_handled()
            return
        if set_box.visible and rects["set"].has_point(p):
            sub_open = not sub_open
            get_viewport().set_input_as_handled()
            return
        if ctl_box.visible and rects["ctl"].has_point(p):
            _cycle_controls()
            get_viewport().set_input_as_handled()
            return
        if gar_box.visible and rects["gar"].has_point(p):
            get_viewport().set_input_as_handled()
            if abs(main.speed) > 1.5:
                prog._toast("STOP THE CAR FIRST", 2.0)
            else:
                is_open = false
                sub_open = false
                main.get_node("Showroom").open()
            return
        if is_open:
            for it in [it_restart, it_menu, it_rain]:
                if it["box"] != null and it["box"].visible and it["cur"].has_point(p):
                    collapse_t = 0.15

func _cycle_controls():
    race.ctrl_i = (race.ctrl_i + 1) % 4
    main.set_ctrl(race.ctrl_i)
    var cn = ["BUTTONS", "TILT", "SLIDER", "WHEEL"]
    race.ctrl_label.text = "CONTROLS\n" + cn[race.ctrl_i]
    _upd_ctl()

func _upd_ctl():
    var cn = ["BUTTONS", "TILT", "SLIDER", "WHEEL"]
    ctl_label.text = "CONTROLS: " + cn[race.ctrl_i]
