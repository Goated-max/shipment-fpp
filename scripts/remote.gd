class_name RemotePlayer
extends Node3D
# A networked opponent: simple figure plus name/kill label, smoothed toward the last received state.

var pid := 0
var sliding := false
var alive := true
var target := Vector3.ZERO
var tyaw := 0.0
var tpitch := 0.0
var head: Node3D
const DELAY := 0.1          # figures are drawn this far behind the newest update, so motion stays smooth
var samples: Array = []     # recent updates: {t, p, y, pt, sl}, oldest first

func setup(col: Color) -> void:
    scale = Vector3.ONE * Main.FIG_SCALE
    var body := _mat(col)
    var dark := _mat(col.darkened(0.45))
    var skin := _mat(Color(0.82, 0.62, 0.48))
    var gun := _mat(Color(0.09, 0.1, 0.11))
    _box(self, Vector3(0.44, 0.56, 0.26), Vector3(0, 1.15, 0), body)
    _box(self, Vector3(0.38, 0.2, 0.24), Vector3(0, 0.8, 0), dark)
    for sgn in [-1.0, 1.0]:
        _box(self, Vector3(0.16, 0.72, 0.17), Vector3(0.1 * sgn, 0.36, 0), body)
        _box(self, Vector3(0.12, 0.5, 0.13), Vector3(0.29 * sgn, 1.13, 0), body)
    _box(self, Vector3(0.07, 0.07, 0.6), Vector3(0.22, 1.1, -0.35), gun)
    head = Node3D.new()
    head.position = Vector3(0, 1.62, 0)
    add_child(head)
    _box(head, Vector3(0.25, 0.27, 0.25), Vector3.ZERO, skin)
    _box(head, Vector3(0.27, 0.12, 0.27), Vector3(0, 0.12, 0), dark)
    _box(head, Vector3(0.22, 0.06, 0.04), Vector3(0, 0.02, -0.13), _mat(Color(0.9, 0.2, 0.15)))


func snap(p: Vector3) -> void:
    global_position = p
    target = p
    samples = [{"t": _clock(), "p": p, "y": tyaw, "pt": tpitch, "sl": false}]

func set_target(p: Vector3, y: float, pt: float, a: bool, dead: bool, nm: String, k: int, sl := false) -> void:
    target = p
    alive = not dead
    visible = alive
    var now := _clock()
    samples.append({"t": now, "p": p, "y": y, "pt": pt, "sl": sl})
    while samples.size() > 2 and now - float(samples[0]["t"]) > 1.0:
        samples.pop_front()

func _clock() -> float:
    return Time.get_ticks_msec() / 1000.0

# Draws the figure at the moment DELAY seconds ago, blending between the two updates around that moment.
func _process(_dt: float) -> void:
    if samples.is_empty():
        return
    var rt := _clock() - DELAY
    var first: Dictionary = samples[0]
    var last: Dictionary = samples[samples.size() - 1]
    var a: Dictionary = last
    var b: Dictionary = last
    if rt <= float(first["t"]):
        a = first
        b = first
    else:
        for i in range(samples.size() - 1):
            var s0: Dictionary = samples[i]
            var s1: Dictionary = samples[i + 1]
            if rt >= float(s0["t"]) and rt <= float(s1["t"]):
                a = s0
                b = s1
                break
    var span := float(b["t"]) - float(a["t"])
    var f := 0.0 if span <= 0.0001 else clampf((rt - float(a["t"])) / span, 0.0, 1.0)
    var pa: Vector3 = a["p"]
    var pb: Vector3 = b["p"]
    # a big jump (respawn) is not blended, it just appears at the new spot
    global_position = pa.lerp(pb, f) if pa.distance_to(pb) < 6.0 else pb
    rotation.y = lerp_angle(float(a["y"]), float(b["y"]), f)
    head.rotation.x = lerpf(float(a["pt"]), float(b["pt"]), f)
    sliding = bool(b["sl"])
    rotation.x = lerpf(rotation.x, -1.1 if sliding else 0.0, 0.2)

func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    return m

func _box(par: Node3D, sz: Vector3, pos: Vector3, m: Material) -> void:
    var mi := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size = sz
    mi.mesh = b
    mi.material_override = m
    mi.position = pos
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    par.add_child(mi)
