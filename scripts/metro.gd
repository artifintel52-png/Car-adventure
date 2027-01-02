extends Node3D

const MX = 14000.0
const N = 14
const RAD = 2
const SIDE = 3.0
const CURB = 0.16
const FH = 3.2
const WALLS = [Color(0.93, 0.88, 0.75), Color(0.95, 0.85, 0.55), Color(0.9, 0.66, 0.64), Color(0.66, 0.8, 0.9), Color(0.72, 0.72, 0.72), Color(0.92, 0.92, 0.9), Color(0.8, 0.52, 0.42), Color(0.7, 0.85, 0.7), Color(0.3, 0.45, 0.6), Color(0.35, 0.55, 0.55)]

var main
var race
var prog
var world
var fleet
var inited = false
var t0 = 0.0
var active = false
var xs = []
var zs = []
var rwx = []
var rwz = []
var mats = {}
var win_mats = []
var chunks = {}
var queue = []
var root
var ground
var rng = RandomNumberGenerator.new()
var vehs = []
var btn_root
var rect_btn
var cur_a = -999
var cur_b = -999
var night_t = 0.0
var scan_t = 0.0
var built = false

func _old_process(delta):
    if not inited:
        t0 += delta
        if t0 < 7.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        world = main.get_node("World")
        fleet = main.get_node("Fleet")
        if not prog.inited or not world.inited:
            return
        _setup_city()
        return
    btn_root.visible = (race.state == -1 and not race.credits_open and not prog.garage_open and not fleet.cars_open)
    var on = bool(Engine.get_meta("metro", false)) and race.state == 3
    if on != active:
        active = on
        if on:
            _on_enter()
        else:
            _leave()
    if active:
        _tick(delta)

func _setup_city():
    inited = true
    rng.seed = 4242
    _make_grid()
    _make_mats()
    root = Node3D.new()
    root.position = Vector3(MX, 0.0, 0.0)
    root.visible = false
    add_child(root)
    ground = MeshInstance3D.new()
    var pm = PlaneMesh.new()
    pm.size = Vector2(9000.0, 9000.0)
    ground.mesh = pm
    ground.material_override = mats["ground"]
    ground.position = Vector3(MX, -0.06, 0.0)
    ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ground.visible = false
    add_child(ground)

func _hash(a, b, s):
    var h = (int(a) * 73856093) ^ (int(b) * 19349663) ^ (int(s) * 83492791)
    h = abs(h) % 100000
    return float(h) / 100000.0

func _make_grid():
    var n = 2 * N + 1
    xs.resize(n)
    zs.resize(n)
    rwx.resize(n)
    rwz.resize(n)
    xs[N] = 0.0
    zs[N] = 0.0
    for k in range(N + 1, n):
        xs[k] = xs[k - 1] + 70.0 + 70.0 * _hash(k, 1, 11)
        zs[k] = zs[k - 1] + 70.0 + 70.0 * _hash(k, 2, 23)
    for k in range(N - 1, -1, -1):
        xs[k] = xs[k + 1] - (70.0 + 70.0 * _hash(k + 1, 1, 11))
        zs[k] = zs[k + 1] - (70.0 + 70.0 * _hash(k + 1, 2, 23))
    for k in range(n):
        var a = _hash(k, 3, 31)
        rwx[k] = 9.0 + 9.0 * a
        if a > 0.8:
            rwx[k] = 20.0
        var b = _hash(k, 4, 37)
        rwz[k] = 9.0 + 9.0 * b
        if b > 0.8:
            rwz[k] = 20.0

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

func _tex(key):
    return null
    var p = _find_file("res://Art/Textures", [key], [".jpg", ".png"])
    if p == null:
        return null
    return load(p)

func _mat(tex, col, rough):
    var m = StandardMaterial3D.new()
    m.albedo_color = col
    if tex != null:
        m.albedo_texture = tex
    m.roughness = rough
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

func _make_mats():
    var vc = _mat(null, Color(1, 1, 1), 0.9)
    vc.vertex_color_use_as_albedo = true
    mats["vc"] = vc
    mats["road"] = _mat(_tex("road"), Color(0.85, 0.85, 0.85), 0.95)
    mats["walk"] = _mat(_tex("concrete"), Color(0.9, 0.9, 0.88), 0.9)
    mats["grass"] = _mat(_tex("grass"), Color(0.85, 0.95, 0.8), 1.0)
    var gm = _mat(_tex("grass"), Color(0.75, 0.85, 0.7), 1.0)
    gm.uv1_scale = Vector3(900.0, 900.0, 1.0)
    mats["ground"] = gm
    _pbr(mats["road"], "road")
    mats["road"].metallic_specular = 1.0
    mats["road"].clearcoat_enabled = true
    mats["road"].clearcoat_roughness = 0.35
    _pbr(mats["walk"], "concrete")
    _pbr(mats["grass"], "grass")
    _pbr(gm, "grass")
    var kit = get_parent().get_node_or_null("EnvKit")
    if kit != null:
        if kit.asphalt != null:
            mats["road"] = kit.asphalt
        if kit.pavement != null:
            mats["walk"] = kit.pavement
        if kit.ground != null:
            mats["grass"] = kit.ground
            mats["ground"] = kit.ground
    var lh = _mat(null, Color(1.0, 0.95, 0.8), 0.5)
    lh.emission_enabled = true
    lh.emission = Color(1.0, 0.9, 0.6)
    lh.emission_energy_multiplier = 0.0
    mats["lamphead"] = lh
    var sx = StandardMaterial3D.new()
    sx.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    sx.albedo_color = Color(1.0, 0.1, 0.1)
    mats["sig_x"] = sx
    var sz = StandardMaterial3D.new()
    sz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    sz.albedo_color = Color(0.1, 1.0, 0.2)
    mats["sig_z"] = sz
    for k in range(10):
        var arr = _tex_facade(k)
        var m = _mat(arr[0], Color(1, 1, 1), 0.85)
        m.emission_enabled = true
        m.emission_texture = arr[1]
        var pm = _facade_maps(k >= 8)
        m.normal_enabled = true
        m.normal_texture = pm[0]
        m.roughness_texture = pm[1]
        m.roughness = 1.0
        m.emission_energy_multiplier = 0.0
        mats["f" + str(k)] = m
        win_mats.append(m)
    for k in range(4):
        var arr2 = _tex_shop(k)
        var m2 = _mat(arr2[0], Color(1, 1, 1), 0.85)
        m2.emission_enabled = true
        m2.emission_texture = arr2[1]
        m2.emission_energy_multiplier = 0.0
        mats["s" + str(k)] = m2
        win_mats.append(m2)

