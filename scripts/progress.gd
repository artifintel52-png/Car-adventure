extends Node3D

const SAVE = "user://car_save.json"
const MAX_LVL = 5
const PAINT_COST = 150
const PART_NAMES = ["ENGINE", "TIRES", "BRAKES", "TURBO", "SUSPENSION"]
const PART_INFO = ["top speed and acceleration", "grip", "braking", "nitro power", "handling and less damage"]
const PAINT_NAMES = ["WHITE", "RED", "BLUE", "YELLOW", "GREEN", "ORANGE"]

var main
var race
var inited = false
var t0 = 0.0
var coins = 0
var xp = 0
var level = 1
var parts = [0, 0, 0, 0, 0]
var owned = [true, false, false, false, false, false]
var paint_sel = 0
var last_day = 0
var streak = 0
var dirty = false
var save_t = 0.0
var coin_frac = 0.0
var last_state = -1
var last_cp = 0
var garage_open = false
var toast_t = 0.0
var paint_colors = []
var hud_label
var toast_label
var menu_btn_root
var rect_garage
var garage_root
var garage_head
var msg_label
var part_labels = []
var part_btn_labels = []
var part_rects = []
var paint_rects = []
var paint_labels = []
var rect_gback

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 0.5:
            return
        _setup()
        return
    var st = race.state
    if st != last_state:
        if st == 2 and last_state == 1:
            _race_reward()
        last_state = st
    if st == 0:
        last_cp = 0
    elif st == 1:
        if race.next_cp > last_cp:
            add_coins(10 * (race.next_cp - last_cp))
            last_cp = race.next_cp
    if st == 1 or st == 2 or st == 3:
        coin_frac += abs(main.speed) * delta / 100.0
        if main.drifting:
            coin_frac += 2.0 * delta
        if coin_frac >= 1.0:
            var n = int(coin_frac)
            coin_frac -= n
            add_coins(n)
    if toast_t > 0.0:
        toast_t -= delta
        if toast_t <= 0.0:
            toast_label.text = ""
    menu_btn_root.visible = (st == -1 and not race.credits_open and not garage_open)
    hud_label.text = "COINS " + str(coins) + "   LV " + str(level)
    save_t += delta
    if dirty and save_t > 3.0:
        _save()

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    paint_colors = [Color(1, 1, 1), Color(1.0, 0.25, 0.25), Color(0.3, 0.5, 1.0), Color(1.0, 0.85, 0.2), Color(0.3, 0.9, 0.4), Color(1.0, 0.55, 0.15)]
    _load()
    _make_ui()
    _apply_stats()
    _apply_paint()
    _daily()

