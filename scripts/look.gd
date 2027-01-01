extends Node3D

var main
var race
var world
var mis
var inited = false
var t0 = 0.0
var env
var sky_mat
var hud_layer
var world_layer
var arrow2d
var arrow2d_bg
var arrow3d
var arrow_mat
var disc
var disc_mat
var beams = []
var lamps = []
var beam_mat
var fest
var fest_mat
var fest_t = 0.0
var bob_t = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 2.0:
            return
        _setup()
        return
    var s = sin(world.tod * TAU)
    var d = clamp(s * 2.5 + 0.25, 0.0, 1.0)
    _update_sky(s, d)
    _update_car_lights(d)
    _cockpit_fix()
    var in_menu = (race.state == -1)
    if hud_layer != null:
        hud_layer.visible = (not in_menu and not bool(Engine.get_meta("walk", false)))
    if world_layer != null:
        world_layer.visible = not in_menu
    _update_arrows(delta)
    _update_festival(delta)

func _setup():
    inited = true
    main = get_parent()
    race = main.get_node("Race")
    world = main.get_node("World")
    mis = main.get_node("Missions")
    for c in main.get_children():
        if c is CanvasLayer:
            hud_layer = c
        if c is WorldEnvironment:
            env = c.environment
    for c in world.get_children():
        if c is CanvasLayer:
            world_layer = c
    _theme()
    _make_sky()
    _make_vignette()
    _outline_buttons()
    _make_car_lights()
    _make_arrows()
    _make_festival()

func _theme():
    var th = ThemeDB.get_default_theme()
    th.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.95))
    th.set_constant("outline_size", "Label", 7)
    th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
    th.set_constant("shadow_offset_x", "Label", 2)
    th.set_constant("shadow_offset_y", "Label", 3)

func _make_sky():
    if env == null:
        return
    sky_mat = _new_sky_mat()
    var sk = Sky.new()
    sk.sky_material = sky_mat
    sk.radiance_size = Sky.RADIANCE_SIZE_128
    env.sky = sk
    env.background_mode = Environment.BG_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.adjustment_enabled = true
    env.adjustment_saturation = 1.2
    env.adjustment_contrast = 1.06

func _update_sky(s, d):
    if sky_mat is PanoramaSkyMaterial:
        _pano_energy(d)
        return
    if sky_mat == null:
        return
    var rain = world.rain_amt
    var top = Color(0.01, 0.02, 0.06).lerp(Color(0.22, 0.48, 0.9), d)
    var hor = Color(0.04, 0.06, 0.14).lerp(Color(0.7, 0.83, 0.95), d)
    if abs(s) < 0.3 and rain < 0.5:
        hor = hor.lerp(Color(1.0, 0.55, 0.3), (1.0 - abs(s) / 0.3) * 0.6)
    top = top.lerp(Color(0.45, 0.47, 0.52), rain * 0.7)
    hor = hor.lerp(Color(0.55, 0.57, 0.6), rain * 0.7)
    sky_mat.sky_top_color = top
    sky_mat.sky_horizon_color = hor
    sky_mat.ground_horizon_color = hor
    sky_mat.ground_bottom_color = hor.darkened(0.3)

func _make_vignette():
    var layer = CanvasLayer.new()
    layer.layer = -1
    add_child(layer)
    var g = Gradient.new()
    g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
    g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5)])
    var tex = GradientTexture2D.new()
    tex.gradient = g
    tex.fill = GradientTexture2D.FILL_RADIAL
    tex.fill_from = Vector2(0.5, 0.5)
    tex.fill_to = Vector2(1.0, 0.5)
    tex.width = 256
    tex.height = 128
    var tr = TextureRect.new()
    tr.texture = tex
    tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    tr.stretch_mode = TextureRect.STRETCH_SCALE
    tr.size = get_viewport().get_visible_rect().size
    tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(tr)

func _border(box):
    var p = Panel.new()
    p.size = box.size
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sb = StyleBoxFlat.new()
    sb.bg_color = Color(0, 0, 0, 0)
    sb.border_color = Color(1, 1, 1, 0.55)
    sb.set_border_width_all(3)
    sb.set_corner_radius_all(14)
    p.add_theme_stylebox_override("panel", sb)
    box.add_child(p)