func _tex_facade(k):
    var r = RandomNumberGenerator.new()
    r.seed = 900 + k * 31
    var W = 256
    var H = 128
    var img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
    var em = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
    var glass_t = k >= 8
    var wall = WALLS[k]
    img.fill(wall)
    em.fill(Color(0, 0, 0, 1))
    var frame = wall.darkened(0.35)
    var slab = wall.darkened(0.18)
    for fy in range(2):
        for bx in range(4):
            var ox = bx * 64
            var oy = fy * 64
            if glass_t:
                var g = Color(0.2 + r.randf() * 0.12, 0.35 + r.randf() * 0.12, 0.5 + r.randf() * 0.12)
                img.fill_rect(Rect2i(ox + 2, oy + 3, 60, 58), g)
                if r.randf() < 0.4:
                    em.fill_rect(Rect2i(ox + 4, oy + 5, 56, 54), Color(1.0, 0.9, 0.6, 1.0))
            else:
                var wx = ox + 14
                var wy = oy + 12
                img.fill_rect(Rect2i(wx - 3, wy - 3, 42, 40), frame)
                img.fill_rect(Rect2i(wx, wy, 36, 34), Color(0.18, 0.25, 0.32))
                if r.randf() < 0.55:
                    var ch = int(34.0 * r.randf_range(0.3, 0.9))
                    img.fill_rect(Rect2i(wx, wy, 36, ch), Color(r.randf_range(0.4, 0.9), r.randf_range(0.3, 0.8), r.randf_range(0.3, 0.8)))
                img.fill_rect(Rect2i(wx - 5, wy + 36, 46, 4), slab.darkened(0.1))
                if r.randf() < 0.2:
                    img.fill_rect(Rect2i(wx + 8, wy + 42, 20, 10), Color(0.8, 0.8, 0.82))
                if r.randf() < 0.45:
                    em.fill_rect(Rect2i(wx, wy, 36, 34), Color(1.0, 0.85, 0.5, 1.0))
        img.fill_rect(Rect2i(0, fy * 64 + 60, W, 4), slab)
    for bx in range(4):
        img.fill_rect(Rect2i(bx * 64, 0, 2, H), slab)
    img.generate_mipmaps()
    em.generate_mipmaps()
    return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(em)]

func _tex_shop(k):
    var r = RandomNumberGenerator.new()
    r.seed = 1700 + k * 53
    var W = 256
    var H = 96
    var img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
    var em = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
    img.fill(Color(0.55, 0.55, 0.52))
    em.fill(Color(0, 0, 0, 1))
    for bx in range(4):
        var ox = bx * 64
        var sc = Color.from_hsv(r.randf(), 0.7, 0.9)
        img.fill_rect(Rect2i(ox + 2, 4, 60, 20), sc)
        img.fill_rect(Rect2i(ox + 8, 10, r.randi_range(20, 46), 6), Color(1, 1, 1))
        em.fill_rect(Rect2i(ox + 2, 4, 60, 20), Color(sc.r * 0.6, sc.g * 0.6, sc.b * 0.6, 1.0))
        if r.randf() < 0.55:
            img.fill_rect(Rect2i(ox + 6, 28, 52, 64), Color(0.12, 0.1, 0.1))
            for s in range(3):
                for q in range(3):
                    img.fill_rect(Rect2i(ox + 10 + q * 16, 36 + s * 18, 12, 10), Color.from_hsv(r.randf(), 0.6, 0.9))
            img.fill_rect(Rect2i(ox + 4, 26, 56, 6), Color.from_hsv(r.randf(), 0.8, 0.9))
            em.fill_rect(Rect2i(ox + 6, 32, 52, 60), Color(1.0, 0.8, 0.45, 1.0))
        else:
            img.fill_rect(Rect2i(ox + 6, 28, 52, 64), Color(0.5, 0.52, 0.55))
            for s in range(0, 64, 6):
                img.fill_rect(Rect2i(ox + 6, 28 + s, 52, 2), Color(0.38, 0.4, 0.43))
    img.generate_mipmaps()
    em.generate_mipmaps()
    return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(em)]

func _make_ui():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    btn_root = Control.new()
    layer.add_child(btn_root)
    rect_btn = Rect2(vp.x * 0.5 + 220.0, 820.0, 340.0, 120.0)
    var box = ColorRect.new()
    box.position = rect_btn.position
    box.size = rect_btn.size
    box.color = Color(1, 1, 1, 0.25)
    btn_root.add_child(box)
    var l = Label.new()
    l.text = "SMART CITY"
    l.size = rect_btn.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", 38)
    box.add_child(l)
    btn_root.visible = false

func _input(event):
    if not inited or not btn_root.visible:
        return
    if event is InputEventScreenTouch and event.pressed:
        if rect_btn.has_point(event.position):
            get_viewport().set_input_as_handled()
            Engine.set_meta("ox", MX)
            Engine.set_meta("metro", true)
            race._start_free()

func _on_enter():
    root.visible = true
    ground.visible = true
    cur_a = -999
    cur_b = -999
    _place_player()
    _stream()
    if vehs.size() == 0:
        _make_vehicles()
    for v in vehs:
        v["ok"] = false
    prog._toast("METRO CITY", 3.0)

func _place_player():
    main.pivot.global_position = Vector3(MX - rwx[N] * 0.25, 0.0, 30.0)
    main.pivot.rotation = Vector3.ZERO
    main.speed = 0.0
    main.vel = Vector3.ZERO
    main.drifting = false
    var back = main.pivot.global_transform.basis * main.cam_off
    main.cam.global_position = main.pivot.global_position + back
    main.cam.look_at(main.pivot.global_position + main.look_off, Vector3.UP)

func _leave():
    root.visible = false
    ground.visible = false
    for key in chunks.keys().duplicate():
        _free_chunk(key)
    queue.clear()
    cur_a = -999
    cur_b = -999
    for v in vehs:
        v["node"].position = Vector3(99999.0, 0.0, 0.0)
        v["ok"] = false

func _st(sts, key):
    if not sts.has(key):
        var st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        sts[key] = st
    return sts[key]

func _q(st, a, b, c, d, n, u0, u1, u2, u3, col):
    var pts = [a, b, c, d]
    var uvs = [u0, u1, u2, u3]
    for k in [0, 2, 1, 0, 3, 2]:
        st.set_normal(n)
        st.set_color(col)
        st.set_uv(uvs[k])
        st.add_vertex(pts[k])

func _tri(st, a, b, c, col):
    var n = -((b - a).cross(c - a)).normalized()
    for p in [a, b, c]:
        st.set_normal(n)
        st.set_color(col)
        st.set_uv(Vector2.ZERO)
        st.add_vertex(p)

func _flat(st, x0, z0, x1, z1, y, us, col):
    var up = Vector3(0.0, 1.0, 0.0)
    _q(st, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), up, Vector2(x0 / us, z1 / us), Vector2(x1 / us, z1 / us), Vector2(x1 / us, z0 / us), Vector2(x0 / us, z0 / us), col)

func _wall(st, f, x0, z0, x1, z1, y0, y1, tu, tv, uo, col):
    var a = Vector3.ZERO
    var b = Vector3.ZERO
    var c = Vector3.ZERO
    var d = Vector3.ZERO
    var n = Vector3.ZERO
    if f == 0:
        a = Vector3(x1, y0, z0)
        b = Vector3(x0, y0, z0)
        c = Vector3(x0, y1, z0)
        d = Vector3(x1, y1, z0)
        n = Vector3(0, 0, -1)
    elif f == 1:
        a = Vector3(x0, y0, z1)
        b = Vector3(x1, y0, z1)
        c = Vector3(x1, y1, z1)
        d = Vector3(x0, y1, z1)
        n = Vector3(0, 0, 1)
    elif f == 2:
        a = Vector3(x0, y0, z0)
        b = Vector3(x0, y0, z1)
        c = Vector3(x0, y1, z1)
        d = Vector3(x0, y1, z0)
        n = Vector3(-1, 0, 0)
    else:
        a = Vector3(x1, y0, z1)
        b = Vector3(x1, y0, z0)
        c = Vector3(x1, y1, z0)
        d = Vector3(x1, y1, z1)
        n = Vector3(1, 0, 0)
    _q(st, a, b, c, d, n, Vector2(uo, tv), Vector2(uo + tu, tv), Vector2(uo + tu, 0.0), Vector2(uo, 0.0), col)

