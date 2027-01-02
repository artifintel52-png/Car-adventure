extends Node3D

const MAX_SPEED = 38.0
const NITRO_BONUS = 14.0
const ACCEL = 7.0
const BRAKE_FORCE = 28.0
const FRICTION = 6.0
const MAX_REVERSE = 8.0
const TURN_RATE = 0.63
const GRIP_NORMAL = 9.0
const GRIP_DRIFT = 1.4
const DRIFT_MIN_SPEED = 12.0
const MAX_SKIDS = 160
const TILT_SIGN = 1.0

var speed = 0.0
var vel = Vector3.ZERO
var drifting = false
var drift_dir = 0.0
var drift_angle = 0.0
var cam_mode = 0
var skid_timer = 0.0
var skids = []
var smoke = []
var flames = []
var dmg_smoke = []
var touches = {}
var rects = {}
var panels = {}
var bars = {}
var speed_label
var drift_label
var info_label
var skid_mat
var car_base_basis
var city_node
var life_node
var ctrl_mode = 0
var quality = 2
var health = 100.0
var fuel = 100.0
var nitro = 60.0
var nitro_on = false
var hit_cd = 0.0
var spark_fx = null
var star_fx = null
var rev_t = 0.0
var rev_want = 0.0
var fire_fx = null
var grip_mult = 1.0
var lock_turn = false
var steer_in = 0.0
var wheel_val = 0.0
var cam_off = Vector3(0, 2.0, 4.8)
var look_off = Vector3(0, 1.0, 0)
var speed_mult = 1.0
var accel_mult = 1.0
var brake_mult = 1.0
var tire_mult = 1.0
var nitro_pow = 1.0
var handling_mult = 1.0
var dmg_mult = 1.0
var slider_rect
var slider_knob

@onready var pivot = $CarPivot
@onready var car = $CarPivot/Car
@onready var cam = $Camera3D
@onready var sun = $Sun

func _ready():
    get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    car_base_basis = car.transform.basis
    cam.near = 0.05
    _make_world()
    _make_effects()
    _apply_vfx()
    _add_city()
    _make_ui()
    set_ctrl(3)
    set_quality(1)

func _make_world():
    var env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.55, 0.75, 0.95)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.8, 0.8, 0.85)
    var we = WorldEnvironment.new()
    we.environment = env
    add_child(we)

    var ground = MeshInstance3D.new()
    var plane = PlaneMesh.new()
    plane.size = Vector2(600, 1600)
    ground.mesh = plane
    var gmat = StandardMaterial3D.new()
    gmat.albedo_color = Color(0.25, 0.45, 0.22)
    ground.material_override = gmat
    ground.position = Vector3(0, -0.02, -500)
    add_child(ground)

func _add_city():
    var city = Node3D.new()
    city.set_script(load("res://scripts/city.gd"))
    add_child(city)
    city_node = city
    var life = Node3D.new()
    life.set_script(load("res://scripts/life.gd"))
    add_child(life)
    life_node = life

func _make_effects():
    skid_mat = StandardMaterial3D.new()
    skid_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
    skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var mesh = SphereMesh.new()
    mesh.radius = 0.25
    mesh.height = 0.5
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.9, 0.9, 0.9, 0.35)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mesh.material = mat
    for x in [-0.85, 0.85]:
        var p = CPUParticles3D.new()
        p.mesh = mesh
        p.amount = 24
        p.lifetime = 0.9
        p.direction = Vector3(0, 1, 0)
        p.spread = 25.0
        p.initial_velocity_min = 0.5
        p.initial_velocity_max = 1.5
        p.gravity = Vector3(0, 0.4, 0)
        p.emitting = false
        p.position = Vector3(x, 0.2, 1.4)
        pivot.add_child(p)
        smoke.append(p)

    var fmesh = SphereMesh.new()
    fmesh.radius = 0.18
    fmesh.height = 0.36
    var fmat = StandardMaterial3D.new()
    fmat.albedo_color = Color(1.0, 0.55, 0.1, 0.8)
    fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fmesh.material = fmat
    for x in [-0.5, 0.5]:
        var f = CPUParticles3D.new()
        f.mesh = fmesh
        f.amount = 20
        f.lifetime = 0.35
        f.direction = Vector3(0, 0, 1)
        f.spread = 8.0
        f.initial_velocity_min = 6.0
        f.initial_velocity_max = 9.0
        f.gravity = Vector3.ZERO
        f.emitting = false
        f.position = Vector3(x, 0.45, 2.3)
        pivot.add_child(f)
        flames.append(f)

    var dmesh = SphereMesh.new()
    dmesh.radius = 0.35
    dmesh.height = 0.7
    var dmat = StandardMaterial3D.new()
    dmat.albedo_color = Color(0.15, 0.15, 0.15, 0.5)
    dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    dmesh.material = dmat
    var d = CPUParticles3D.new()
    d.mesh = dmesh
    d.amount = 16
    d.lifetime = 1.2
    d.direction = Vector3(0, 1, 0)
    d.spread = 20.0
    d.initial_velocity_min = 1.0
    d.initial_velocity_max = 2.0
    d.gravity = Vector3(0, 0.5, 0)
    d.emitting = false
    d.position = Vector3(0, 1.0, -1.3)
    pivot.add_child(d)
    dmg_smoke.append(d)

