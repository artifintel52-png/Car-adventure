extends Node3D

var main
var race
var inited = false
var t0 = 0.0
var q = 1
var box
var lab
var stats
var rect = Rect2(1300.0, 8.0, 230.0, 56.0)
var st_t = 0.0

func apply(level):
    q = level
    var m = get_parent()
    var sun = m.get_node_or_null("Sun")
    if sun != null:
        sun.directional_shadow_max_distance = [60.0, 100.0, 160.0][level]
        sun.shadow_enabled = level > 0
    RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)
    var w = m.get_node_or_null("Wild")
    if w != null and w.inited:
        w.density = [0.4, 0.7, 1.0][level]
        w._flush()
    if lab != null:
        lab.text = "GFX " + ["LOW", "MED", "HIGH"][level]

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        _make_ui()
        inited = true
        return
    var show = race.state != -1 and not bool(Engine.get_meta("walk", false)) and not race.credits_open
    box.visible = show
    stats.visible = show
    st_t -= delta
    if st_t <= 0.0:
        st_t = 0.5
        var fps = int(Performance.get_monitor(Performance.TIME_FPS))
        var dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
        var vram = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
        stats.text = str(fps) + " FPS   DC " + str(dc) + "   VRAM " + str(vram) + " MB"

func _make_ui():
    var layer = CanvasLayer.new()
    layer.layer = 4
    add_child(layer)
    var vp = get_viewport().get_visible_rect().size
    rect = Rect2(vp.x * 0.5 + 240.0, 8.0, 230.0, 56.0)
    box = ColorRect.new()
    box.position = rect.position
    box.size = rect.size
    box.color = Color(1, 1, 1, 0.25)
    layer.add_child(box)
    lab = Label.new()
    lab.text = "GFX " + ["LOW", "MED", "HIGH"][q]
    lab.size = rect.size
    lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lab.add_theme_font_size_override("font_size", 28)
    box.add_child(lab)
    stats = Label.new()
    stats.position = Vector2(rect.position.x - 40.0, 68.0)
    stats.add_theme_font_size_override("font_size", 22)
    layer.add_child(stats)
    box.visible = false
    stats.visible = false

func _input(event):
    if not inited or not box.visible:
        return
    if event is InputEventScreenTouch and event.pressed and rect.has_point(event.position):
        get_viewport().set_input_as_handled()
        main.set_quality((q + 1) % 3)