func _box(sts, key, x0, z0, x1, z1, y0, y1, col, tile):
    var st = _st(sts, key)
    _flat(st, x0, z0, x1, z1, y1, tile, col)
    for f in range(4):
        var ln = x1 - x0
        if f >= 2:
            ln = z1 - z0
        _wall(st, f, x0, z0, x1, z1, y0, y1, ln / tile, (y1 - y0) / tile, 0.0, col)

func _obs(rects, x0, z0, w, d):
    var rc = Rect2(MX + x0, z0, w, d)
    rects.append(rc)
    main.city_node.obstacles.append(rc)

func _roads(sts, a, b):
    var rs = _st(sts, "road")
    var hw = rwz[b] * 0.5
    _flat(rs, xs[a], zs[b] - hw, xs[a + 1], zs[b] + hw, 0.02, 8.0, Color(0.0, 0.0, 0.0, 1.0))
    var vw = rwx[a] * 0.5
    _flat(rs, xs[a] - vw, zs[b], xs[a] + vw, zs[b + 1], 0.02, 8.0, Color(0.5, 0.0, 0.0, 1.0))
    var pst = _st(sts, "vc")
    var yw = Color(0.95, 0.8, 0.15)
    var wh = Color(0.95, 0.95, 0.95)
    var sx0 = xs[a] + rwx[a] * 0.5 + 1.0
    var sx1 = xs[a + 1] - rwx[a + 1] * 0.5 - 1.0
    var sz0 = zs[b] + rwz[b] * 0.5 + 1.0
    var sz1 = zs[b + 1] - rwz[b + 1] * 0.5 - 1.0
    _hmarks(pst, sx0, sx1, zs[b], rwz[b], yw, wh)
    _vmarks(pst, sz0, sz1, xs[a], rwx[a], yw, wh)
    _zebra_h(pst, sx0, zs[b], rwz[b], wh)
    _zebra_h(pst, sx1 - 3.0, zs[b], rwz[b], wh)
    _zebra_v(pst, sz0, xs[a], rwx[a], wh)
    _zebra_v(pst, sz1 - 3.0, xs[a], rwx[a], wh)

func _hmarks(st, x0, x1, zc, w, yw, wh):
    if x1 - x0 < 6.0:
        return
    var y = 0.07
    if w >= 19.0:
        _flat(st, x0, zc - 0.25, x1, zc - 0.1, y, 4.0, yw)
        _flat(st, x0, zc + 0.1, x1, zc + 0.25, y, 4.0, yw)
    else:
        var x = x0 + 1.0
        while x + 3.0 < x1:
            _flat(st, x, zc - 0.08, x + 3.0, zc + 0.08, y, 4.0, wh)
            x += 7.0
    _flat(st, x0, zc - w * 0.5 + 0.5, x1, zc - w * 0.5 + 0.65, y, 4.0, wh)
    _flat(st, x0, zc + w * 0.5 - 0.65, x1, zc + w * 0.5 - 0.5, y, 4.0, wh)

func _vmarks(st, z0, z1, xc, w, yw, wh):
    if z1 - z0 < 6.0:
        return
    var y = 0.07
    if w >= 19.0:
        _flat(st, xc - 0.25, z0, xc - 0.1, z1, y, 4.0, yw)
        _flat(st, xc + 0.1, z0, xc + 0.25, z1, y, 4.0, yw)
    else:
        var z = z0 + 1.0
        while z + 3.0 < z1:
            _flat(st, xc - 0.08, z, xc + 0.08, z + 3.0, y, 4.0, wh)
            z += 7.0
    _flat(st, xc - w * 0.5 + 0.5, z0, xc - w * 0.5 + 0.65, z1, y, 4.0, wh)
    _flat(st, xc + w * 0.5 - 0.65, z0, xc + w * 0.5 - 0.5, z1, y, 4.0, wh)

func _zebra_h(st, xa, zc, w, col):
    var z = zc - w * 0.5 + 0.8
    while z + 0.5 < zc + w * 0.5 - 0.8:
        _flat(st, xa, z, xa + 3.0, z + 0.5, 0.07, 4.0, col)
        z += 1.0

func _zebra_v(st, za, xc, w, col):
    var x = xc - w * 0.5 + 0.8
    while x + 0.5 < xc + w * 0.5 - 0.8:
        _flat(st, x, za, x + 0.5, za + 3.0, 0.07, 4.0, col)
        x += 1.0

func _crown(st, x, y, z, rx, ry, col):
    var top = Vector3(x, y + ry, z)
    var bot = Vector3(x, y - ry * 0.7, z)
    var ring = []
    for k in range(6):
        var th = float(k) * TAU / 6.0
        ring.append(Vector3(x + cos(th) * rx, y, z + sin(th) * rx))
    for k in range(6):
        var p0 = ring[k]
        var p1 = ring[(k + 1) % 6]
        _tri(st, top, p0, p1, col)
        _tri(st, bot, p1, p0, col)

func _tree(sts, r, x, z):
    var st = _st(sts, "vc")
    if r.randf() < 0.2:
        var h = r.randf_range(6.5, 9.0)
        _box(sts, "vc", x - 0.15, z - 0.15, x + 0.15, z + 0.15, CURB, CURB + h, Color(0.4, 0.3, 0.2), 4.0)
        _crown(st, x, CURB + h, z, r.randf_range(2.0, 2.8), 0.7, Color(0.12, 0.38, 0.14))
    else:
        var h2 = r.randf_range(2.5, 4.5)
        _box(sts, "vc", x - 0.18, z - 0.18, x + 0.18, z + 0.18, CURB, CURB + h2, Color(0.38, 0.28, 0.18), 4.0)
        var g = Color(0.14 + r.randf() * 0.1, 0.36 + r.randf() * 0.15, 0.12 + r.randf() * 0.08)
        var cr = r.randf_range(1.5, 2.6)
        _crown(st, x, CURB + h2 + cr * 0.5, z, cr, cr, g)

func _street_trees(sts, r, bx0, bz0, bx1, bz1, dens):
    var x = bx0 + 6.0
    while x < bx1 - 6.0:
        if r.randf() < dens:
            _tree(sts, r, x, bz0 + 1.3)
        if r.randf() < dens:
            _tree(sts, r, x + 4.0, bz1 - 1.3)
        x += r.randf_range(14.0, 26.0)
    var z = bz0 + 6.0
    while z < bz1 - 6.0:
        if r.randf() < dens:
            _tree(sts, r, bx0 + 1.3, z)
        if r.randf() < dens:
            _tree(sts, r, bx1 - 1.3, z + 4.0)
        z += r.randf_range(14.0, 26.0)

func _lamp(sts, x, z, dark):
    _box(sts, "vc", x - 0.08, z - 0.08, x + 0.08, z + 0.08, CURB, CURB + 6.5, dark, 4.0)
    _box(sts, "lamphead", x - 0.5, z - 0.2, x + 0.5, z + 0.2, CURB + 6.5, CURB + 6.7, Color.WHITE, 4.0)

