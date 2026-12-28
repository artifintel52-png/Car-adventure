extends Node3D

const TOKENS = ["wheel", "tire", "tyre", "rueda", "roue", "hubcap"]
const SKIP = ["steer", "arch", "well", "spare", "brake", "caliper", "disc", "fender", "mudguard", "wiper"]

var main
var fleet
var prog
var inited = false
var clock = 0.0
var reported = false
var rigs = []
var report = {}
var rim_re = RegEx.new()

func _ready():
    rim_re.compile("(^|[^a-z])rims?([^a-z]|$)")

func _process(delta):
    clock += delta
    if not inited:
        if clock < 4.0:
            return
        main = get_parent()
        fleet = main.get_node("Fleet")
        prog = main.get_node("Progress")
        if not fleet.inited:
            return
        inited = true
        rig(main.car, main.car_base_basis.inverse(), "police", fleet.holder)
        return
    if not reported and clock > 24.0:
        reported = true
        var s = "WHEELS"
        for k in report:
            s += "  " + str(k) + ":" + str(report[k])
        prog._toast(s, 8.0)
    if delta <= 0.0:
        return
    if bool(Engine.get_meta("trf", false)):
        return
    var cp = main.cam.global_position
    var i = rigs.size() - 1
    while i >= 0:
        var r = rigs[i]
        if not is_instance_valid(r["ref"]):
            rigs.remove_at(i)
        else:
            _update(r, delta, cp)
        i -= 1

func rig(ref, a, nm, skip):
    var g = Transform3D(a.inverse(), Vector3.ZERO)
    var whole = _aabb_of(ref, Transform3D.IDENTITY, skip)
    if whole == null:
        report[nm] = 0
        return
    var box = g * whole
    var list = []
    _find_named(ref, Transform3D.IDENTITY, list, skip)
    var cands = []
    for e in list:
        var bb = _aabb_of(e[0], e[2], null)
        if bb == null:
            continue
        var gb = g * bb
        var d = max(gb.size.y, gb.size.z)
        if d >= 0.2 and d <= 1.9 and gb.size.x <= d * 1.15 and gb.size.x < box.size.x * 0.5:
            cands.append([e[0], e[1], e[2], bb, gb])
    if cands.size() < 2:
        cands = []
        var all = []
        _walk(ref, Transform3D.IDENTITY, all, skip)
        for e in all:
            if not (e[0] is MeshInstance3D) or e[0].mesh == null:
                continue
            var bb2 = e[2] * e[0].get_aabb()
            var gb2 = g * bb2
            if _round(gb2, box):
                cands.append([e[0], e[1], e[2], bb2, gb2])
    if cands.size() < 2 or cands.size() > 12:
        report[nm] = 0
        return
    var zmin = 1.0e9
    var zmax = -1.0e9
    for c in cands:
        var z = c[4].get_center().z
        zmin = min(zmin, z)
        zmax = max(zmax, z)
    var wheels = []
    var fz = 0.0
    var fn = 0
    var rz = 0.0
    var rn = 0
    for c in cands:
        var z2 = c[4].get_center().z
        var fr = (zmax - zmin) > 0.5 and z2 < zmin + 0.3 * (zmax - zmin)
        if fr:
            fz += z2
            fn += 1
        else:
            rz += z2
            rn += 1
        var rad = clamp(max(c[4].size.y, c[4].size.z) * 0.5, 0.15, 1.0)
        wheels.append({"node": c[0], "pinv": c[1].affine_inverse(), "rest": c[2], "c": c[3].get_center(), "front": fr, "r": rad})
    var wb = 2.5
    if fn > 0 and rn > 0:
        wb = clamp(rz / rn - fz / fn, 1.0, 12.0)
    rigs.append({"ref": ref, "a": a, "wheels": wheels, "wb": wb, "init": false, "pp": Vector3.ZERO, "ph": 0.0, "st": 0.0, "dist": 0.0})
    report[nm] = wheels.size()