func _outline_buttons():
    for k in main.panels:
        _border(main.panels[k])

func _lamp(parent, mesh, mat, pos):
    var m = MeshInstance3D.new()
    m.mesh = mesh
    m.material_override = mat
    m.position = pos
    parent.add_child(m)
    lamps.append(m)

func _make_car_lights():
    var a = main.pivot.global_transform.affine_inverse() * _bounds(main.car)
    var front = a.position.z
    var rear = a.position.z + a.size.z
    var hx = a.size.x * 0.32
    var hy = a.position.y + a.size.y * 0.32
    var lamp = SphereMesh.new()
    lamp.radius = 0.2
    lamp.height = 0.4
    var hm = StandardMaterial3D.new()
    hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hm.albedo_color = Color(1.0, 0.97, 0.8)
    var tm = StandardMaterial3D.new()
    tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tm.albedo_color = Color(1.0, 0.1, 0.1)
    beam_mat = StandardMaterial3D.new()
    beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    beam_mat.albedo_color = Color(1.0, 0.95, 0.75, 0.0)
    var cone = CylinderMesh.new()
    cone.top_radius = 0.12
    cone.bottom_radius = 2.6
    cone.height = 16.0
    for x in [-hx, hx]:
        _lamp(main.pivot, lamp, hm, Vector3(x, hy, front - 0.02))
        var b = MeshInstance3D.new()
        b.mesh = cone
        b.material_override = beam_mat
        b.rotation_degrees = Vector3(90.0, 0.0, 0.0)
        b.position = Vector3(x, hy, front - 8.0)
        b.visible = false
        main.pivot.add_child(b)
        beams.append(b)

func _update_car_lights(d):
    if beam_mat == null:
        return
    var a = (1.0 - d) * 0.2
    beam_mat.albedo_color = Color(1.0, 0.95, 0.75, a)
    for b in beams:
        b.visible = a > 0.01 and main.cam_mode == 0 and main.get_node("Fleet").is_police()

func _make_arrows():
    var vp = get_viewport().get_visible_rect().size
    var layer = CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    var pts = PackedVector2Array([Vector2(0, -62), Vector2(40, 0), Vector2(15, 0), Vector2(15, 52), Vector2(-15, 52), Vector2(-15, 0), Vector2(-40, 0)])
    arrow2d_bg = Polygon2D.new()
    arrow2d_bg.polygon = pts
    arrow2d_bg.color = Color(0, 0, 0, 0.55)
    arrow2d_bg.scale = Vector2(1.22, 1.18)
    arrow2d_bg.position = Vector2(vp.x * 0.5, 280.0)
    layer.add_child(arrow2d_bg)
    arrow2d = Polygon2D.new()
    arrow2d.polygon = pts
    arrow2d.color = Color(1.0, 0.85, 0.1)
    arrow2d.position = Vector2(vp.x * 0.5, 280.0)
    layer.add_child(arrow2d)
    arrow2d.visible = false
    arrow2d_bg.visible = false
    mis.needle.color = Color(0, 0, 0, 0)
    mis.marker.mesh = null

    arrow3d = Node3D.new()
    add_child(arrow3d)
    arrow_mat = StandardMaterial3D.new()
    arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    arrow_mat.albedo_color = Color(1.0, 0.85, 0.1)
    var head = CylinderMesh.new()
    head.top_radius = 1.5
    head.bottom_radius = 0.0
    head.height = 2.4
    var stem = CylinderMesh.new()
    stem.top_radius = 0.5
    stem.bottom_radius = 0.5
    stem.height = 2.4
    var mh = MeshInstance3D.new()
    mh.mesh = head
    mh.material_override = arrow_mat
    mh.position = Vector3(0, 1.2, 0)
    arrow3d.add_child(mh)
    var ms = MeshInstance3D.new()
    ms.mesh = stem
    ms.material_override = arrow_mat
    ms.position = Vector3(0, 3.6, 0)
    arrow3d.add_child(ms)
    arrow3d.visible = false
    var dm = CylinderMesh.new()
    dm.top_radius = 6.0
    dm.bottom_radius = 6.0
    dm.height = 0.04
    disc_mat = StandardMaterial3D.new()
    disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    disc_mat.albedo_color = Color(1.0, 0.85, 0.1, 0.25)
    disc = MeshInstance3D.new()
    disc.mesh = dm
    disc.material_override = disc_mat
    disc.visible = false
    add_child(disc)

