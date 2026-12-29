extends Node3D

var main
var inited = false
var clock = 0.0
var scan_t = 0.0
var items = []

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
    items.append({"cr": cr, "tr": node})
