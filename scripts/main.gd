extends Node3D

const MAX_SPEED = 38.0
const ACCEL = 14.0
const BRAKE_FORCE = 28.0
const FRICTION = 6.0
const MAX_REVERSE = 8.0
const TURN_RATE = 1.8
const GRIP_NORMAL = 9.0
const GRIP_DRIFT = 1.4
const DRIFT_MIN_SPEED = 12.0
const MAX_SKIDS = 160

var speed = 0.0
var vel = Vector3.ZERO
var drifting = false
var drift_angle = 0.0
var cam_mode = 0
var skid_timer = 0.0
var skids = []
var smoke = []
var touches = {}
var rects = {}
var panels = {}
var speed_label
var drift_label
var skid_mat
var car_base_basis

@onready var pivot = $CarPivot
@onready var car = $CarPivot/Car
@onready var cam = $Camera3D

func _ready():
    car_base_basis = car.transform.basis
    cam.near = 0.05
    _make_world()
    _make_effects()
    _add_city()
    _make_ui()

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
    plane.size = Vector2(600, 600)
    ground.mesh = plane
    var gmat = StandardMaterial3D.new()
    gmat.albedo_color = Color(0.25, 0.45, 0.22)
    ground.material_override = gmat
    add_child(ground)

    var rng = RandomNumberGenerator.new()
    rng.seed = 7
    for i in range(0):
        var m = MeshInstance3D.new()
        var b = BoxMesh.new()
        b.size = Vector3(1.5, rng.randf_range(1.0, 4.0), 1.5)
        m.mesh = b
        var x = rng.randf_range(-80.0, 80.0)
        if abs(x) < 6.0:
            x += 12.0
        m.position = Vector3(x, b.size.y / 2.0, rng.randf_range(-150.0, 20.0))
        var mm = StandardMaterial3D.new()
        mm.albedo_color = Color.from_hsv(rng.randf(), 0.5, 0.9)
        m.material_override = mm
        add_child(m)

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
    speed_label = Label.new()
    speed_label.position = Vector2(m, m)
    speed_label.add_theme_font_size_override("font_size", 40)
    layer.add_child(speed_label)
    drift_label = Label.new()
    drift_label.position = Vector2(vp.x * 0.5 - 120.0, m)
    drift_label.add_theme_font_size_override("font_size", 56)
    layer.add_child(drift_label)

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

func _process(delta):
    var left = _is_down("left") or Input.is_key_pressed(KEY_LEFT)
    var right = _is_down("right") or Input.is_key_pressed(KEY_RIGHT)
    var gas = _is_down("gas") or Input.is_key_pressed(KEY_UP)
    var brake = _is_down("brake") or Input.is_key_pressed(KEY_DOWN)
    _glow("left", left)
    _glow("right", right)
    _glow("gas", gas)
    _glow("brake", brake)

    var steer = 0.0
    if left:
        steer -= 1.0
    if right:
        steer += 1.0

    var lateral = abs(vel.dot(pivot.global_transform.basis.x))
    if brake and steer != 0.0 and speed > DRIFT_MIN_SPEED:
        drifting = true
    elif lateral < 2.0 or speed < 5.0:
        drifting = false

    if gas:
        speed += ACCEL * delta
    elif brake:
        if drifting:
            speed -= 4.0 * delta
        elif speed > 0.5:
            speed -= BRAKE_FORCE * delta
        else:
            speed -= ACCEL * 0.5 * delta
    else:
        speed = move_toward(speed, 0.0, FRICTION * delta)
    speed = clamp(speed, -MAX_REVERSE, MAX_SPEED)

    var turn_grip = clamp(speed / 8.0, -1.0, 1.0)
    var rate = TURN_RATE * (1.5 if drifting else 1.0)
    pivot.rotate_y(-steer * rate * turn_grip * delta)

    var forward = -pivot.global_transform.basis.z
    var grip = GRIP_DRIFT if drifting else GRIP_NORMAL
    vel = vel.lerp(forward * speed, clamp(grip * delta, 0.0, 1.0))
    vel.y = 0.0
    pivot.global_position += vel * delta

    var target_angle = 0.0
    if drifting:
        target_angle = -steer * 0.45
    drift_angle = lerp(drift_angle, target_angle, clamp(6.0 * delta, 0.0, 1.0))
    car.transform = Transform3D(Basis(Vector3.UP, drift_angle) * car_base_basis, car.transform.origin)

    for p in smoke:
        p.emitting = drifting
    if drifting:
        skid_timer -= delta
        if skid_timer <= 0.0:
            skid_timer = 0.04
            _add_skid()

    car.visible = (cam_mode == 0)
    if cam_mode == 0:
        var target_pos = pivot.global_position + pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
        cam.global_position = cam.global_position.lerp(target_pos, clamp(6.0 * delta, 0.0, 1.0))
        cam.look_at(pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    else:
        cam.global_transform = pivot.global_transform * Transform3D(Basis(), Vector3(0, 1.15, -0.2))

    speed_label.text = str(int(abs(speed) * 3.6)) + " km/h"
    drift_label.text = "DRIFT!" if drifting else ""

func _add_city():
    var city = Node3D.new()
    city.set_script(load("res://scripts/city.gd"))
    add_child(city)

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
            vel *= 0.5
            speed *= 0.7
            p = Vector2(pivot.global_position.x, pivot.global_position.z)
EOFgit add -A
git commit -m "Fix road and buildings, add collisions, people and animals"
git pull --rebase

sed -i 's/^var city_node$/var city_node\nvar life_node/' scripts/main.gd
cd ~/Car-adventure
SRC=$(find -L ~/storage/shared -maxdepth 3 -type d -name Art -path "*Unity project*" 2>/dev/null | head -n 1)
cp -r "$SRC/People" Art/
cp -r "$SRC/Animals" Art/
du -sh Art/People Art/Animals
for f in shopkeeper pedestrian officeworker student farmer trafficpolice; do ls Art/People/people_mixamo_$f.fbx; done
for f in talking walk sitting digging trafficdirect; do ls Art/People/Animations/anim_mixamo_$f.fbx; done


cd ~/Car-adventure
cat > main.tscn << 'EOF'
[gd_scene format=3]

[ext_resource type="PackedScene" path="res://Art/Cars/police_mike/scene.gltf" id="1"]

[node name="Main" type="Node3D"]

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.7071, 0.7071, 0, -0.7071, 0.7071, 0, 5, 0)

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.9848, 0.1736, 0, -0.1736, 0.9848, 0, 2, 5.5)

[node name="Car" parent="." instance=ExtResource("1")]
transform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, 0, 0, 0)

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
            vel *= 0.5
            speed *= 0.7
            p = Vector2(pivot.global_position.x, pivot.global_position.z)