func _lamps(sts, bx0, bz0, bx1, bz1):
    var dark = Color(0.2, 0.2, 0.22)
    var x = bx0 + 10.0
    while x < bx1 - 10.0:
        _lamp(sts, x, bz0 + 0.7, dark)
        _lamp(sts, x + 14.0, bz1 - 0.7, dark)
        x += 28.0
    var z = bz0 + 10.0
    while z < bz1 - 10.0:
        _lamp(sts, bx0 + 0.7, z, dark)
        _lamp(sts, bx1 - 0.7, z + 14.0, dark)
        z += 28.0

func _signal_geo(sts, a, b):
    if rwx[a] < 12.0 and rwz[b] < 12.0:
        return
    var hx = rwx[a] * 0.5 + 0.9
    var hz = rwz[b] * 0.5 + 0.9
    var dark = Color(0.2, 0.2, 0.22)
    for sx in [-1.0, 1.0]:
        for sz in [-1.0, 1.0]:
            var px = xs[a] + sx * hx
            var pz = zs[b] + sz * hz
            _box(sts, "vc", px - 0.1, pz - 0.1, px + 0.1, pz + 0.1, CURB, CURB + 4.6, dark, 4.0)
            _box(sts, "sig_z", px - 0.3, pz - 0.3, px + 0.3, pz + 0.3, CURB + 4.1, CURB + 4.7, Color.WHITE, 4.0)
            _box(sts, "sig_x", px - 0.3, pz - 0.3, px + 0.3, pz + 0.3, CURB + 3.4, CURB + 4.0, Color.WHITE, 4.0)

func _find(arr, v):
    for k in range(arr.size() - 1):
        if v < arr[k + 1]:
            return k
    return arr.size() - 2

func _near_idx(arr, v):
    var best = 0
    var bd = 1.0e9
    for k in range(arr.size()):
        var d = abs(arr[k] - v)
        if d < bd:
            bd = d
            best = k
    return best

func _stream():
    var pp = main.pivot.global_position
    if bool(Engine.get_meta("walk", false)):
        pp = Engine.get_meta("walk_pos", pp)
    var ia = _find(xs, pp.x - MX)
    var ib = _find(zs, pp.z)
    if ia == cur_a and ib == cur_b:
        return
    cur_a = ia
    cur_b = ib
    queue.clear()
    for rr in range(RAD + 1):
        for da in range(-rr, rr + 1):
            for db in range(-rr, rr + 1):
                if max(abs(da), abs(db)) != rr:
                    continue
                var a = ia + da
                var b = ib + db
                if a < 0 or b < 0 or a > 2 * N - 1 or b > 2 * N - 1:
                    continue
                var key = Vector2i(a, b)
                if not chunks.has(key):
                    queue.append(key)
    var drop = []
    for key in chunks.keys():
        if abs(key.x - ia) > RAD + 1 or abs(key.y - ib) > RAD + 1:
            drop.append(key)
    for key in drop:
        _free_chunk(key)

func _gen_one():
    while queue.size() > 0:
        var key = queue.pop_front()
        if chunks.has(key):
            continue
        if abs(key.x - cur_a) > RAD or abs(key.y - cur_b) > RAD:
            continue
        _build(key.x, key.y)
        return

func _free_chunk(key):
    var c = chunks[key]
    for rc in c["rects"]:
        main.city_node.obstacles.erase(rc)
    c["node"].queue_free()
    chunks.erase(key)

func _build(a, b):
    var r = RandomNumberGenerator.new()
    r.seed = (a + 100) * 7919 + (b + 100) * 104729
    var sts = {}
    var rects = []
    _roads(sts, a, b)
    _signal_geo(sts, a, b)
    var bx0 = xs[a] + rwx[a] * 0.5
    var bx1 = xs[a + 1] - rwx[a + 1] * 0.5
    var bz0 = zs[b] + rwz[b] * 0.5
    var bz1 = zs[b + 1] - rwz[b + 1] * 0.5
    var ix0 = bx0 + SIDE
    var ix1 = bx1 - SIDE
    var iz0 = bz0 + SIDE
    var iz1 = bz1 - SIDE
    var da = float(a - N) + 0.5
    var db = float(b - N) + 0.5
    var dist = sqrt(da * da + db * db)
    var roll = r.randf()
    var kind = "outer"
    if dist < 3.5:
        kind = "core"
    elif dist < 8.0:
        kind = "mid"
    if dist > 2.0 and roll < 0.07:
        kind = "park"
    elif dist > 3.0 and dist < 12.0 and roll < 0.12:
        kind = "market"
    elif dist > 6.0 and roll < 0.16:
        kind = "plot"
    var pal = []
    for k in range(3):
        pal.append(r.randi_range(0, 7))
    _box(sts, "walk", bx0, bz0, bx1, bz1, 0.0, CURB, Color.WHITE, 4.0)
    if kind == "park" or kind == "plot":
        _flat(_st(sts, "grass"), ix0, iz0, ix1, iz1, CURB + 0.03, 6.0, Color.WHITE)
    if kind == "park":
        _park(sts, r, ix0, iz0, ix1, iz1)
    elif kind == "plot":
        for k in range(r.randi_range(3, 6)):
            _tree(sts, r, r.randf_range(ix0 + 2.0, ix1 - 2.0), r.randf_range(iz0 + 2.0, iz1 - 2.0))
        _building(sts, r, rects, pal, (ix0 + ix1) * 0.5, (iz0 + iz1) * 0.5, r.randf_range(9.0, 14.0), r.randf_range(8.0, 12.0), r.randi_range(1, 2), r.randi_range(0, 3), false, kind)
    else:
        var inner = _ring(sts, r, rects, pal, kind, ix0, iz0, ix1, iz1)
        if kind == "market":
            _market(sts, r, rects, inner[0], inner[1], inner[2], inner[3])
        else:
            var iw = inner[2] - inner[0]
            var idp = inner[3] - inner[1]
            if iw >= 20.0 and idp >= 20.0:
                if r.randf() < 0.65:
                    var fl = r.randi_range(1, 4)
                    if kind == "core":
                        fl = r.randi_range(4, 8)
                    _building(sts, r, rects, pal, inner[0] + iw * 0.5, inner[1] + idp * 0.5, iw * r.randf_range(0.55, 0.9), idp * r.randf_range(0.55, 0.9), fl, r.randi_range(0, 3), false, kind)
                else:
                    for k in range(r.randi_range(3, 8)):
                        _tree(sts, r, r.randf_range(inner[0], inner[2]), r.randf_range(inner[1], inner[3]))
    var dens = 0.5
    if kind == "outer":
        dens = 0.75
    elif kind == "core":
        dens = 0.3
    _street_trees(sts, r, bx0, bz0, bx1, bz1, dens)
    _lamps(sts, bx0, bz0, bx1, bz1)
    _street_extras(sts, r, rects, a, b, bx0, bz0, bx1, bz1, kind)
    var mesh = ArrayMesh.new()
    for k in sts.keys():
        var st = sts[k]
        if k == "road" or k == "walk" or k == "grass" or k.begins_with("f"):
            st.generate_tangents()
        st.set_material(mats[k])
        st.commit(mesh)
    var mi = MeshInstance3D.new()
    mi.mesh = mesh
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.visibility_range_end = 380.0
    root.add_child(mi)
    chunks[Vector2i(a, b)] = {"node": mi, "rects": rects}

