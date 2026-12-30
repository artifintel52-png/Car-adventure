extends Node3D

const RATE = 22050

var main
var race
var t0 = 0.0
var built = 0
var inited = false
var p_eng
var p_sq
var p_hiss
var p_wh
var p_thud
var v_eng = -80.0
var v_sq = -80.0
var v_hiss = -80.0
var v_wh = -80.0
var prev_health = 100.0
var thud_cd = 0.0

func _process(delta):
    if not inited:
        t0 += delta
        if t0 < 4.0:
            return
        main = get_parent()
        race = main.get_node("Race")
        _build(built)
        built += 1
        if built >= 5:
            inited = true
        return
    thud_cd -= delta
    var active = (race.state == 1 or race.state == 3) and not bool(Engine.get_meta("walk", false))
    var sp = abs(main.speed)
    var thr = 0.0
    var brk = false
    if active:
        if main._is_down("gas"):
            thr = 1.0
        brk = main._is_down("brake")
    var ve = -80.0
    if active and (sp > 0.5 or thr > 0.5):
        ve = -24.0 + thr * 8.0 + min(sp * 0.15, 5.0)
    p_eng.pitch_scale = 0.8 + sp / 38.0 * 1.6 + thr * 0.2
    v_eng = move_toward(v_eng, ve, 70.0 * delta)
    p_eng.volume_db = v_eng
    var vs = -80.0
    if active and main.drifting:
        vs = -20.0
    p_sq.pitch_scale = 0.9 + min(sp / 40.0, 1.0) * 0.4
    v_sq = move_toward(v_sq, vs, 90.0 * delta)
    p_sq.volume_db = v_sq
    var vh = -80.0
    if active and brk and sp > 6.0:
        vh = -24.0 + min(sp * 0.15, 6.0)
    v_hiss = move_toward(v_hiss, vh, 90.0 * delta)
    p_hiss.volume_db = v_hiss
    var vw = -80.0
    if active and main.nitro_on:
        vw = -16.0
    v_wh = move_toward(v_wh, vw, 90.0 * delta)
    p_wh.volume_db = v_wh
    if active and thud_cd <= 0.0 and main.health < prev_health - 1.0:
        p_thud.play()
        thud_cd = 0.4
    prev_health = main.health

func _build(k):
    if k == 0:
        p_eng = _player(_wav(_gen_engine(), true), -80.0, true)
    elif k == 1:
        p_sq = _player(_wav(_gen_squeal(), true), -80.0, true)
    elif k == 2:
        p_hiss = _player(_wav(_gen_hiss(), true), -80.0, true)
    elif k == 3:
        p_wh = _player(_wav(_gen_whoosh(), true), -80.0, true)
    else:
        p_thud = _player(_wav(_gen_thud(), false), -6.0, false)

func _player(stream, db, loop):
    var p = AudioStreamPlayer.new()
    p.stream = stream
    p.volume_db = db
    add_child(p)
    if loop:
        p.play()
    return p

func _wav(samples, looped):
    var w = AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.stereo = false
    var b = PackedByteArray()
    b.resize(samples.size() * 2)
    for i in range(samples.size()):
        b.encode_s16(i * 2, int(clamp(samples[i], -1.0, 1.0) * 32000.0))
    w.data = b
    if looped:
        w.loop_mode = AudioStreamWAV.LOOP_FORWARD
        w.loop_begin = 0
        w.loop_end = samples.size()
    return w

func _gen_engine():
    var s = []
    s.resize(RATE)
    for i in range(RATE):
        var t = float(i) / float(RATE)
        var ph = TAU * 50.0 * t
        var v = sin(ph) + 0.55 * sin(2.0 * ph + 0.6) + 0.35 * sin(3.0 * ph + 1.1) + 0.2 * sin(4.0 * ph) + 0.12 * sin(6.0 * ph)
        v *= 0.75 + 0.25 * sin(TAU * 25.0 * t)
        s[i] = v * 0.3
    return s

func _gen_squeal():
    var s = []
    s.resize(RATE)
    for i in range(RATE):
        var t = float(i) / float(RATE)
        var ph = TAU * 780.0 * t + 1.5 * sin(TAU * 4.0 * t)
        var v = sin(ph) * 0.6 + sin(ph * 1.5 + 0.7) * 0.25 + sin(ph * 2.0) * 0.1
        v += (randf() * 2.0 - 1.0) * 0.08
        s[i] = v * 0.35
    return s

func _gen_hiss():
    var s = []
    s.resize(RATE)
    var lp = 0.0
    for i in range(RATE):
        lp += ((randf() * 2.0 - 1.0) - lp) * 0.3
        s[i] = lp * 0.5
    for i in range(400):
        var a = float(i) / 400.0
        s[i] = lerp(s[RATE - 400 + i], s[i], a)
    return s

func _gen_whoosh():
    var s = []
    s.resize(RATE)
    var lp = 0.0
    for i in range(RATE):
        var t = float(i) / float(RATE)
        lp += ((randf() * 2.0 - 1.0) - lp) * 0.06
        s[i] = lp * 1.6 * (0.7 + 0.3 * sin(TAU * 3.0 * t))
    return s

func _gen_thud():
    var n = int(RATE * 0.5)
    var s = []
    s.resize(n)
    for i in range(n):
        var t = float(i) / float(RATE)
        var v = sin(TAU * (70.0 - 45.0 * t) * t) * exp(-t * 7.0) + (randf() * 2.0 - 1.0) * exp(-t * 20.0) * 0.5
        s[i] = v * 0.8
    return s
