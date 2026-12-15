extends Node3D

var t = 0.0
var done = false

func _process(delta):
    if done:
        return
    t += delta
    if t < 3.0:
        return
    done = true
    var main = get_parent()
    Engine.max_fps = 60
    main.sun.directional_shadow_max_distance = 70.0
    _cull(main.city_node)
    _cull(main.life_node)

func _cull(root):
    if root == null:
        return
    for h in root.get_children():
        var dist = 150.0
        if h is MeshInstance3D:
            dist = 200.0
        elif h.get_child_count() > 0:
            var path = h.get_child(0).scene_file_path
            if path.contains("Roads"):
                dist = 230.0
            elif path.contains("tree"):
                dist = 110.0
            elif path.contains("Buildings"):
                dist = 170.0
            elif path.contains("People") or path.contains("Animals"):
                dist = 80.0
            else:
                dist = 120.0
        _set_range(h, dist)

func _set_range(node, dist):
    if node is GeometryInstance3D:
        node.visibility_range_end = dist
    for ch in node.get_children():
        _set_range(ch, dist)