func _ring(sts, r, rects, pal, kind, ix0, iz0, ix1, iz1):
    var bw = ix1 - ix0
    var bd = iz1 - iz0
    var P = {"kind": kind, "wmin": 9.0, "wmax": 16.0, "fmin": 1, "fmax": 3, "gap": 4.0, "shops": false}
    var dlo = 9.0
    var dhi = 16.0
    if kind == "core":
        P["wmin"] = 14.0
        P["wmax"] = 30.0
        P["fmin"] = 5
        P["fmax"] = 12
        P["gap"] = 1.0
        P["shops"] = true
        dlo = 14.0
        dhi = 26.0
    elif kind == "mid":
        P["wmin"] = 10.0
        P["wmax"] = 22.0
        P["fmin"] = 3
        P["fmax"] = 6
        P["gap"] = 2.0
        P["shops"] = r.randf() < 0.6
        dlo = 12.0
        dhi = 20.0
    elif kind == "market":
        P["wmin"] = 7.0
        P["wmax"] = 12.0
        P["fmin"] = 1
        P["fmax"] = 2
        P["gap"] = 0.5
        P["shops"] = true
    var dN = clamp(r.randf_range(dlo, dhi), 6.0, bd * 0.4)
    var dS = clamp(r.randf_range(dlo, dhi), 6.0, bd * 0.4)
    var dW = clamp(r.randf_range(dlo, dhi), 6.0, bw * 0.4)
    var dE = clamp(r.randf_range(dlo, dhi), 6.0, bw * 0.4)
    _side(sts, r, rects, pal, P, 0, ix0, ix1, iz0, dN)
    _side(sts, r, rects, pal, P, 1, ix0, ix1, iz1, dS)
    _side(sts, r, rects, pal, P, 2, iz0 + dN, iz1 - dS, ix0, dW)
    _side(sts, r, rects, pal, P, 3, iz0 + dN, iz1 - dS, ix1, dE)
    return [ix0 + dW + 3.0, iz0 + dN + 3.0, ix1 - dE - 3.0, iz1 - dS - 3.0]

func _side(sts, r, rects, pal, P, side, a0, a1, edge, depth):
    var pos = a0
    while a1 - pos >= P["wmin"]:
        var w = r.randf_range(P["wmin"], P["wmax"])
        if a1 - pos - w < P["wmin"] * 0.8:
            w = a1 - pos
        var dep = depth * r.randf_range(0.78, 1.0)
        var floors = r.randi_range(P["fmin"], P["fmax"])
        if P["kind"] == "core" and r.randf() < 0.12:
            floors = r.randi_range(14, 20)
        var cx = 0.0
        var cz = 0.0
        var bw = w
        var bd = dep
        if side == 0:
            cx = pos + w * 0.5
            cz = edge + dep * 0.5
        elif side == 1:
            cx = pos + w * 0.5
            cz = edge - dep * 0.5
        elif side == 2:
            cz = pos + w * 0.5
            cx = edge + dep * 0.5
            bw = dep
            bd = w
        else:
            cz = pos + w * 0.5
            cx = edge - dep * 0.5
            bw = dep
            bd = w
        _building(sts, r, rects, pal, cx, cz, bw, bd, floors, side, P["shops"], P["kind"])
        pos += w + r.randf_range(0.0, P["gap"])

func _building(sts, r, rects, pal, cx, cz, w, d, floors, front, shops, kind):
    var x0 = cx - w * 0.5
    var x1 = cx + w * 0.5
    var z0 = cz - d * 0.5
    var z1 = cz + d * 0.5
    var fk = pal[r.randi_range(0, pal.size() - 1)]
    if kind == "core" and floors >= 8 and r.randf() < 0.55:
        fk = 8 + r.randi_range(0, 1)
    var fkey = "f" + str(fk)
    var skey = "s" + str(r.randi_range(0, 3))
    var uo = float(r.randi_range(0, 3))
    var top = CURB + float(floors) * FH
    for f in range(4):
        var ln = w
        if f >= 2:
            ln = d
        var tu = float(max(1, int(round(ln / 12.0))))
        if shops and f == front:
            _wall(_st(sts, skey), f, x0, z0, x1, z1, CURB, CURB + FH, tu, 1.0, uo, Color.WHITE)
        else:
            _wall(_st(sts, fkey), f, x0, z0, x1, z1, CURB, CURB + FH, tu, 0.5, uo, Color.WHITE)
        if floors > 1:
            _wall(_st(sts, fkey), f, x0, z0, x1, z1, CURB + FH, top, tu, float(floors - 1) * 0.5, uo, Color.WHITE)
    var rc = Color(0.34, 0.33, 0.32).lerp(Color(0.55, 0.32, 0.26), r.randf())
    _flat(_st(sts, "vc"), x0, z0, x1, z1, top, 4.0, rc)
    if floors <= 7 and r.randf() < 0.55:
        var tx = x0 + w * r.randf_range(0.25, 0.7)
        var tz = z0 + d * r.randf_range(0.25, 0.7)
        _box(sts, "vc", tx, tz, tx + 1.6, tz + 1.6, top, top + 1.5, Color(0.1, 0.1, 0.12), 4.0)
    if r.randf() < 0.3:
        _box(sts, "vc", x0 + 0.5, z0 + 0.5, x0 + 3.2, z0 + 3.2, top, top + 2.4, rc.lightened(0.15), 4.0)
    _details(sts, r, x0, z0, x1, z1, w, d, floors, front, shops, kind, top, rc, fkey, uo)
    _obs(rects, x0, z0, w, d)

func _market(sts, r, rects, x0, z0, x1, z1):
    var x = x0 + 2.0
    while x < x1 - 4.0:
        var z = z0 + 2.0
        while z < z1 - 4.0:
            if r.randf() < 0.75:
                var col = Color.from_hsv(r.randf(), 0.65, 0.85)
                var sw = r.randf_range(2.6, 3.6)
                var sd = r.randf_range(2.0, 2.8)
                _box(sts, "vc", x, z, x + sw, z + sd, CURB, CURB + 2.0, Color(0.5, 0.42, 0.3), 4.0)
                _box(sts, "vc", x - 0.3, z - 0.3, x + sw + 0.3, z + sd + 0.3, CURB + 2.0, CURB + 2.15, col, 4.0)
                _obs(rects, x, z, sw, sd)
            z += 7.0
        x += 8.0

func _park(sts, r, ix0, iz0, ix1, iz1):
    for k in range(r.randi_range(10, 20)):
        _tree(sts, r, r.randf_range(ix0 + 2.0, ix1 - 2.0), r.randf_range(iz0 + 2.0, iz1 - 2.0))
    var px = (ix0 + ix1) * 0.5
    var pz = (iz0 + iz1) * 0.5
    _box(sts, "vc", px - 3.0, pz - 3.0, px + 3.0, pz + 3.0, CURB, CURB + 0.3, Color(0.72, 0.66, 0.56), 4.0)
    _box(sts, "vc", px - 3.4, pz - 3.4, px + 3.4, pz + 3.4, CURB + 3.0, CURB + 3.3, Color(0.55, 0.25, 0.2), 4.0)
    for sx in [-2.8, 2.8]:
        for sz in [-2.8, 2.8]:
            _box(sts, "vc", px + sx - 0.12, pz + sz - 0.12, px + sx + 0.12, pz + sz + 0.12, CURB, CURB + 3.0, Color(0.85, 0.82, 0.75), 4.0)