func _make_ui():
    var layer = CanvasLayer.new()
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    var s = min(vp.x, vp.y) * 0.26
    var m = s * 0.2
    var y = vp.y - s - m
    _add_button(layer, "left", "<", Rect2(m, y, s, s))
    _add_button(layer, "right", ">", Rect2(m * 2.0 + s, y, s, s))
    _add_button(layer, "brake", "BRAKE", Rect2(vp.x - 2.0 * s - 2.0 * m, y, s, s))
    _add_button(layer, "gas", "GAS", Rect2(vp.x - s - m, y, s, s))
    _add_button(layer, "cam", "CAM", Rect2(vp.x - s - m, m, s, s * 0.6))
    _add_button(layer, "nitro", "NITRO", Rect2(vp.x - s - m, y - 190.0, s, 170.0))
    slider_rect = Rect2(m, y, s * 2.0 + m, s)
    _add_button(layer, "slider", "< STEER >", slider_rect)
    slider_knob = ColorRect.new()
    slider_knob.size = Vector2(60.0, s)
    slider_knob.color = Color(1.0, 0.8, 0.2, 0.7)
    slider_knob.position = Vector2(slider_rect.position.x + slider_rect.size.x * 0.5 - 30.0, y)
    layer.add_child(slider_knob)

    _make_bar(layer, "fuel", "FUEL", Vector2(vp.x * 0.5 - 200.0, vp.y - 210.0), Color(0.3, 0.8, 1.0))
    _make_bar(layer, "health", "HEALTH", Vector2(vp.x * 0.5 - 200.0, vp.y - 150.0), Color(0.3, 1.0, 0.4))
    _make_bar(layer, "nitro", "NITRO", Vector2(vp.x * 0.5 - 200.0, vp.y - 90.0), Color(1.0, 0.6, 0.1))

    speed_label = Label.new()
    speed_label.position = Vector2(m, m)
    speed_label.add_theme_font_size_override("font_size", 40)
    layer.add_child(speed_label)
    drift_label = Label.new()
    drift_label.position = Vector2(vp.x * 0.5 - 120.0, m)
    drift_label.add_theme_font_size_override("font_size", 56)
    layer.add_child(drift_label)
    info_label = Label.new()
    info_label.position = Vector2(vp.x * 0.5 - 200.0, vp.y - 270.0)
    info_label.add_theme_font_size_override("font_size", 36)
    layer.add_child(info_label)

func _make_bar(layer, key, text, pos, color):
    var bg = ColorRect.new()
    bg.position = pos
    bg.size = Vector2(400.0, 30.0)
    bg.color = Color(0, 0, 0, 0.45)
    layer.add_child(bg)
    var fill = ColorRect.new()
    fill.position = pos
    fill.size = Vector2(400.0, 30.0)
    fill.color = color
    layer.add_child(fill)
    var l = Label.new()
    l.text = text
    l.position = pos + Vector2(8.0, -2.0)
    l.add_theme_font_size_override("font_size", 24)
    layer.add_child(l)
    bars[key] = fill

func _add_button(layer, key, text, rect):
    var box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    layer.add_child(box)
    var label = Label.new()
    label.text = text
    label.size = rect.size
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 36)
    box.add_child(label)
    rects[key] = rect
    panels[key] = box

func set_ctrl(m):
    ctrl_mode = m
    panels["left"].visible = (m != 2 and m != 3)
    panels["right"].visible = (m != 2 and m != 3)
    panels["slider"].visible = (m == 2)
    slider_knob.visible = (m == 2)

