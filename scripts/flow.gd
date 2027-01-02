extends Node3D

const MX = 14000.0
const OFF = Rect2(-4000.0, -4000.0, 10.0, 10.0)
const STAMP = "B46"

var main
var race
var prog
var metro
var inited = false
var t = 0.0
var cover
var cover_label
var done = false
var saved = []

func _ready():
    var layer = CanvasLayer.new()
    layer.layer = 50
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    cover = ColorRect.new()
    cover.color = Color(0.02, 0.03, 0.06, 1.0)
    cover.size = vp
    layer.add_child(cover)
    cover_label = Label.new()
    cover_label.text = "SMART CITY\nLOADING...   " + STAMP
    cover_label.position = Vector2(vp.x * 0.5 - 330.0, vp.y * 0.36)
    cover_label.add_theme_font_size_override("font_size", 70)
    cover.add_child(cover_label)

func _process(delta):
    t += delta
    if done:
        return
    if t > 40.0:
        _fail()
        return
    if not inited:
        if t < 5.5:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        metro = main.get_node("Metro")
        if not (race.inited and prog.inited and metro != null and metro.get("inited") == true):
            if t > 14.0:
                _fail()
            return
        inited = true
        _hide_old()
        Engine.set_meta("ox", MX)
        Engine.set_meta("metro", true)
        race._start_free()
        return
    var n = metro.chunks.size()
    cover_label.text = "SMART CITY\nLOADING " + str(n) + "/15   " + STAMP
    if metro.built and n >= 15:
        _finish()
    elif t > 30.0:
        if metro.built and n >= 4:
            _finish()
        else:
            _fail()

func _finish():
    done = true
    cover.get_parent().queue_free()
    prog._toast("SMART CITY  " + STAMP, 3.0)

func _fail():
    done = true
    cover.get_parent().queue_free()
    if race != null:
        for e in saved:
            if e["box"] != null:
                e["box"].visible = true
            race.set(e["var"], e["rect"])
    if prog != null:
        var b = "?"
        if metro != null:
            b = str(metro.get("built"))
        prog._toast("SMART CITY DID NOT START (built " + b + ") - FREE ROAM RESTORED - SEND SCREENSHOT", 8.0)

func _hide_old():
    for nm in ["rect_race", "rect_free"]:
        var r = race.get(nm)
        var box = _find_box(race, r)
        saved.append({"var": nm, "rect": r, "box": box})
        if box != null:
            box.visible = false
        race.set(nm, OFF)
    var vp = get_viewport().get_visible_rect().size
    var rc = Rect2(vp.x * 0.5 - 260.0, 450.0, 520.0, 140.0)
    metro.rect_btn = rc
    var bx = metro.btn_root.get_child(0)
    bx.position = rc.position
    bx.size = rc.size
    for ch in bx.get_children():
        if ch is Label:
            ch.size = rc.size

func _find_box(n, rect):
    for ch in n.get_children():
        if ch is ColorRect and ch.position.is_equal_approx(rect.position) and ch.size.is_equal_approx(rect.size):
            return ch
        if ch is CanvasLayer or ch is Control:
            var f = _find_box(ch, rect)
            if f != null:
                return f
    return null