func _night():
    var d = clamp(sin(world.tod * TAU) * 2.5 + 0.25, 0.0, 1.0)
    var nt = 1.0 - d
    for m in win_mats:
        m.emission_energy_multiplier = nt * 1.6
    mats["lamphead"].emission_energy_multiplier = nt * 3.0
    _road_wet(world.rain_amt)

func _signals():
    var st = world.sig_state
    var cz = Color(0.1, 1.0, 0.2)
    var cx = Color(1.0, 0.1, 0.1)
    if st == 1:
        cz = Color(1.0, 0.85, 0.1)
    elif st == 2:
        cz = Color(1.0, 0.1, 0.1)
        cx = Color(0.1, 1.0, 0.2)
    mats["sig_z"].albedo_color = cz
    mats["sig_x"].albedo_color = cx

func _tick(delta):
    scan_t -= delta
    if scan_t <= 0.0:
        scan_t = 0.4
        _stream()
    _gen_one()
    night_t -= delta
    if night_t <= 0.0:
        night_t = 1.0
        _night()
    _signals()
    if _in_city():
        _move_vehicles(delta)
    else:
        _hide_vehicles()

func _range(node, dist_end):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist_end
    for ch in node.get_children():
        _range(ch, dist_end)

func _make_vehicles():
    var kinds = ["car", "car", "car", "rick", "bus", "car", "rick", "car", "car", "rick", "car", "bus"]
    for k in kinds:
        var h = world._build_vehicle(k, rng)
        add_child(h)
        _range(h, 300.0)
        var ln = 4.5
        var offs = [0.0]
        if k == "rick":
            ln = 2.8
        elif k == "bus":
            ln = 10.5
            offs = [-3.5, 0.0, 3.5]
        for o in offs:
            var pt = Node3D.new()
            pt.position = Vector3(0, 0, o)
            h.add_child(pt)
            main.life_node.movers.append({"node": pt, "r": 1.0})
        h.position = Vector3(99999.0, 0.0, 0.0)
        vehs.append({"node": h, "len": ln, "axis": 0, "line": N, "dir": 1.0, "s": 0.0, "v": 0.0, "vmax": rng.randf_range(8.0, 14.0), "off": 0.0, "ok": false})

func _respawn(v, px, pz):
    for tries in range(10):
        var axis = rng.randi_range(0, 1)
        var dv = 1.0
        if rng.randf() < 0.5:
            dv = -1.0
        var line = 0
        var s = 0.0
        if axis == 0:
            line = clamp(_near_idx(zs, pz) + rng.randi_range(-1, 1), 1, 2 * N - 1)
            s = px + rng.randf_range(-220.0, 220.0)
            if abs(s - px) < 50.0 and abs(zs[line] - pz) < 20.0:
                continue
            s = clamp(s, xs[1], xs[2 * N - 1])
        else:
            line = clamp(_near_idx(xs, px) + rng.randi_range(-1, 1), 1, 2 * N - 1)
            s = pz + rng.randf_range(-220.0, 220.0)
            if abs(s - pz) < 50.0 and abs(xs[line] - px) < 20.0:
                continue
            s = clamp(s, zs[1], zs[2 * N - 1])
        var free = true
        for o in vehs:
            if o != v and o["ok"] and o["axis"] == axis and o["line"] == line and o["dir"] == dv and abs(o["s"] - s) < 24.0:
                free = false
        if not free:
            continue
        v["axis"] = axis
        v["line"] = line
        v["dir"] = dv
        v["s"] = s
        v["v"] = 0.0
        if axis == 0:
            v["off"] = -dv * rwz[line] * 0.25
        else:
            v["off"] = dv * rwx[line] * 0.25
        v["ok"] = true
        return
    v["ok"] = false

func _move_vehicles(delta):
    var pp = main.pivot.global_position
    var px = pp.x - MX
    var pz = pp.z
    for v in vehs:
        var n = v["node"]
        if v["ok"]:
            var dxp = 0.0
            var dzp = 0.0
            if v["axis"] == 0:
                dxp = v["s"] - px
                dzp = zs[v["line"]] - pz
            else:
                dxp = xs[v["line"]] - px
                dzp = v["s"] - pz
            if dxp * dxp + dzp * dzp > 270.0 * 270.0:
                v["ok"] = false
        if not v["ok"]:
            _respawn(v, px, pz)
            if not v["ok"]:
                n.position = Vector3(99999.0, 0.0, 0.0)
                continue
        var dirv = v["dir"]
        var target = v["vmax"]
        for o in vehs:
            if o != v and o["ok"] and o["axis"] == v["axis"] and o["line"] == v["line"] and o["dir"] == dirv:
                var ahead = (o["s"] - v["s"]) * dirv
                if ahead > 0.0:
                    var gap = ahead - (o["len"] + v["len"]) * 0.5
                    if gap < 16.0:
                        target = min(target, max(0.0, (gap - 2.0) * 0.8))
        var arr = xs
        var wd = rwx
        var ownw = rwz[v["line"]]
        if v["axis"] == 1:
            arr = zs
            wd = rwz
            ownw = rwx[v["line"]]
        var best = 1.0e9
        var bk = -1
        for k in range(arr.size()):
            var dd = (arr[k] - v["s"]) * dirv
            if dd > 0.0 and dd < best:
                best = dd
                bk = k
        if bk >= 0 and (wd[bk] >= 12.0 or ownw >= 12.0):
            var stop_d = best - wd[bk] * 0.5 - 2.5 - v["len"] * 0.5
            if stop_d > -1.0 and stop_d < 24.0:
                var green = false
                if v["axis"] == 1:
                    green = (world.sig_state == 0)
                else:
                    green = (world.sig_state == 2)
                if not green:
                    target = min(target, max(0.0, (stop_d - 0.5) * 0.9))
        var acc = 3.5
        if target < v["v"]:
            acc = 9.0
        v["v"] = move_toward(v["v"], target, acc * delta)
        v["s"] += dirv * v["v"] * delta
        if v["axis"] == 0:
            n.position = Vector3(MX + v["s"], 0.0, zs[v["line"]] + v["off"])
            n.rotation.y = -PI * 0.5 * dirv
        else:
            n.position = Vector3(MX + xs[v["line"]] + v["off"], 0.0, v["s"])
            if dirv > 0.0:
                n.rotation.y = PI
            else:
                n.rotation.y = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 4.5:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        world = main.get_node("World")
        fleet = main.get_node("Fleet")
        if not prog.inited:
            return
        inited = true
        _make_ui()
        return
    btn_root.visible = (race.state == -1 and not race.credits_open and not prog.garage_open and not fleet.cars_open)
    var on = bool(Engine.get_meta("metro", false)) and race.state == 3
    if on != active:
        if on and not built:
            built = true
            prog._toast("BUILDING METRO CITY...", 2.5)
            _setup_city()
        active = on
        if on:
            _on_enter()
        else:
            _leave()
    if active:
        _tick(delta)

func _in_city():
    var pp = main.pivot.global_position
    if bool(Engine.get_meta("walk", false)):
        pp = Engine.get_meta("walk_pos", main.cam.global_position)
    var px = pp.x - MX
    return px > xs[0] - 60.0 and px < xs[2 * N] + 60.0 and pp.z > zs[0] - 60.0 and pp.z < zs[2 * N] + 60.0

func _hide_vehicles():
    for v in vehs:
        if v["ok"]:
            v["ok"] = false
            v["node"].position = Vector3(99999.0, 0.0, 0.0)