func set_quality(q):
    quality = q
    var scales = [0.6, 0.8, 1.0]
    get_viewport().scaling_3d_scale = scales[q]
    get_viewport().mesh_lod_threshold = [8.0, 3.0, 1.0][q]
    var qn = get_node_or_null("Quality")
    if qn != null:
        qn.apply(q)
    sun.shadow_enabled = (q == 2)

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            touches[event.index] = event.position
            if rects["cam"].has_point(event.position):
                cam_mode = 1 - cam_mode
        else:
            touches.erase(event.index)
    elif event is InputEventScreenDrag:
        touches[event.index] = event.position

func _is_down(key):
    for p in touches.values():
        if rects[key].has_point(p):
            return true
    return false

func _glow(key, down):
    var c = panels[key].color
    c.a = 0.55 if down else 0.25
    panels[key].color = c

func _add_skid():
    for x in [-0.85, 0.85]:
        var m = MeshInstance3D.new()
        var q = QuadMesh.new()
        q.size = Vector2(0.3, 0.8)
        m.mesh = q
        m.material_override = skid_mat
        add_child(m)
        var b = pivot.global_transform.basis * Basis(Vector3.RIGHT, -PI / 2.0)
        m.global_transform = Transform3D(b, pivot.global_transform * Vector3(x, 0.03, 1.4))
        skids.append(m)
        if skids.size() > MAX_SKIDS:
            var old = skids.pop_front()
            old.queue_free()

func _damage():
    if hit_cd > 0.0:
        return
    hit_cd = 0.4
    var amount = clamp(abs(speed) * 0.5, 3.0, 25.0) * dmg_mult
    health = max(0.0, health - amount)
    _sparks()

func _collide():
    if city_node == null:
        return
    var p = Vector2(pivot.global_position.x, pivot.global_position.z)
    var r = 1.6
    for rc in city_node.obstacles:
        var cx = clamp(p.x, rc.position.x, rc.end.x)
        var cy = clamp(p.y, rc.position.y, rc.end.y)
        var d = p - Vector2(cx, cy)
        var dist = d.length()
        if dist < r:
            var n = Vector2(0, 1)
            if dist > 0.001:
                n = d / dist
            var push = r - dist
            pivot.global_position.x += n.x * push
            pivot.global_position.z += n.y * push
            _damage()
            vel *= 0.4
            speed *= 0.6
            p = Vector2(pivot.global_position.x, pivot.global_position.z)

func _collide_movers():
    if life_node == null:
        return
    var p = Vector2(pivot.global_position.x, pivot.global_position.z)
    for m in life_node.movers:
        var q = Vector2(m["node"].global_position.x, m["node"].global_position.z)
        var d = p - q
        var dist = d.length()
        var lim = 1.6 + m["r"]
        if dist < lim:
            var n = Vector2(0, 1)
            if dist > 0.001:
                n = d / dist
            var push = lim - dist
            pivot.global_position.x += n.x * push
            pivot.global_position.z += n.y * push
            _damage()
            vel *= 0.5
            speed *= 0.7
            p = Vector2(pivot.global_position.x, pivot.global_position.z)

