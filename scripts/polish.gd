extends Node3D

var main
var inited = false
var clock = 0.0
var scan_t = 0.0
var font = null
var click = null
var bars_done = false
var ground_done = false
var diag_done = false

func _process(delta):
    clock += delta
    if not inited:
        if clock < 6.0:
            return
        main = get_parent()
        inited = true
        _setup()
        return
    scan_t -= delta
    if scan_t <= 0.0:
        scan_t = 1.0
        _scan_all()

func _setup():
    var fp = "res://UI/uipack/Font/Kenney Future Narrow.ttf"
    if ResourceLoader.exists(fp):
        font = load(fp)
    var sp = _find_file("res://UI/uipack/Sounds", ["click"], [".ogg", ".wav", ".mp3"])
    if sp == null:
        sp = _find_file("res://UI/uipack/Sounds", [], [".ogg", ".wav", ".mp3"])
    if false and sp != null:
        click = AudioStreamPlayer.new()
        click.stream = load(sp)
        click.volume_db = -6.0
        add_child(click)

func _find_file(dir_path, keys, exts):
    var dir = DirAccess.open(dir_path)
    if dir == null:
        return null
    for f in dir.get_files():
        var n = f
        if n.ends_with(".import"):
            n = n.substr(0, n.length() - 7)
        elif n.ends_with(".remap"):
            n = n.substr(0, n.length() - 6)
        var ok = false
        for e in exts:
            if n.ends_with(e):
                ok = true
        if ok:
            var low = n.to_lower()
            var hit = true
            for k in keys:
                if not low.contains(k):
                    hit = false
            if hit:
                return dir_path + "/" + n
    return null

func _scan_all():
    _bars()
    _fire()
    _ground()
    _diag_once()
    if font != null:
        _scan_fonts(main)
        for ch in main.get_children():
            if ch is Node3D and ch.get_script() != null:
                _scan_fonts(ch)

func _scan_fonts(n):
    for ch in n.get_children():
        if ch is CanvasLayer:
            _fonts_ui(ch)

func _fonts_ui(n):
    for ch in n.get_children():
        if ch is Label:
            _font_label(ch)
        if ch is Control or ch is CanvasLayer:
            _fonts_ui(ch)

func _font_label(l):
    var ascii = (l.text.length() == l.text.to_utf8_buffer().size() and l.text != "<" and l.text != ">" and l.text != "< STEER >")
    if ascii and not l.has_meta("kf"):
        l.add_theme_font_override("font", font)
        l.set_meta("kf", true)
    elif not ascii and l.has_meta("kf"):
        l.remove_theme_font_override("font")
        l.remove_meta("kf")

func _bars():
    if bars_done:
        return
    if main.bars.size() < 3:
        return
    bars_done = true
    _bar_skin(main.bars["fuel"], "Blue")
    _bar_skin(main.bars["health"], "Green")
    _bar_skin(main.bars["nitro"], "Yellow")

func _bar_skin(fill, col):
    var path = "res://UI/uipack/PNG/" + col + "/Double/slide_horizontal_color.png"
    if not ResourceLoader.exists(path):
        return
    var np = NinePatchRect.new()
    np.texture = load(path)
    np.patch_margin_left = 12
    np.patch_margin_right = 12
    np.patch_margin_top = 6
    np.patch_margin_bottom = 6
    np.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fill.add_child(np)
    np.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    fill.self_modulate = Color(1, 1, 1, 0)

func _fire():
    var low = main.health < 25.0 and main.health > 0.0
    if main.fire_fx == null:
        if not low:
            return
        var f = CPUParticles3D.new()
        f.amount = 14
        f.lifetime = 0.5
        f.direction = Vector3(0, 1, 0)
        f.spread = 15.0
        f.initial_velocity_min = 1.5
        f.initial_velocity_max = 3.0
        f.gravity = Vector3(0, 2.0, 0)
        f.emitting = false
        f.local_coords = true
        main.pivot.add_child(f)
        f.position = Vector3(0, 0.9, -1.3)
        main._fx_apply(f, "fire_01.png", 1.1, Color(1.0, 0.7, 0.3, 1.0), true, 0.4)
        main.fire_fx = f
    if main.fire_fx.emitting != low:
        main.fire_fx.emitting = low

func _ground():
    if ground_done:
        return
    ground_done = true
    var gp = _find_file("res://Art/Textures", ["grass"], [".jpg", ".png"])
    if gp == null:
        return
    var tex = load(gp)
    _ground_in(main, tex)
    for ch in main.get_children():
        if ch is Node3D and ch.get_script() != null:
            _ground_in(ch, tex)

func _ground_in(n, tex):
    for ch in n.get_children():
        if ch is MeshInstance3D and ch.mesh is PlaneMesh:
            var pm = ch.mesh
            if pm.size.x >= 200.0 and ch.global_position.x < 7000.0:
                var mat = ch.material_override
                if mat is StandardMaterial3D:
                    mat.albedo_texture = tex
                    mat.uv1_scale = Vector3(pm.size.x / 10.0, pm.size.y / 10.0, 1.0)
                    mat.albedo_color = Color(0.85, 0.95, 0.8)

func _input(event):
    if not inited or click == null:
        return
    if event is InputEventScreenTouch and event.pressed:
        for cr in get_tree().get_nodes_in_group("skin_btn"):
            if cr.is_visible_in_tree() and cr.get_global_rect().has_point(event.position):
                var txt = ""
                for ch in cr.get_children():
                    if ch is Label:
                        txt = ch.text.strip_edges().to_upper()
                if txt in ["GAS", "BRAKE", "<", ">", "HORN"]:
                    return
                click.play()
                return

func _diag_once():
    if diag_done or not ground_done:
        return
    diag_done = true
    _diag()

func _count_ground(n):
    var c = 0
    for ch in n.get_children():
        if ch is MeshInstance3D and ch.mesh is PlaneMesh:
            var mat = ch.material_override
            if mat is StandardMaterial3D and mat.albedo_texture != null:
                c += 1
    return c

func _diag():
    var look = main.get_node("Look")
    var sky = "PROCEDURAL"
    if look.sky_mat is PanoramaSkyMaterial:
        sky = "HDR"
    var gp = _find_file("res://Art/Textures", ["grass"], [".jpg", ".png"])
    var g = "NONE"
    if gp != null:
        g = gp.get_file()
    var cnt = _count_ground(main)
    for ch in main.get_children():
        if ch is Node3D and ch.get_script() != null:
            cnt += _count_ground(ch)
    main.get_node("Progress")._toast("SKY " + sky + "  GRASS " + g + "  GROUND " + str(cnt), 7.0)