func _update_arrows(delta):
    bob_t += delta
    var on = mis.active >= 0 and not mis.board_open
    arrow2d.visible = on
    arrow2d_bg.visible = on
    arrow2d.rotation = mis.needle.rotation
    arrow2d_bg.rotation = mis.needle.rotation
    var show3 = on and mis.marker.visible
    arrow3d.visible = show3
    disc.visible = show3
    if show3:
        var c = mis.marker_mat.albedo_color
        arrow_mat.albedo_color = Color(c.r, c.g, c.b, 1.0)
        disc_mat.albedo_color = Color(c.r, c.g, c.b, 0.25)
        var p = mis.marker.position
        arrow3d.position = Vector3(p.x, 3.5 + sin(bob_t * 3.0) * 0.5, p.z)
        arrow3d.rotation.y += delta * 1.8
        disc.position = Vector3(p.x, 0.06, p.z)

func _make_festival():
    var rng = RandomNumberGenerator.new()
    rng.seed = 21
    var w = main.city_node.road_half
    var spots = []
    var z = -25.0
    while z > -975.0:
        for i in range(17):
            var t = float(i) / 16.0
            spots.append(Vector3(lerp(-(w + 2.0), w + 2.0, t), 7.5 - 1.5 * sin(t * PI), z))
        z -= 35.0
    for side in [-1.0, 1.0]:
        var zz = -15.0
        while zz > -985.0:
            spots.append(Vector3(side * (w + 2.2), 4.2, zz))
            zz -= 3.0
    var mm = MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    var sph = SphereMesh.new()
    sph.radius = 0.32
    sph.height = 0.64
    sph.radial_segments = 8
    sph.rings = 4
    mm.mesh = sph
    mm.instance_count = spots.size()
    for i in range(spots.size()):
        mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
        mm.set_instance_color(i, Color.from_hsv(rng.randf(), 0.85, 1.0))
    fest_mat = StandardMaterial3D.new()
    fest_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fest_mat.vertex_color_use_as_albedo = true
    fest = MultiMeshInstance3D.new()
    fest.multimesh = mm
    fest.material_override = fest_mat
    add_child(fest)

func _update_festival(delta):
    fest.visible = world.festival
    fest_t += delta
    var v = 0.8 + 0.2 * sin(fest_t * 4.0)
    fest_mat.albedo_color = Color(v, v, v)

func _bounds(node):
    var result = AABB()
    var first = true
    var stack = [node]
    while stack.size() > 0:
        var cur = stack.pop_back()
        if cur is MeshInstance3D and cur.mesh != null:
            var box = cur.global_transform * cur.get_aabb()
            if first:
                result = box
                first = false
            else:
                result = result.merge(box)
        for ch in cur.get_children():
            stack.append(ch)
    return result

func _cockpit_fix():
    var outside = (main.cam_mode == 0)
    for l in lamps:
        l.visible = outside and main.get_node("Fleet").is_police()
    for p in main.smoke:
        p.visible = outside
    for f in main.flames:
        f.visible = outside
    for dm in main.dmg_smoke:
        dm.visible = outside

func _new_sky_mat():
    var path = _find_hdr()
    if ResourceLoader.exists(path):
        var pm = PanoramaSkyMaterial.new()
        pm.panorama = load(path)
        return pm
    return ProceduralSkyMaterial.new()

func _pano_energy(d):
    var rain = world.rain_amt
    sky_mat.energy_multiplier = lerp(0.05, 1.0, d) * (1.0 - 0.5 * rain)

func _find_hdr():
    var dir = DirAccess.open("res://Art/Sky")
    if dir == null:
        return ""
    for f in dir.get_files():
        var n = f
        if n.ends_with(".import"):
            n = n.substr(0, n.length() - 7)
        if n.ends_with(".hdr") or n.ends_with(".exr"):
            return "res://Art/Sky/" + n
    return ""