func _walk(node, xf, out, skip):
    for ch in node.get_children():
        if ch == skip:
            continue
        var t = xf
        if ch is Node3D:
            t = xf * ch.transform
        out.append([ch, xf, t])
        _walk(ch, t, out, skip)

func _find_named(node, xf, out, skip):
    for ch in node.get_children():
        if ch == skip:
            continue
        var t = xf
        if ch is Node3D:
            t = xf * ch.transform
        if ch is Node3D and _named(String(ch.name)) and not _is_group(ch):
            out.append([ch, xf, t])
        else:
            _find_named(ch, t, out, skip)

func _aabb_of(node, xf, skip):
    var res = AABB()
    var first = true
    var stack = [[node, xf]]
    while stack.size() > 0:
        var e = stack.pop_back()
        var n = e[0]
        var t = e[1]
        if n is MeshInstance3D and n.mesh != null:
            var bb = t * n.get_aabb()
            if first:
                res = bb
                first = false
            else:
                res = res.merge(bb)
        for ch in n.get_children():
            if ch == skip:
                continue
            var t2 = t
            if ch is Node3D:
                t2 = t * ch.transform
            stack.append([ch, t2])
    if first:
        return null
    return res

func _named(n):
    var s = n.to_lower()
    for k in SKIP:
        if s.contains(k):
            return false
    for k in TOKENS:
        if s.contains(k):
            return true
    return rim_re.search(s) != null

func _is_group(node):
    var n = 0
    for ch in node.get_children():
        if ch is Node3D and _named(String(ch.name)):
            n += 1
    return n >= 2

func _round(gb, box):
    var sy = gb.size.y
    var sz = gb.size.z
    var d = (sy + sz) * 0.5
    if d < 0.28 or d > 1.7:
        return false
    if abs(sy - sz) > 0.25 * max(sy, sz):
        return false
    if gb.size.x > d * 0.95:
        return false
    var cy = gb.get_center().y - box.position.y
    if cy > d * 0.75:
        return false
    var cx = abs(gb.get_center().x - (box.position.x + box.size.x * 0.5))
    if cx < 0.2 * box.size.x and box.size.x > 1.7:
        return false
    return true

func _update(r, delta, cp):
    var ref = r["ref"]
    if not ref.is_inside_tree():
        return
    var ws = r["wheels"]
    if not ws[0]["node"].is_visible_in_tree():
        r["init"] = false
        return
    var gt = ref.global_transform
    var fw = (gt.basis * (r["a"] * Vector3(0.0, 0.0, -1.0))).normalized()
    var gp = gt.origin
    var player = (ref == main.car or ref.get_parent() == main.car)
    if not player and gp.distance_squared_to(cp) > 6400.0:
        r["init"] = false
        return
    var hd = atan2(fw.x, fw.z)
    if not r["init"]:
        r["init"] = true
        r["pp"] = gp
        r["ph"] = hd
        return
    var mv = gp - r["pp"]
    var dh = wrapf(hd - r["ph"], -PI, PI)
    r["pp"] = gp
    r["ph"] = hd
    if mv.length() > 25.0 * delta + 1.0:
        return
    var sp = mv.length() / delta
    if mv.dot(fw) < 0.0:
        sp = -sp
    var ang = 0.0
    if player:
        ang = -clamp(main.steer_in, -1.0, 1.0) * 0.5
    elif abs(sp) > 1.5:
        ang = clamp(atan(r["wb"] * (dh / delta) / sp), -0.55, 0.55)
    r["st"] = lerp(r["st"], ang, clamp(12.0 * delta, 0.0, 1.0))
    r["dist"] += sp * delta
    var a = r["a"]
    var ai = a.inverse()
    for w in ws:
        var yaw = 0.0
        if w["front"]:
            yaw = r["st"]
        var rg = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -fposmod(r["dist"] / w["r"], TAU))
        var rl = a * rg * ai
        var c = w["c"]
        w["node"].transform = w["pinv"] * Transform3D(rl, c - rl * c) * w["rest"]
