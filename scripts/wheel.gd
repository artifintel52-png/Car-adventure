extends Node3D

var main
var race
var prog
var inited = false
var t0 = 0.0
var layer
var wheel
var center = Vector2(365.0, 884.0)
var radius = 146.0
var touch_idx = -1
var grab_a = 0.0
var base_ang = 0.0
var ang = 0.0

func _process(delta):
if not inited:
t0 += delta
if t0 < 2.0:
return
main = get_parent()
race = main.get_node("Race")
prog = main.get_node("Progress")
if not prog.inited:
return
_setup()
inited = true
return
var show = (main.ctrl_mode == 3 and race.state != -1 and not race.credits_open and not prog.garage_open)
layer.visible = show
if not show:
touch_idx = -1
ang = 0.0
if touch_idx == -1:
ang = move_toward(ang, 0.0, 5.0 * delta)
wheel.rotation = ang
main.wheel_val = clamp(ang / 1.3, -1.0, 1.0)

func _setup():
var vp = get_viewport().get_visible_rect().size
var s = min(vp.x, vp.y) * 0.26
var m = s * 0.2
center = Vector2(m + s * 1.1, vp.y - s * 0.5 - m)
radius = s * 0.52
layer = CanvasLayer.new()
layer.layer = 2
add_child(layer)
var back = Polygon2D.new()
back.polygon = _circle(radius * 1.15, 48)
back.position = center
back.color = Color(0, 0, 0, 0.25)
layer.add_child(back)
wheel = Node2D.new()
wheel.position = center
layer.add_child(wheel)
var rim = Line2D.new()
rim.points = _circle(radius * 0.95, 48)
rim.closed = true
rim.width = 16.0
rim.default_color = Color(0.9, 0.9, 0.92, 0.85)
wheel.add_child(rim)
var spokes = [
[Vector2(-radius * 0.95, 0), Vector2(0, 0)],
[Vector2(radius * 0.95, 0), Vector2(0, 0)],
[Vector2(0, radius * 0.95), Vector2(0, 0)]]
for sp in spokes:
var l = Line2D.new()
l.points = PackedVector2Array(sp)
l.width = 14.0
l.default_color = Color(0.85, 0.85, 0.88, 0.85)
wheel.add_child(l)
var hub = Polygon2D.new()
hub.polygon = _circle(radius * 0.22, 24)
hub.color = Color(0.2, 0.2, 0.25, 0.95)
wheel.add_child(hub)
var mark = Polygon2D.new()
mark.polygon = PackedVector2Array([Vector2(-10, -radius * 0.95 - 8), Vector2(10, -radius * 0.95 - 8), Vector2(0, -radius * 0.95 + 18)])
mark.color = Color(1.0, 0.2, 0.2, 1.0)
wheel.add_child(mark)

func _circle(r, n):
var pts = PackedVector2Array()
for i in range(n):
var a = TAU * i / n
pts.append(Vector2(cos(a), sin(a)) * r)
return pts

func _a(p):
var v = p - center
return atan2(v.x, -v.y)

func _input(event):
if not inited or not layer.visible:
return
if event is InputEventScreenTouch:
if event.pressed:
if touch_idx == -1 and event.position.distance_to(center) < radius * 1.45 and event.position.distance_to(center) > 25.0:
touch_idx = event.index
grab_a = _a(event.position)
base_ang = ang
elif event.index == touch_idx:
touch_idx = -1
elif event is InputEventScreenDrag and event.index == touch_idx:
if event.position.distance_to(center) > 25.0:
var d = wrapf(_a(event.position) - grab_a, -PI, PI)
ang = clamp(base_ang + d, -2.1, 2.1)