func _process(delta):
    hit_cd -= delta
    var left = _is_down("left") or Input.is_key_pressed(KEY_LEFT)
    var right = _is_down("right") or Input.is_key_pressed(KEY_RIGHT)
    var gas = (_is_down("gas") or Input.is_key_pressed(KEY_UP)) and fuel > 0.0
    var brake = _is_down("brake") or Input.is_key_pressed(KEY_DOWN)
    var nbtn = _is_down("nitro") or Input.is_key_pressed(KEY_SPACE)
    _glow("left", left)
    _glow("right", right)
    _glow("gas", gas)
    _glow("brake", brake)
    _glow("nitro", nbtn)

    var steer = 0.0
    if ctrl_mode == 2:
        var mid = slider_rect.position.x + slider_rect.size.x * 0.5
        for p in touches.values():
            if slider_rect.has_point(p):
                steer = clamp((p.x - mid) / (slider_rect.size.x * 0.5), -1.0, 1.0)
        slider_knob.position.x = mid - 30.0 + steer * (slider_rect.size.x * 0.5 - 30.0)
    else:
        if left:
            steer -= 1.0
        if right:
            steer += 1.0
        if ctrl_mode == 1:
            var acc = Input.get_accelerometer()
            var tilt = acc.y * TILT_SIGN
            if abs(acc.y) >= abs(acc.x):
                tilt = -acc.x
            if abs(tilt) > 0.8:
                steer = clamp(tilt / 4.0, -1.0, 1.0)

    if ctrl_mode == 3 or ctrl_mode == 1:
        steer = wheel_val
    steer_in = steer
    if lock_turn:
        steer = 0.0
    nitro_on = nbtn and nitro > 0.0 and fuel > 0.0
    if nitro_on:
        nitro = max(0.0, nitro - 35.0 * delta)
    elif drifting:
        nitro = min(100.0, nitro + 25.0 * delta)
    else:
        nitro = min(100.0, nitro + 2.0 * delta)

    var lateral = abs(vel.dot(pivot.global_transform.basis.x))
    if brake and abs(steer) > 0.15 and speed > DRIFT_MIN_SPEED:
        drifting = true
    if drifting:
        if abs(steer) > 0.15:
            drift_dir = sign(steer)
        if speed < 5.0:
            drifting = false
        elif not brake and lateral < 3.0:
            drifting = false

    var cap = MAX_SPEED * speed_mult
    if nitro_on:
        cap += NITRO_BONUS
    if health <= 0.0:
        cap *= 0.4
    if gas:
        speed += ACCEL * accel_mult * delta
    elif brake:
        if drifting:
            speed -= 4.0 * delta
        elif speed > 0.5:
            speed -= BRAKE_FORCE * brake_mult * delta
        else:
            speed -= 7.0 * delta
    else:
        speed = move_toward(speed, 0.0, FRICTION * delta)
    if nitro_on:
        speed += 22.0 * nitro_pow * delta
    if speed > cap:
        speed = move_toward(speed, cap, 14.0 * delta)
    speed = max(speed, -MAX_REVERSE)

    if gas:
        fuel = max(0.0, fuel - 1.2 * delta)
    else:
        fuel = max(0.0, fuel - 0.1 * delta)

    var turn_grip = clamp(speed / 8.0, -1.0, 1.0)
    var turn_amt = steer
    var rate = TURN_RATE * handling_mult
    if drifting:
        rate = TURN_RATE * 1.5
        if abs(steer) <= 0.15:
            turn_amt = drift_dir * 0.5
    pivot.rotate_y(-turn_amt * rate * turn_grip * delta)

    var forward = -pivot.global_transform.basis.z
    var grip = (GRIP_DRIFT if drifting else GRIP_NORMAL) * grip_mult * tire_mult
    vel = vel.lerp(forward * speed, clamp(grip * delta, 0.0, 1.0))
    vel.y = 0.0
    pivot.global_position += vel * delta

    _collide()
    _collide_movers()

    var refuel = false
    if city_node != null:
        var pp = Vector2(pivot.global_position.x, pivot.global_position.z)
        for st in city_node.stations:
            if pp.distance_to(st) < 9.0 and abs(speed) < 8.0:
                refuel = true
    if refuel:
        fuel = min(100.0, fuel + 40.0 * delta)
        health = min(100.0, health + 20.0 * delta)
        info_label.text = "REFUELING AND REPAIRING..."
    elif fuel <= 0.0:
        info_label.text = "OUT OF FUEL - FIND THE FUEL STATION"
    elif fuel < 20.0:
        info_label.text = "LOW FUEL"
    else:
        info_label.text = ""

    var target_angle = 0.0
    if drifting:
        target_angle = -drift_dir * 0.45
    drift_angle = lerp(drift_angle, target_angle, clamp(6.0 * delta, 0.0, 1.0))
    car.transform = Transform3D(Basis(Vector3.UP, drift_angle) * car_base_basis, car.transform.origin)

    for p in smoke:
        p.emitting = drifting
    for f in flames:
        f.emitting = nitro_on
    for dm in dmg_smoke:
        dm.emitting = health < 50.0
    if drifting:
        skid_timer -= delta
        if skid_timer <= 0.0:
            skid_timer = 0.04
            _add_skid()

    car.visible = (cam_mode == 0)
    var fov_target = 78.0
    if nitro_on:
        fov_target = 92.0
    cam.fov = lerp(cam.fov, fov_target, clamp(5.0 * delta, 0.0, 1.0))
    if cam_mode == 0:
        var target_pos = pivot.global_position + pivot.global_transform.basis * _cam_off_now(delta)
        cam.global_position = cam.global_position.lerp(target_pos, clamp(6.0 * delta, 0.0, 1.0))
        cam.look_at(pivot.global_position + _look_off_now(), Vector3.UP)
    else:
        cam.global_transform = pivot.global_transform * Transform3D(Basis(), Vector3(0, 1.15, -0.2))

    bars["fuel"].size.x = 400.0 * clamp(fuel / 100.0, 0.0, 1.0)
    bars["health"].size.x = 400.0 * clamp(health / 100.0, 0.0, 1.0)
    bars["nitro"].size.x = 400.0 * clamp(nitro / 100.0, 0.0, 1.0)
    var wtxt = ""
    if city_node != null:
        wtxt = "   W " + str(snapped(city_node.road_half, 0.1))
    speed_label.text = str(int(abs(speed) * 3.6)) + " km/h" + wtxt
    drift_label.text = "DRIFT!" if drifting else ""

