extends Node3D

var noise = null
var asphalt = null
var pavement = null
var terrain = null
var ground = null
var foliage = null
var coat = null

func _ready():
    var fn = FastNoiseLite.new()
    fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    fn.frequency = 0.035
    fn.fractal_octaves = 3
    fn.seed = 1234
    var im = fn.get_seamless_image(128, 128, false, false, 0.1, true)
    im.generate_mipmaps()
    noise = ImageTexture.create_from_image(im)
    asphalt = _mk("asphalt")
    if asphalt != null:
        asphalt.set_shader_parameter("base_color", Color(0.16, 0.16, 0.17))
    pavement = _mk("asphalt")
    if pavement != null:
        pavement.set_shader_parameter("base_color", Color(0.62, 0.6, 0.56))
        pavement.set_shader_parameter("wear_amount", 0.0)
        pavement.set_shader_parameter("crack_amount", 0.35)
        pavement.set_shader_parameter("grain", 0.7)
    terrain = _mk("terrain")
    if terrain != null:
        terrain.set_shader_parameter("tint", Color(0.34, 0.5, 0.24))
    ground = _mk("terrain")
    if ground != null:
        ground.set_shader_parameter("tint", Color(0.36, 0.52, 0.26))
    foliage = _mk("foliage")
    coat = _mk("coat")

func _mk(nm):
    var p = "res://Shaders/" + nm + ".gdshader"
    if not ResourceLoader.exists(p):
        return null
    var m = ShaderMaterial.new()
    m.shader = load(p)
    m.set_shader_parameter("noise_tex", noise)
    return m