func _pbr(m, key):
    return
    var n = _find_file("res://Art/Textures", [key, "normalgl"], [".jpg", ".png"])
    if n != null:
        m.normal_enabled = true
        m.normal_texture = load(n)
        m.normal_scale = 1.2
    var r = _find_file("res://Art/Textures", [key, "roughness"], [".jpg", ".png"])
    if r != null:
        m.roughness_texture = load(r)
        m.roughness = 1.0
    var o = _find_file("res://Art/Textures", [key, "ambientocclusion"], [".jpg", ".png"])
    if o != null:
        m.ao_enabled = true
        m.ao_texture = load(o)
        m.ao_light_affect = 0.6

func _facade_maps(glass_t):
    var hm = Image.create_empty(256, 128, false, Image.FORMAT_RGBA8)
    var rg = Image.create_empty(256, 128, false, Image.FORMAT_RGBA8)
    hm.fill(Color(0.5, 0.5, 0.5, 1.0))
    rg.fill(Color(0.85, 0.85, 0.85, 1.0))
    for fy in range(2):
        for bx in range(4):
            var ox = bx * 64
            var oy = fy * 64
            if glass_t:
                hm.fill_rect(Rect2i(ox + 2, oy + 3, 60, 58), Color(0.3, 0.3, 0.3, 1.0))
                rg.fill_rect(Rect2i(ox + 2, oy + 3, 60, 58), Color(0.1, 0.1, 0.1, 1.0))
            else:
                var wx = ox + 14
                var wy = oy + 12
                hm.fill_rect(Rect2i(wx - 3, wy - 3, 42, 40), Color(0.72, 0.72, 0.72, 1.0))
                hm.fill_rect(Rect2i(wx, wy, 36, 34), Color(0.2, 0.2, 0.2, 1.0))
                hm.fill_rect(Rect2i(wx - 5, wy + 36, 46, 4), Color(0.85, 0.85, 0.85, 1.0))
                rg.fill_rect(Rect2i(wx, wy, 36, 34), Color(0.1, 0.1, 0.1, 1.0))
        hm.fill_rect(Rect2i(0, fy * 64 + 60, 256, 4), Color(0.65, 0.65, 0.65, 1.0))
    hm.bump_map_to_normal_map(4.0)
    hm.generate_mipmaps()
    rg.generate_mipmaps()
    return [ImageTexture.create_from_image(hm), ImageTexture.create_from_image(rg)]

func _fbox(sts, front, x0, z0, x1, z1, a, b, d0, d1, y0, y1, col):
    if front == 0:
        _box(sts, "vc", x0 + a, z0 - d1, x0 + b, z0 - d0, y0, y1, col, 4.0)
    elif front == 1:
        _box(sts, "vc", x0 + a, z1 + d0, x0 + b, z1 + d1, y0, y1, col, 4.0)
    elif front == 2:
        _box(sts, "vc", x0 - d1, z0 + a, x0 - d0, z0 + b, y0, y1, col, 4.0)
    else:
        _box(sts, "vc", x1 + d0, z0 + a, x1 + d1, z0 + b, y0, y1, col, 4.0)

func _details(sts, r, x0, z0, x1, z1, w, d, floors, front, shops, kind, top, rc, fkey, uo):
    var edge = rc.lightened(0.25)
    _box(sts, "vc", x0 - 0.1, z0 - 0.1, x1 + 0.1, z0 + 0.2, top, top + 0.9, edge, 4.0)
    _box(sts, "vc", x0 - 0.1, z1 - 0.2, x1 + 0.1, z1 + 0.1, top, top + 0.9, edge, 4.0)
    _box(sts, "vc", x0 - 0.1, z0 + 0.2, x0 + 0.2, z1 - 0.2, top, top + 0.9, edge, 4.0)
    _box(sts, "vc", x1 - 0.2, z0 + 0.2, x1 + 0.1, z1 - 0.2, top, top + 0.9, edge, 4.0)
    var fl = w
    if front >= 2:
        fl = d
    if shops:
        var col = Color.from_hsv(r.randf(), 0.7, 0.85)
        _fbox(sts, front, x0, z0, x1, z1, 0.2, fl - 0.2, 0.0, 1.3, CURB + 2.6, CURB + 2.75, col)
        var col2 = Color.from_hsv(r.randf(), 0.6, 0.9)
        _fbox(sts, front, x0, z0, x1, z1, 0.4, fl - 0.4, 0.0, 0.25, CURB + 2.85, CURB + 3.55, col2)
    elif floors <= 3 and kind == "outer" and fl > 8.0:
        var wc = Color(0.85, 0.8, 0.7).lerp(Color(0.7, 0.55, 0.45), r.randf())
        var mid = fl * 0.5
        _fbox(sts, front, x0, z0, x1, z1, 0.0, mid - 1.3, 1.4, 1.65, CURB, CURB + 1.5, wc)
        _fbox(sts, front, x0, z0, x1, z1, mid + 1.3, fl, 1.4, 1.65, CURB, CURB + 1.5, wc)
    if floors >= 3 and (kind == "mid" or kind == "outer"):
        var n = int(min(3.0, floor(fl / 5.5)))
        for fi in range(1, floors, 2):
            var yb = CURB + float(fi) * FH
            for k in range(n):
                var cc = fl * (float(k) + 0.5) / float(n)
                _fbox(sts, front, x0, z0, x1, z1, cc - 1.3, cc + 1.3, 0.0, 1.1, yb, yb + 0.15, Color(0.75, 0.75, 0.72))
                _fbox(sts, front, x0, z0, x1, z1, cc - 1.3, cc + 1.3, 1.0, 1.1, yb + 0.15, yb + 1.05, Color(0.25, 0.27, 0.3))
    for k in range(r.randi_range(0, 4)):
        var ac = r.randf_range(1.0, fl - 1.0)
        var fy = CURB + float(r.randi_range(1, max(1, floors - 1))) * FH + 1.0
        _fbox(sts, front, x0, z0, x1, z1, ac - 0.4, ac + 0.4, 0.0, 0.45, fy, fy + 0.5, Color(0.82, 0.83, 0.85))
    if floors >= 9:
        var ins = min(w, d) * 0.14
        var t2 = 2
        var top2 = top + float(t2) * FH
        for f in range(4):
            var ln = w - 2.0 * ins
            if f >= 2:
                ln = d - 2.0 * ins
            var tu = float(max(1, int(round(ln / 12.0))))
            _wall(_st(sts, fkey), f, x0 + ins, z0 + ins, x1 - ins, z1 - ins, top, top2, tu, float(t2) * 0.5, uo, Color.WHITE)
        _flat(_st(sts, "vc"), x0 + ins, z0 + ins, x1 - ins, z1 - ins, top2, 4.0, rc)
        var cx = (x0 + x1) * 0.5
        var cz = (z0 + z1) * 0.5
        _box(sts, "vc", cx - 0.05, cz - 0.05, cx + 0.05, cz + 0.05, top2, top2 + 5.0, Color(0.2, 0.2, 0.22), 4.0)

