extends Node3D

var main
var world
var wild
var inited = false
var t0 = 0.0
var water = null

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 8.0:
            return
        main = get_parent()
        world = main.get_node("World")
        wild = main.get_node("Wild")
        _env()
        inited = true
        return
    _fog()
    if water == null:
        if wild.inited and wild.mats.has("water"):
            _water()
        return
    var o = water.uv1_offset
    o.x = fposmod(o.x + delta * 0.03, 1.0)
    o.y = fposmod(o.y + delta * 0.02, 1.0)
    water.uv1_offset = o

func _env():
    var e = world.get("env")
    if e == null:
        return
    e.glow_enabled = true
    e.glow_intensity = 0.7
    e.glow_bloom = 0.08
    e.glow_hdr_threshold = 1.0
    e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    e.adjustment_enabled = true
    e.adjustment_contrast = 1.06
    e.adjustment_saturation = 1.12
    e.ssr_enabled = true
    e.ssao_enabled = true

func _water():
    water = wild.mats["water"]
    var fn = FastNoiseLite.new()
    fn.frequency = 0.02
    var nt = NoiseTexture2D.new()
    nt.noise = fn
    nt.width = 256
    nt.height = 256
    nt.seamless = true
    nt.as_normal_map = true
    water.normal_enabled = true
    water.normal_texture = nt
    water.normal_scale = 0.5
    water.roughness = 0.04
    water.metallic_specular = 1.0
    water.uv1_scale = Vector3(0.35, 0.35, 1.0)

func _fog():
    var e = world.get("env")
    if e == null:
        return
    var d = clamp(sin(world.tod * TAU) * 2.5 + 0.25, 0.0, 1.0)
    var rw = world.rain_amt
    var col = Color(0.05, 0.06, 0.1).lerp(Color(0.72, 0.8, 0.88), d).lerp(Color(0.5, 0.55, 0.6), rw * 0.6)
    e.fog_enabled = true
    e.fog_light_color = col
    e.fog_density = 0.0016 + 0.004 * rw
    e.fog_sky_affect = 0.7
    e.set("fog_aerial_perspective", 0.4)
