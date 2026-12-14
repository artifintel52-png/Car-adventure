extends Node3D

const MAX_SPEED = 35.0
const ACCEL = 14.0
const BRAKE_FORCE = 28.0
const FRICTION = 6.0
const MAX_REVERSE = 8.0
const TURN_RATE = 1.8

var speed = 0.0
var touches = {}
var rects = {}
var panels = {}
var speed_label

@onready var pivot = $CarPivot
@onready var cam = $Camera3D

func _ready():
    _make_world()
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
    gmat.albedo_color = Color(0.28, 0.3, 0.28)
    ground.material_override = gmat
    add_child(ground)

    var rng = RandomNumberGenerator.new()
    rng.seed = 7
    for i in range(60):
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
    speed_label = Label.new()
    speed_label.position = Vector2(m, m)
    speed_label.add_theme_font_size_override("font_size", 40)
    layer.add_child(speed_label)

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

    if gas:
        speed += ACCEL * delta
    elif brake:
        if speed > 0.5:
            speed -= BRAKE_FORCE * delta
        else:
            speed -= ACCEL * 0.5 * delta
    else:
        speed = move_toward(speed, 0.0, FRICTION * delta)
    speed = clamp(speed, -MAX_REVERSE, MAX_SPEED)

    var grip = clamp(speed / 8.0, -1.0, 1.0)
    pivot.rotate_y(-steer * TURN_RATE * grip * delta)
    var forward = -pivot.global_transform.basis.z
    pivot.global_position += forward * speed * delta

    var target = pivot.global_position + pivot.global_transform.basis * Vector3(0, 2.2, 5.5)
    cam.global_position = cam.global_position.lerp(target, clamp(6.0 * delta, 0.0, 1.0))
    cam.look_at(pivot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
    speed_label.text = str(int(abs(speed) * 3.6)) + " km/h"
