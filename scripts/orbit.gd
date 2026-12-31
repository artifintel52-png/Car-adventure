extends Node3D

var main
var race
var prog
var wild
var inited = false
var t0 = 0.0
var yaw = 0.0
var pitch = 0.0
var idx = -1
var zone = Rect2(560.0, 108.0, 1400.0, 630.0)

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        prog = main.get_node("Progress")
        wild = main.get_node("Wild")
        var vp = get_viewport().get_visible_rect().size
        zone = Rect2(vp.x * 0.24, vp.y * 0.1, vp.x * 0.6, vp.y * 0.58)
        inited = true
        return
    if race.state != 3:
        yaw = 0.0
        pitch = 0.0
        idx = -1
        return
    if bool(Engine.get_meta("walk", false)) or race.credits_open or prog.garage_open or main.cam_mode != 0:
        return
    if main._is_down("gas") or main._is_down("brake"):
        yaw = lerp(yaw, 0.0, clamp(7.0 * delta, 0.0, 1.0))
        pitch = lerp(pitch, 0.0, clamp(7.0 * delta, 0.0, 1.0))
    if abs(yaw) < 0.003 and abs(pitch) < 0.003:
        return
    var pv = main.pivot.global_position
    var gy = pv.y
    if wild.inited and wild.was_active:
        gy = wild.cam_ground
    var base = Vector3(pv.x, gy, pv.z)
    var tgt = base + main._look_off_now()
    var off = base + main.pivot.global_transform.basis * main._cam_off_now(0.0) - tgt
    off = off.rotated(Vector3.UP, yaw)
    var h = Vector3(off.x, 0.0, off.z)
    if h.length() > 0.01:
        off = off.rotated(Vector3.UP.cross(h.normalized()), -pitch)
    var cp = tgt + off
    cp.y = max(cp.y, gy + 0.8)
    main.cam.global_position = cp
    main.cam.look_at(tgt, Vector3.UP)

func _input(event):
    if not inited or race.state != 3:
        return
    if bool(Engine.get_meta("walk", false)) or race.credits_open or prog.garage_open:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            if idx == -1 and zone.has_point(event.position):
                idx = event.index
        elif event.index == idx:
            idx = -1
    elif event is InputEventScreenDrag and event.index == idx:
        yaw = clamp(yaw - event.relative.x * 0.006, -3.2, 3.2)
        pitch = clamp(pitch + event.relative.y * 0.004, -0.1, 0.7)