func _street_extras(sts, r, rects, a, b, bx0, bz0, bx1, bz1, kind):
    var vc = _st(sts, "vc")
    var sx0 = xs[a] + rwx[a] * 0.5 + 8.0
    var sx1 = xs[a + 1] - rwx[a + 1] * 0.5 - 8.0
    var sz0 = zs[b] + rwz[b] * 0.5 + 8.0
    var sz1 = zs[b + 1] - rwz[b + 1] * 0.5 - 8.0
    if sx1 > sx0:
        for k in range(r.randi_range(1, 3)):
            var side = 1.0
            if r.randf() < 0.5:
                side = -1.0
            _manhole(vc, r.randf_range(sx0, sx1), zs[b] + rwz[b] * 0.25 * side)
        if rwz[b] < 13.0 and r.randf() < 0.5:
            _bump_h(sts, r.randf_range(sx0, sx1), zs[b], rwz[b])
    if sz1 > sz0:
        for k in range(r.randi_range(0, 2)):
            var side2 = 1.0
            if r.randf() < 0.5:
                side2 = -1.0
            _manhole(vc, xs[a] + rwx[a] * 0.25 * side2, r.randf_range(sz0, sz1))
        if rwx[a] < 13.0 and r.randf() < 0.5:
            _bump_v(sts, r.randf_range(sz0, sz1), xs[a], rwx[a])
    if bx1 - bx0 > 30.0:
        if rwz[b] >= 12.0 and r.randf() < 0.35:
            _busstop(sts, r.randf_range(bx0 + 12.0, bx1 - 12.0), bz0 + 1.7, -1.0)
        if rwz[b + 1] >= 12.0 and r.randf() < 0.35:
            _busstop(sts, r.randf_range(bx0 + 12.0, bx1 - 12.0), bz1 - 1.7, 1.0)
        for k in range(r.randi_range(0, 2)):
            _bench(sts, r.randf_range(bx0 + 8.0, bx1 - 8.0), bz0 + 1.6)
        for k in range(r.randi_range(0, 2)):
            _bench(sts, r.randf_range(bx0 + 8.0, bx1 - 8.0), bz1 - 1.6)
        for k in range(r.randi_range(1, 4)):
            _bin(sts, r.randf_range(bx0 + 6.0, bx1 - 6.0), bz0 + 1.2, Color(0.15, 0.5, 0.25))
        if kind != "core" and r.randf() < 0.6:
            _pole_line(sts, rects, bx0, bx1, bz1 - 0.9)
        if sx1 > sx0 and r.randf() < 0.15:
            var cx = r.randf_range(sx0, sx1)
            for k in range(3):
                _cone(vc, cx + float(k) * 1.5, zs[b] + rwz[b] * 0.5 - 1.2)

func _manhole(st, x, z):
    var c = Vector3(x, 0.08, z)
    var col = Color(0.16, 0.16, 0.17)
    for k in range(8):
        var a0 = float(k) * TAU / 8.0
        var a1 = float(k + 1) * TAU / 8.0
        _tri(st, c, c + Vector3(cos(a0) * 0.45, 0.0, sin(a0) * 0.45), c + Vector3(cos(a1) * 0.45, 0.0, sin(a1) * 0.45), col)

func _bump_h(sts, x, zc, w):
    var n = int((w - 1.0) / 0.7)
    var st = _st(sts, "vc")
    for i in range(n):
        var z0 = zc - w * 0.5 + 0.5 + float(i) * 0.7
        var col = Color(0.95, 0.8, 0.1)
        if i % 2 == 1:
            col = Color(0.08, 0.08, 0.08)
        _flat(st, x, z0, x + 3.0, z0 + 0.7, 0.09, 4.0, col)

func _bump_v(sts, z, xc, w):
    var n = int((w - 1.0) / 0.7)
    var st = _st(sts, "vc")
    for i in range(n):
        var x0 = xc - w * 0.5 + 0.5 + float(i) * 0.7
        var col = Color(0.95, 0.8, 0.1)
        if i % 2 == 1:
            col = Color(0.08, 0.08, 0.08)
        _flat(st, x0, z, x0 + 0.7, z + 3.0, 0.09, 4.0, col)

func _busstop(sts, x, z, s):
    var roof = Color(0.2, 0.5, 0.75)
    var post = Color(0.25, 0.27, 0.3)
    var zb = z - s * 0.72
    _box(sts, "vc", x - 1.6, z - 0.8, x + 1.6, z + 0.8, CURB + 2.6, CURB + 2.7, roof, 4.0)
    for px in [-1.55, 1.55]:
        for pz in [-0.75, 0.75]:
            _box(sts, "vc", x + px - 0.05, z + pz - 0.05, x + px + 0.05, z + pz + 0.05, CURB, CURB + 2.6, post, 4.0)
    _box(sts, "vc", x - 1.55, min(zb, zb + s * 0.08), x + 1.55, max(zb, zb + s * 0.08), CURB + 0.4, CURB + 2.4, Color(0.55, 0.75, 0.88), 4.0)
    var zz = z - s * 0.4
    _box(sts, "vc", x - 1.2, zz - 0.18, x + 1.2, zz + 0.18, CURB + 0.45, CURB + 0.52, Color(0.5, 0.35, 0.2), 4.0)

func _bench(sts, x, z):
    var wood = Color(0.5, 0.35, 0.2)
    var iron = Color(0.2, 0.2, 0.22)
    _box(sts, "vc", x - 0.8, z - 0.2, x + 0.8, z + 0.2, CURB + 0.45, CURB + 0.52, wood, 4.0)
    _box(sts, "vc", x - 0.8, z + 0.17, x + 0.8, z + 0.22, CURB + 0.55, CURB + 0.95, wood, 4.0)
    _box(sts, "vc", x - 0.7, z - 0.15, x - 0.62, z + 0.15, CURB, CURB + 0.45, iron, 4.0)
    _box(sts, "vc", x + 0.62, z - 0.15, x + 0.7, z + 0.15, CURB, CURB + 0.45, iron, 4.0)

func _bin(sts, x, z, col):
    _box(sts, "vc", x - 0.22, z - 0.22, x + 0.22, z + 0.22, CURB, CURB + 0.85, col, 4.0)
    _box(sts, "vc", x - 0.25, z - 0.25, x + 0.25, z + 0.25, CURB + 0.85, CURB + 0.92, Color(0.1, 0.1, 0.1), 4.0)

func _pole_line(sts, rects, bx0, bx1, z):
    var wood = Color(0.3, 0.24, 0.18)
    var wire = Color(0.08, 0.08, 0.08)
    var x = bx0 + 8.0
    var prev = -1.0e9
    while x < bx1 - 8.0:
        _box(sts, "vc", x - 0.12, z - 0.12, x + 0.12, z + 0.12, CURB, CURB + 8.5, wood, 4.0)
        _box(sts, "vc", x - 0.1, z - 0.9, x + 0.1, z + 0.9, CURB + 7.7, CURB + 7.82, wood, 4.0)
        _obs(rects, x - 0.2, z - 0.2, 0.4, 0.4)
        if prev > -1.0e8:
            for zo in [-0.8, 0.0, 0.8]:
                _box(sts, "vc", prev, z + zo - 0.02, x, z + zo + 0.02, CURB + 7.8, CURB + 7.84, wire, 4.0)
        prev = x
        x += 36.0

func _cone(st, x, z):
    _crown(st, x, 0.39, z, 0.2, 0.32, Color(1.0, 0.45, 0.1))

func _road_wet(w):
    for key in ["road", "walk"]:
        var m = mats[key]
        if m is ShaderMaterial:
            m.set_shader_parameter("wet", w)
        else:
            m.roughness = lerp(0.85, 0.4, w)