func _load():
    if not FileAccess.file_exists(SAVE):
        return
    var f = FileAccess.open(SAVE, FileAccess.READ)
    if f == null:
        return
    var data = JSON.parse_string(f.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return
    coins = int(data.get("coins", 0))
    xp = int(data.get("xp", 0))
    paint_sel = int(data.get("paint_sel", 0))
    last_day = int(data.get("last_day", 0))
    streak = int(data.get("streak", 0))
    var p = data.get("parts", [0, 0, 0, 0, 0])
    var o = data.get("owned", [true, false, false, false, false, false])
    for i in range(5):
        if i < p.size():
            parts[i] = int(p[i])
    for i in range(6):
        if i < o.size():
            owned[i] = bool(o[i])
    owned[0] = true
    level = 1 + int(floor(sqrt(float(xp) / 100.0)))

func _save():
    save_t = 0.0
    dirty = false
    var data = {"coins": coins, "xp": xp, "parts": parts, "owned": owned, "paint_sel": paint_sel, "last_day": last_day, "streak": streak}
    var f = FileAccess.open(SAVE, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(data))

func add_coins(n):
    if main != null:
        main._stars()
    coins += n
    dirty = true

func add_xp(n):
    xp += n
    dirty = true
    var nl = 1 + int(floor(sqrt(float(xp) / 100.0)))
    if nl > level:
        level = nl
        add_coins(100)
        _toast("LEVEL UP!  LV " + str(level) + "  +100 COINS", 3.0)

func _race_reward():
    var rank = 1
    for a in race.ais:
        if a["finished"]:
            rank += 1
    var c = [300, 150, 80]
    var x = [100, 60, 30]
    var i = min(rank, 3) - 1
    add_coins(c[i])
    _toast("RACE REWARD  +" + str(c[i]) + " COINS  +" + str(x[i]) + " XP", 4.0)
    add_xp(x[i])

func _daily():
    var day = int(Time.get_unix_time_from_system() / 86400.0)
    if day == last_day:
        return
    if day == last_day + 1:
        streak += 1
    else:
        streak = 1
    last_day = day
    var bonus = 100 + 50 * min(streak - 1, 6)
    add_coins(bonus)
    _toast("DAILY REWARD  +" + str(bonus) + " COINS  (DAY " + str(streak) + ")", 5.0)

func _toast(text, secs):
    if toast_t > 0.0:
        toast_label.text += "\n" + text
    else:
        toast_label.text = text
    toast_t = secs

func _apply_stats():
    main.speed_mult = 1.0 + 0.04 * parts[0]
    main.accel_mult = 1.0 + 0.08 * parts[0]
    main.tire_mult = 1.0 + 0.06 * parts[1]
    main.brake_mult = 1.0 + 0.10 * parts[2]
    main.nitro_pow = 1.0 + 0.12 * parts[3]
    main.handling_mult = 1.0 + 0.04 * parts[4]
    main.dmg_mult = 1.0 - 0.08 * parts[4]
    var fl = main.get_node_or_null("Fleet")
    if fl != null:
        fl.apply_bonus()

func _apply_paint():
    var n = _tint(main.car, paint_colors[paint_sel])
    if n == 0:
        _toast("Paint is not available on this model", 3.0)

func _tint(node, col):
    var count = 0
    if node is MeshInstance3D and node.mesh != null:
        for i in range(node.mesh.get_surface_count()):
            var m = node.mesh.surface_get_material(i)
            if m is BaseMaterial3D:
                if m.resource_name.to_lower().contains("body"):
                    var c = m.duplicate()
                    c.albedo_color = col
                    node.set_surface_override_material(i, c)
                    count += 1
    for ch in node.get_children():
        count += _tint(ch, col)
    return count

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

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    hud_label = _label(layer, Vector2(vp.x * 0.5 - 260.0, 4.0), 34)
    toast_label = _label(layer, Vector2(vp.x * 0.5 - 450.0, 300.0), 44)
    menu_btn_root = Control.new()
    layer.add_child(menu_btn_root)
    rect_garage = Rect2(vp.x * 0.5 - 160.0, 820.0, 320.0, 120.0)
    _button(menu_btn_root, rect_garage, "GARAGE", 44)
    var glayer = CanvasLayer.new()
    glayer.layer = 3
    add_child(glayer)
    _make_garage(glayer, vp)

func _make_garage(layer, vp):
    garage_root = Control.new()
    garage_root.visible = false
    layer.add_child(garage_root)
    var bg = ColorRect.new()
    bg.size = vp
    bg.color = Color(0.03, 0.04, 0.08, 0.96)
    garage_root.add_child(bg)
    garage_head = _label(garage_root, Vector2(200.0, 30.0), 64)
    for i in range(5):
        var y = 150.0 + i * 100.0
        part_labels.append(_label(garage_root, Vector2(200.0, y + 20.0), 34))
        var r = Rect2(1500.0, y, 560.0, 84.0)
        part_rects.append(r)
        part_btn_labels.append(_button(garage_root, r, "", 32))
    msg_label = _label(garage_root, Vector2(200.0, 660.0), 30)
    var pl = _label(garage_root, Vector2(200.0, 710.0), 40)
    pl.text = "PAINT  (150 coins each)"
    for i in range(6):
        var r2 = Rect2(200.0 + i * 240.0, 770.0, 220.0, 130.0)
        paint_rects.append(r2)
        var sw = ColorRect.new()
        sw.position = r2.position
        sw.size = r2.size
        sw.color = paint_colors[i]
        garage_root.add_child(sw)
        var l = Label.new()
        l.size = r2.size
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        l.add_theme_font_size_override("font_size", 30)
        l.add_theme_color_override("font_color", Color(0, 0, 0))
        sw.add_child(l)
        paint_labels.append(l)
    rect_gback = Rect2(vp.x * 0.5 - 160.0, 940.0, 320.0, 100.0)
    _button(garage_root, rect_gback, "BACK", 44)

func _cost(i):
    return 100 * (parts[i] + 1)

func _refresh_garage():
    garage_head.text = "GARAGE      COINS " + str(coins) + "     LV " + str(level)
    for i in range(5):
        part_labels[i].text = PART_NAMES[i] + "   LV " + str(parts[i]) + "/" + str(MAX_LVL) + "   (" + PART_INFO[i] + ")"
        if parts[i] >= MAX_LVL:
            part_btn_labels[i].text = "MAXED"
        else:
            part_btn_labels[i].text = "UPGRADE  " + str(_cost(i))
    for i in range(6):
        var txt = PAINT_NAMES[i] + "\n"
        if i == paint_sel:
            txt += "SELECTED"
        elif owned[i]:
            txt += "OWNED"
        else:
            txt += str(PAINT_COST)
        paint_labels[i].text = txt

func _open_garage():
    garage_open = true
    race.credits_open = true
    garage_root.visible = true
    msg_label.text = ""
    _refresh_garage()

func _close_garage():
    garage_open = false
    race.credits_open = false
    garage_root.visible = false
    _save()

func _gmsg(text):
    msg_label.text = text

func _buy_part(i):
    if parts[i] >= MAX_LVL:
        _gmsg("Already maxed")
        return
    var c = _cost(i)
    if coins < c:
        _gmsg("Not enough coins (need " + str(c) + ")")
        return
    coins -= c
    parts[i] += 1
    dirty = true
    _apply_stats()
    _gmsg(PART_NAMES[i] + " upgraded to level " + str(parts[i]))
    _refresh_garage()

func _pick_paint(i):
    if not owned[i]:
        if coins < PAINT_COST:
            _gmsg("Not enough coins (need " + str(PAINT_COST) + ")")
            return
        coins -= PAINT_COST
        owned[i] = true
    paint_sel = i
    dirty = true
    _apply_paint()
    _gmsg(PAINT_NAMES[i] + " selected")
    _refresh_garage()

func _input(event):
    if not inited:
        return
    if garage_open:
        get_viewport().set_input_as_handled()
    if not (event is InputEventScreenTouch and event.pressed):
        return
    var p = event.position
    if garage_open:
        if rect_gback.has_point(p):
            _close_garage()
            return
        for i in range(5):
            if part_rects[i].has_point(p):
                _buy_part(i)
                return
        for i in range(6):
            if paint_rects[i].has_point(p):
                _pick_paint(i)
                return
    elif race.state == -1 and not race.credits_open:
        if rect_garage.has_point(p):
            _open_garage()
