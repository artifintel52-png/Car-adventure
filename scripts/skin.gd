extends Node3D

var main
var inited = false
var clock = 0.0
var scan_t = 0.0
var items = []
var tex_cache = {}
var bar_done = false
var coin_done = false

func _process(delta):
    clock += delta
    if not inited:
        if clock < 5.0:
            return
        main = get_parent()
        inited = true
    scan_t -= delta
    if scan_t <= 0.0:
        scan_t = 1.0
        _scan_all()
    var i = items.size() - 1
    while i >= 0:
        var it = items[i]
        if not is_instance_valid(it["cr"]) or not is_instance_valid(it["tr"]):
            items.remove_at(i)
        elif it["cr"].color.a > 0.4:
            it["tr"].modulate = Color(1.35, 1.35, 1.35, 1.0)
        else:
            it["tr"].modulate = Color(1.0, 1.0, 1.0, 1.0)
        i -= 1

func _scan_all():
    _hud_icons()
    _scan_root(main)
    for ch in main.get_children():
        if ch is Node3D and ch.get_script() != null:
            _scan_root(ch)

func _scan_root(n):
    for ch in n.get_children():
        if ch is CanvasLayer:
            _scan_ui(ch)

func _scan_ui(n):
    for ch in n.get_children():
        if ch is ColorRect:
            _try_skin(ch)
        elif ch is Label:
            _try_coin(ch)
        if ch is Control or ch is CanvasLayer:
            _scan_ui(ch)

func _style(text, sz):
    var col = "Blue"
    var kind = "rectangle"
    var t = text.strip_edges().to_upper()
    if t == "GAS":
        col = "Green"
        kind = "round"
    elif t == "BRAKE":
        col = "Red"
        kind = "round"
    elif t == "NITRO":
        col = "Yellow"
    elif t == "<" or t == ">":
        col = "Grey"
        kind = "square"
    elif sz.x < 300.0 and sz.y < 90.0:
        col = "Grey"
    return [col, kind]

func _try_skin(cr):
    if cr.has_meta("skinned"):
        return
    var c = cr.color
    if abs(c.r - 1.0) > 0.01 or abs(c.g - 1.0) > 0.01 or abs(c.b - 1.0) > 0.01:
        return
    if abs(c.a - 0.25) > 0.02 and abs(c.a - 0.55) > 0.02:
        return
    var lab = null
    for ch in cr.get_children():
        if ch is Label:
            lab = ch
    if lab == null:
        return
    var sz = cr.size
    if sz.x < 60.0 or sz.y < 40.0 or sz.x > 520.0 or sz.y > 320.0:
        return
    cr.set_meta("skinned", true)
    cr.add_to_group("skin_btn")
    var st = _style(lab.text, sz)
    var path = "res://UI/uipack/PNG/" + st[0] + "/Double/button_" + st[1] + "_depth_gradient.png"
    if not ResourceLoader.exists(path):
        return
    var tex = load(path)
    var node = null
    if st[1] == "round":
        node = TextureRect.new()
        node.texture = tex
        node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        node.stretch_mode = TextureRect.STRETCH_SCALE
    else:
        node = NinePatchRect.new()
        node.texture = tex
        var mg = int(min(26.0, sz.y * 0.4))
        node.patch_margin_left = mg
        node.patch_margin_right = mg
        node.patch_margin_top = mg
        node.patch_margin_bottom = mg
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for ch in cr.get_children():
        if ch != lab and ch is Control:
            ch.visible = false
    cr.add_child(node)
    cr.move_child(node, 0)
    node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cr.self_modulate = Color(1, 1, 1, 0)
    _add_icon(cr, lab.text, sz)
    items.append({"cr": cr, "tr": node})

func _mk_icon(tex, s):
    var ic = TextureRect.new()
    ic.texture = tex
    ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ic.size = Vector2(s, s)
    return ic

func _add_icon(cr, text, sz):
    var t = text.strip_edges().to_upper()
    var ico = ""
    if t == "MAP":
        ico = "map"
    elif t == "GARAGE":
        ico = "garage"
    elif t == "NITRO":
        ico = "nitro"
    elif t.begins_with("CONTROLS") or t.begins_with("QUALITY"):
        ico = "settings"
    if ico == "":
        return
    var tex = _icon_tex(ico)
    if tex == null:
        return
    var s = min(sz.y * 0.55, 64.0)
    var ic = _mk_icon(tex, s)
    ic.position = Vector2(14.0, (sz.y - s) * 0.5)
    cr.add_child(ic)

func _icon_tex(ico):
    if tex_cache.has(ico):
        return tex_cache[ico]
    var path = "res://UI/icons/ui_gameicons_" + ico + ".png"
    if not ResourceLoader.exists(path):
        return null
    var img = load(path).get_image()
    if img == null:
        return null
    if img.is_compressed():
        img.decompress()
    img.convert(Image.FORMAT_RGBA8)
    img.resize(128, 128)
    var corner = img.get_pixel(1, 1)
    var opaque = corner.a > 0.9
    var dark = (corner.r + corner.g + corner.b) < 1.5
    for y in range(128):
        for x in range(128):
            var p = img.get_pixel(x, y)
            var a = p.a
            if opaque:
                var l = (p.r + p.g + p.b) / 3.0
                if dark:
                    a = l
                else:
                    a = 1.0 - l
            img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clamp(a, 0.0, 1.0)))
    var tex = ImageTexture.create_from_image(img)
    tex_cache[ico] = tex
    return tex

func _hud_icons():
    if bar_done:
        return
    if main.bars.size() < 3:
        return
    bar_done = true
    _bar_icon("fuel", "fuel")
    _bar_icon("nitro", "nitro")

func _bar_icon(key, ico):
    var fill = main.bars[key]
    var tex = _icon_tex(ico)
    if tex == null:
        return
    var ic = _mk_icon(tex, 44.0)
    ic.position = fill.position + Vector2(-52.0, -7.0)
    fill.get_parent().add_child(ic)

func _try_coin(lab):
    if coin_done:
        return
    if not lab.text.begins_with("COINS"):
        return
    if not (lab.get_parent() is CanvasLayer):
        return
    coin_done = true
    var tex = _icon_tex("coin")
    if tex == null:
        return
    var f = lab.get_theme_font("font")
    var fs = lab.get_theme_font_size("font_size")
    var w = f.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    var x0 = lab.position.x
    if lab.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
        x0 += (lab.size.x - w) * 0.5
    var ic = _mk_icon(tex, 44.0)
    ic.position = Vector2(x0 - 52.0, lab.position.y + 2.0)
    lab.get_parent().add_child(ic)
