extends Node3D

const PEOPLE = "res://Art/People/"
const ANIMS = "res://Art/People/Animations/"
const COW = "res://Art/Animals/cow_asheraf/scene.gltf"
const DOG = "res://Art/Animals/dog_victory_mirosya/scene.gltf"
const PERSON_TURN = 0.0
const ANIMAL_TURN = 0.0
const FOOT = 0.85

var movers = []
var walkers = []

func _ready():
    var w = get_parent().city_node.road_half
    var foot = w * FOOT
    _person("shopkeeper", "talking", Vector3(-foot, 0, -10.0), PI / 2.0)
    _person("farmer", "digging", Vector3(-(w + 24.0), 0, -45.0), PI / 2.0)
    _person("trafficpolice", "trafficdirect", Vector3(w * 0.78, 0, -118.0), 0.0)
    _person("student", "sitting", Vector3(w * 0.92, 0, -57.0), -PI / 2.0)
    _walker("pedestrian", "walk", foot, -30.0, -20.0, -260.0, 1.4)
    _walker("officeworker", "walk", foot - w * 0.07, -200.0, -20.0, -260.0, 1.5)
    _animal(COW, Vector3(-w * 0.82, 0, -200.0), 1.2, 2.2)
    _animal(COW, Vector3(w + 22.0, 0, -70.0), 4.0, 2.2)
    _animal(COW, Vector3(-(w + 24.0), 0, -100.0), 2.5, 2.2)
    _dog_walker(-w * 0.78, -60.0, -40.0, -85.0, 2.0)

func _process(delta):
    for wk in walkers:
        var n = wk["node"]
        n.position.z += wk["dir"] * wk["speed"] * delta
        if n.position.z < wk["zmin"]:
            wk["dir"] = 1.0
            n.rotation.y = wk["turn"]
        elif n.position.z > wk["zmax"]:
            wk["dir"] = -1.0
            n.rotation.y = PI + wk["turn"]

func _make_person(who, anim):
    var path = PEOPLE + "people_mixamo_" + who + ".fbx"
    if not ResourceLoader.exists(path):
        print("missing person: ", path)
        return null
    var inst = load(path).instantiate()
    var holder = _place(inst, 1.75, true)
    _attach_anim(inst, anim)
    return holder

func _person(who, anim, pos, yaw):
    var holder = _make_person(who, anim)
    if holder == null:
        return
    holder.position = pos
    holder.rotation.y = yaw + PERSON_TURN
    movers.append({"node": holder, "r": 0.6})

func _walker(who, anim, x, start_z, zmax, zmin, spd):
    var holder = _make_person(who, anim)
    if holder == null:
        return
    holder.position = Vector3(x, 0, start_z)
    holder.rotation.y = PI + PERSON_TURN
    walkers.append({"node": holder, "dir": -1.0, "speed": spd, "zmin": zmin, "zmax": zmax, "turn": PERSON_TURN})
    movers.append({"node": holder, "r": 0.6})

func _animal(path, pos, yaw, size):
    if not ResourceLoader.exists(path):
        print("missing animal: ", path)
        return null
    var inst = load(path).instantiate()
    var holder = _place(inst, size, false)
    holder.position = pos
    holder.rotation.y = yaw + ANIMAL_TURN
    _play_first(inst)
    movers.append({"node": holder, "r": 1.0})
    return holder

func _dog_walker(x, start_z, zmax, zmin, spd):
    var holder = _animal(DOG, Vector3(x, 0, start_z), PI, 1.1)
    if holder == null:
        return
    walkers.append({"node": holder, "dir": -1.0, "speed": spd, "zmin": zmin, "zmax": zmax, "turn": ANIMAL_TURN})

func _place(inst, target, by_height):
    var holder = Node3D.new()
    add_child(holder)
    holder.add_child(inst)
    var a = _bounds(inst)
    var m = max(a.size.x, a.size.z)
    if by_height:
        m = a.size.y
    var s = 1.0
    if m > 0.001:
        s = target / m
    var c = a.position + a.size / 2.0
    inst.scale = Vector3.ONE * s
    inst.position = Vector3(-c.x * s, -a.position.y * s, -c.z * s)
    return holder

func _attach_anim(inst, anim_name):
    var path = ANIMS + "anim_mixamo_" + anim_name + ".fbx"
    if not ResourceLoader.exists(path):
        print("missing anim: ", path)
        return
    var scn = load(path).instantiate()
    var src = _find_player(scn)
    var anim = null
    if src != null:
        for nm in src.get_animation_list():
            if nm != "RESET":
                anim = src.get_animation(nm).duplicate()
                break
    scn.queue_free()
    if anim == null:
        print("no animation inside: ", path)
        return
    anim.loop_mode = Animation.LOOP_LINEAR
    var ap = AnimationPlayer.new()
    inst.add_child(ap)
    ap.root_node = NodePath("..")
    var lib = AnimationLibrary.new()
    lib.add_animation("a", anim)
    ap.add_animation_library("", lib)
    ap.play("a")

func _play_first(inst):
    var ap = _find_player(inst)
    if ap == null:
        return
    for nm in ap.get_animation_list():
        if nm != "RESET":
            var a = ap.get_animation(nm)
            a.loop_mode = Animation.LOOP_LINEAR
            ap.play(nm)
            return

func _find_player(node):
    if node is AnimationPlayer:
        return node
    for ch in node.get_children():
        var r = _find_player(ch)
        if r != null:
            return r
    return null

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
