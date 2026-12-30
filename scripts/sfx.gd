extends Node3D

const RATE = 22050.0

var main
var race
var inited = false
var t0 = 0.0
var player
var pb
var phase = 0.0
var phase2 = 0.0
var vol = 0.0
var freq = 40.0
var lp = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 6.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        var gen = AudioStreamGenerator.new()
        gen.mix_rate = RATE
        gen.buffer_length = 0.2
        player = AudioStreamPlayer.new()
        player.stream = gen
        player.volume_db = -10.0
        add_child(player)
        player.play()
        pb = player.get_stream_playback()
        inited = true
        return
    var active = (race.state == 1 or race.state == 3) and not bool(Engine.get_meta("walk", false))
    var thr = 0.0
    if active and main._is_down("gas"):
        thr = 1.0
    var sp = abs(main.speed)
    var ft = 34.0 + sp * 2.0 + thr * 22.0
    var vt = 0.0
    if active:
        vt = thr * 0.5 + min(sp * 0.004, 0.12)
        if main.nitro_on:
            ft += 18.0
            vt += 0.15
    freq = move_toward(freq, ft, 90.0 * delta)
    vol = move_toward(vol, vt, 1.6 * delta)
    var n = pb.get_frames_available()
    if n <= 0:
        return
    var buf = PackedVector2Array()
    buf.resize(n)
    if vol > 0.001:
        for i in range(n):
            phase = fposmod(phase + freq / RATE, 1.0)
            phase2 = fposmod(phase2 + freq * 0.5 / RATE, 1.0)
            var s = (phase * 2.0 - 1.0) * 0.55 + sin(phase2 * TAU) * 0.35 + (randf() * 2.0 - 1.0) * 0.08
            lp += (s - lp) * 0.22
            buf[i] = Vector2(lp, lp) * vol
    pb.push_buffer(buf)