func _fx_apply(p, file, size, col, additive, grow):
    var path = "res://VFX/particles/" + file
    if not ResourceLoader.exists(path):
        return
    var q = QuadMesh.new()
    q.size = Vector2(size, size)
    var m = StandardMaterial3D.new()
    m.albedo_texture = load(path)
    m.albedo_color = col
    m.vertex_color_use_as_albedo = true
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    m.billboard_keep_scale = true
    if additive:
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    q.material = m
    p.mesh = q
    var g = Gradient.new()
    g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
    g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
    p.color_ramp = g
    var c = Curve.new()
    c.add_point(Vector2(0.0, 0.5))
    c.add_point(Vector2(1.0, grow))
    p.scale_amount_curve = c
    p.angle_min = 0.0
    p.angle_max = 360.0

func _apply_vfx():
    for p in smoke:
        _fx_apply(p, "smoke_05.png", 1.6, Color(0.9, 0.9, 0.9, 0.7), false, 1.6)
    for f in flames:
        _fx_apply(f, "flame_03.png", 1.8, Color(1.8, 1.2, 0.6, 1.0), true, 0.6)
        f.amount = 32
        f.local_coords = true
        f.initial_velocity_min = 2.5
        f.initial_velocity_max = 4.0
        f.lifetime = 0.22
    for d in dmg_smoke:
        _fx_apply(d, "smoke_08.png", 2.0, Color(0.25, 0.25, 0.25, 0.85), false, 1.6)

func _sparks():
    if spark_fx == null:
        spark_fx = CPUParticles3D.new()
        spark_fx.amount = 24
        spark_fx.lifetime = 0.5
        spark_fx.one_shot = true
        spark_fx.explosiveness = 1.0
        spark_fx.direction = Vector3(0, 1, 0)
        spark_fx.spread = 70.0
        spark_fx.initial_velocity_min = 4.0
        spark_fx.initial_velocity_max = 9.0
        spark_fx.gravity = Vector3(0, -12.0, 0)
        spark_fx.emitting = false
        pivot.add_child(spark_fx)
        spark_fx.position = Vector3(0, 0.6, -2.0)
        _fx_apply(spark_fx, "spark_03.png", 0.5, Color(1.0, 0.8, 0.4, 1.0), true, 0.4)
    spark_fx.restart()
    spark_fx.emitting = true

func _stars():
    if star_fx == null:
        star_fx = CPUParticles3D.new()
        star_fx.amount = 18
        star_fx.lifetime = 0.9
        star_fx.one_shot = true
        star_fx.explosiveness = 0.9
        star_fx.direction = Vector3(0, 1, 0)
        star_fx.spread = 60.0
        star_fx.initial_velocity_min = 3.0
        star_fx.initial_velocity_max = 6.0
        star_fx.gravity = Vector3(0, -4.0, 0)
        star_fx.emitting = false
        pivot.add_child(star_fx)
        star_fx.position = Vector3(0, 2.0, 0)
        _fx_apply(star_fx, "star_06.png", 0.7, Color(1.0, 0.85, 0.3, 1.0), true, 0.5)
    star_fx.restart()
    star_fx.emitting = true

func _cam_off_now(delta):
    if lock_turn:
        rev_want = 0.0
    elif speed < -1.5:
        rev_want = 1.0
    elif speed > -0.5:
        rev_want = 0.0
    rev_t = move_toward(rev_t, rev_want, 2.0 * delta)
    return Vector3(cam_off.x, cam_off.y, lerp(cam_off.z, -cam_off.z, rev_t))

func _look_off_now():
    return Vector3(look_off.x, look_off.y, lerp(look_off.z, -look_off.z, rev_t))

func _fit_fx(length):
    var back = length * 0.5
    for p in smoke:
        p.position.z = back - 0.7
    for f in flames:
        f.position.z = back + 0.05
        f.position.y = 0.4
    for dm in dmg_smoke:
        dm.position.z = -(back - 1.0)
