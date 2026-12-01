class_name Player
extends CharacterBody3D

const WALK := 5.5
const SPRINT := 7.7
const CROUCH_SPEED := 2.8
const GRAV := 28.0
const JUMP_V := 9.0
const SLIDE_T := 0.95
const SLIDE_V := 11.5
const MAX_GREN := 2
const VIEW_SCALE := 1.2   # size of the first-person arms and gun (1.0 = original)
const ARM_SHOULDER_L := Vector3(-0.42, -0.08, 0.42)
const ARM_BEND_L := Vector3(-0.6, -0.8, -0.2)
const ARM_SHOULDER_R := Vector3(0.42, -0.12, 0.42)
const ARM_BEND_R := Vector3(0.5, -0.9, -0.1)
const RIGHT_WRIST := Vector3(0.0, -0.1, 0.12)
const ARM_BACK_L := Vector3(-0.08, -0.14, 0.02)   # back end of the left arm (out of the way)
const ARM_BACK_R := Vector3(0.08, -0.18, 0.42)    # back end of the right arm
const PRIMARIES := ["assault", "smg", "lmg", "sniper", "shotgun", "marksman"]
const WEAPONS := {
    "assault": {"name": "VANGUARD", "cat": "Assault", "mag": 30, "max": 120, "rate": 0.085, "auto": true, "spread": 0.012, "dmg": 1.0, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.1, -0.21), "move": 0.9, "ads_speed": 9.0, "reload": 2.2},
    "smg": {"name": "VIPER", "cat": "SMG", "mag": 30, "max": 120, "rate": 0.07, "auto": true, "spread": 0.012, "dmg": 0.83, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.1, -0.21), "move": 1.05, "ads_speed": 13.0, "fo_start": 15.0, "fo_end": 45.0, "reload": 1.6},
    "lmg": {"name": "WARDEN", "cat": "LMG", "mag": 100, "max": 200, "rate": 0.09, "auto": true, "spread": 0.016, "dmg": 1.1, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.1, -0.21), "move": 0.8, "ads_speed": 6.5, "recoil": 1.3, "reload": 3.0, "fo_start": 25.0, "fo_end": 70.0},
    "sniper": {"name": "LONGSHOT", "cat": "Sniper", "mag": 5, "max": 5, "rate": 0.5, "auto": false, "spread": 0.004, "dmg": 1.0, "zdmg": {"upper": 1000.0, "head": 1000.0, "lower": 1000.0}, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.12, 0.0), "move": 0.85, "ads_move": 0.4, "ads_speed": 4.5, "recoil": 0.5, "reload": 3.0},
    "shotgun": {"name": "BREACHER", "cat": "Shotgun", "mag": 6, "max": 24, "rate": 0.25, "auto": false, "spread": 0.0, "pellets": 12, "pspread": 0.06, "range": 25.0, "dmg": 1.0, "zdmg": {"upper": 9.0, "head": 12.0, "lower": 5.0}, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.1, -0.21), "move": 1.0, "recoil": 1.4, "reload": 3.0, "fo_start": 6.0, "fo_end": 16.0},
    "marksman": {"name": "HAWK", "cat": "Marksman", "mag": 10, "max": 60, "rate": 0.14, "auto": false, "spread": 0.008, "dmg": 1.0, "zdmg": {"upper": 48.0, "head": 96.0, "lower": 30.0}, "hip": Vector3(0.2, -0.16, -0.5), "ads": Vector3(0.0, -0.11, -0.088), "move": 0.95, "recoil": 1.0, "reload": 2.2, "fo_start": 30.0, "fo_end": 80.0},
    "pistol": {"name": "PISTOL", "mag": 12, "max": 60, "rate": 0.2, "auto": false, "spread": 0.008, "dmg": 1.2, "hip": Vector3(0.17, -0.14, -0.38), "ads": Vector3(0.0, -0.09, -0.2)},
}

var main: Main
var hud: Hud
var head: Node3D
var cam: Camera3D
var col: CollisionShape3D
var shape: CapsuleShape3D
var gun: Node3D
var muzzle: Marker3D
var flash_mesh: MeshInstance3D

var yaw := 0.0
var pitch := 0.0
var crouch := false
var sprint := false
var was_sprint := false
var slide_t := 0.0
var slide_dir := Vector3.ZERO
var eye := 1.7
var fov := 75.0
var roll := 0.0
var hp := 100.0
var last_hit := -9.0
var t := 0.0
var dead := false
var mag := 30
var reserve := 120
var reloading := false
var reload_t := 0.0
var ads := false
var ads_t := 0.0
var bolt_t := 0.0      # sniper bolt cycle + scope-back-in timer
var was_scope := false
var pump_t := 0.0     # shotgun pump cycle timer
var sp_t := 0.0
var cd := 0.0
var kick := 0.0
var recoil_p := 0.0
var shots := 0
var idle := 9.0
var bloom := 0.0
var flash_t := 0.0
static var primary_pick := "assault"   # chosen in the loadout page
var cur := "assault"
var slots := {}
var swap_t := 0.0
var swap_to := ""
var grenades := MAX_GREN
var gren_cd := 0.0
var was_firing := false
var shake_amt := 0.0
var was_air := false
var land_dip := 0.0
var dust: CPUParticles3D

func _ready() -> void:
    collision_layer = 0
    collision_mask = 1
    floor_snap_length = 0.35
    shape = CapsuleShape3D.new()
    shape.radius = 0.35
    shape.height = 1.8
    col = CollisionShape3D.new()
    col.shape = shape
    col.position.y = 0.9
    add_child(col)
    head = Node3D.new()
    head.position.y = eye
    add_child(head)
    cam = Camera3D.new()
    cam.fov = fov
    cam.near = 0.05
    cam.far = 160.0
    head.add_child(cam)
    cam.make_current()
    _build_gun()
    _setup_dust()
    hud.set_ammo(mag, reserve)

# ---------- procedural first-person viewmodel ----------
func _mat(c: Color, unshaded := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.disable_fog = true
    if unshaded:
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    return m

func _box(par: Node3D, sz: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size = sz
    mi.mesh = b
    mi.material_override = m
    mi.position = pos
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    par.add_child(mi)
    return mi

func _build_gun() -> void:
    gun = Node3D.new()
    cam.add_child(gun)
    gun.scale = Vector3.ONE * VIEW_SCALE
    _reset_slots()

func _build_rifle_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    var glove := _mat(Color(0.09, 0.1, 0.12))
    var sleeve := _mat(Color(0.27, 0.33, 0.18))
    _box(gun, Vector3(0.056, 0.06, 0.36), Vector3(0, 0.03, 0), gm)
    _box(gun, Vector3(0.05, 0.075, 0.26), Vector3(0, -0.035, 0.04), pl)
    _box(gun, Vector3(0.058, 0.058, 0.3), Vector3(0, 0.02, -0.33), pl)
    _box(gun, Vector3(0.062, 0.014, 0.3), Vector3(0, -0.01, -0.33), tanm)
    _box(gun, Vector3(0.022, 0.022, 0.5), Vector3(0, 0.025, -0.62), gm)
    _box(gun, Vector3(0.046, 0.07, 0.18), Vector3(0, 0.0, 0.28), pl)
    _box(gun, Vector3(0.034, 0.1, 0.045), Vector3(0, -0.1, 0.12), pl)
    _rpart("mag", _box(gun, Vector3(0.034, 0.2, 0.05), Vector3(0, -0.17, 0.0), pl))
    _rpart("spare", _box(gun, Vector3(0.034, 0.2, 0.05), Vector3(-0.2, -0.2, -0.3), pl))
    _box(gun, Vector3(0.04, 0.03, 0.04), Vector3(0, 0.035, -0.36), gm)           # front sight base, on the handguard
    _box(gun, Vector3(0.012, 0.04, 0.012), Vector3(0, 0.07, -0.36), gm)          # front sight post
    _box(gun, Vector3(0.012, 0.01, 0.012), Vector3(0, 0.09, -0.36), _mat(Color(1, 0.16, 0.16), true))  # red front tip, on the sight line
    _build_left_hand(glove)
    _build_arms(sleeve)
    _box(gun, Vector3(0.09, 0.1, 0.1), Vector3(0.0, -0.1, 0.12), glove)
    muzzle = Marker3D.new()
    muzzle.position = Vector3(0, 0.025, -0.88)
    gun.add_child(muzzle)
    flash_mesh = MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.05
    sm.height = 0.1
    flash_mesh.mesh = sm
    flash_mesh.material_override = _mat(Color(1, 0.75, 0.3), true)
    flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    flash_mesh.visible = false
    muzzle.add_child(flash_mesh)

# ---------- main loop ----------
func _physics_process(dt: float) -> void:
    t += dt
    if dead:
        head.rotation.x = lerpf(head.rotation.x, -1.1, 0.2)
        head.position.y = lerpf(head.position.y, 0.45, 0.2)
        return
    # look
    var k := 0.0042 * hud.sens * (1.0 - 0.3 * ads_t)
    yaw -= hud.look.x * k
    pitch = clampf(pitch - hud.look.y * k, -1.4835, 1.4835)
    hud.look = Vector2.ZERO
    rotation.y = yaw
    # input -> intent
    var firing: bool = hud.firing
    if firing:
        hud.lock = false   # holding fire never keeps sprint lock
    var mv: Vector2 = Vector2.ZERO if main.sd_locked() else hud.mv
    var mvmag := minf(1.0, mv.length())
    var wish := basis * Vector3(mv.x, 0.0, -mv.y)
    if wish.length() > 0.001:
        wish = wish.normalized()
    # sprint is blocked entirely while a fire input is held (ADS stays on)
    var wants: bool = (hud.lock or hud.sprint_key) and mv.y > 0.3 and not firing
    if wants:
        crouch = false
    if hud.take("slide"):
        if slide_t > 0.0:
            slide_t = 0.0
        elif sprint and is_on_floor() and mvmag > 0.3:
            slide_t = SLIDE_T
            slide_dir = wish
            crouch = false
        elif is_on_floor():
            crouch = not crouch
    if hud.take("jump") and is_on_floor():
        slide_t = 0.0
        crouch = false
        velocity.y = JUMP_V
    var sliding := slide_t > 0.0
    sprint = wants and not crouch and not sliding
    # horizontal movement
    var hv := Vector2(velocity.x, velocity.z)
    if sliding:
        slide_t -= dt
        var f := maxf(0.0, slide_t / SLIDE_T)
        hv = Vector2(slide_dir.x, slide_dir.z) * (4.0 + (SLIDE_V - 4.0) * f * f)
    else:
        var sp: float
        if crouch:
            sp = CROUCH_SPEED * mvmag
        elif sprint:
            sp = SPRINT
        else:
            sp = WALK * mvmag
        sp *= float(WEAPONS[cur].get("move", 1.0)) * lerpf(1.0, float(WEAPONS[cur].get("ads_move", 1.0)), ads_t)
        hv = hv.lerp(Vector2(wish.x, wish.z) * sp, 1.0 - exp(-(40.0 if is_on_floor() else 4.0) * dt))
    velocity.x = hv.x
    velocity.z = hv.y
    if is_on_floor() and velocity.y <= 0.0:
        velocity.y = -1.0
    else:
        velocity.y -= GRAV * dt
    var pre_vy := velocity.y
    move_and_slide()
    var grounded := is_on_floor()
    if grounded and was_air:
        land_dip = maxf(land_dip, clampf(-pre_vy * 0.03, 0.0, 0.28))
    was_air = not grounded
    # body / camera
    var ch := 1.1 if (crouch or sliding) else 1.8
    shape.height = lerpf(shape.height, ch, 1.0 - exp(-14.0 * dt))
    col.position.y = shape.height * 0.5
    eye = lerpf(eye, 0.5 if sliding else (1.05 if crouch else 1.7), 1.0 - exp(-14.0 * dt))
    head.position.y = eye - land_dip
    land_dip = lerpf(land_dip, 0.0, 1.0 - exp(-9.0 * dt))
    roll = lerpf(roll, (0.2 if sliding else 0.0) * (1.0 - ads_t), 1.0 - exp(-10.0 * dt))
    cam.rotation.z = roll
    head.rotation.x = pitch + recoil_p
    fov = lerpf(fov, 86.0 if sliding else (84.0 if sprint else 75.0), 1.0 - exp(-8.0 * dt))
    var fv := lerpf(fov, _ads_fov(), ads_t)
    if absf(cam.fov - fv) > 0.01:
        cam.fov = fv
    _weapon(dt, sliding)
    # regen + HUD hand-off (HUD only touches nodes when values change)
    if not Net.active and t - last_hit > 3.5 and hp < 100.0:
        hp = minf(100.0, hp + 25.0 * dt)
    hud.hp = hp
    hud.stance = _stance()
    dust.emitting = slide_t > 0.0 and is_on_floor()
    if shake_amt > 0.001:
        cam.h_offset = randf_range(-1.0, 1.0) * shake_amt
        cam.v_offset = randf_range(-1.0, 1.0) * shake_amt
        shake_amt = lerpf(shake_amt, 0.0, 1.0 - exp(-10.0 * dt))
    elif cam.h_offset != 0.0:
        cam.h_offset = 0.0
        cam.v_offset = 0.0

func _stance() -> String:
    if slide_t > 0.0:
        return "SLIDE"
    if sprint:
        return "SPRINT"
    if crouch:
        return "CROUCH"
    return "STAND"

# Damage multiplier by distance: full damage up to fo_start, fading to 40% by fo_end.
# Weapons without these keys don't fall off.
func _falloff(d: float) -> float:
    var w: Dictionary = WEAPONS[cur]
    if not w.has("fo_start"):
        return 1.0
    var st := float(w["fo_start"])
    var en := float(w["fo_end"])
    if d <= st:
        return 1.0
    if d >= en:
        return 0.4
    return lerpf(1.0, 0.4, (d - st) / (en - st))

func _spread() -> float:
    var sp := minf(1.0, Vector2(velocity.x, velocity.z).length() / SPRINT) * 0.012
    var air := 0.0 if is_on_floor() else 0.03
    var c := 0.005 if crouch else 0.0
    return (float(WEAPONS[cur]["spread"]) + sp + air + bloom * 0.03 - c) * (1.0 - 0.92 * ads_t)

# ---------- weapon ----------
func _start_reload() -> void:
    if reloading or mag >= int(WEAPONS[cur]["mag"]) or reserve <= 0:
        return
    reloading = true
    mag_dropped = false
    throw_land = _land_point()
    reload_t = 0.0
    shell_total = mini(int(WEAPONS[cur]["mag"]) - mag, reserve)
    shells_added = 0
    reload_fire_req = false
    shot_queued = false
    ads = false

func _weapon(dt: float, sliding: bool) -> void:
    var firing: bool = hud.firing
    var sniper := cur == "sniper"
    # sniper: any scope button held (ADS, AIM+FIRE or BULLET) keeps the scope up
    var scope_held: bool = hud.ads_held or hud.firing
    # sniper: hold ADS to scope, letting go fires one round (if fully scoped)
    if sniper and was_scope and not scope_held and ads_t > 0.6 and bolt_t <= 0.0 and mag > 0 and not reloading and swap_t <= 0.0:
        _shoot()
        bolt_t = 0.5
    if sniper:
        was_scope = scope_held
        hud.take("ads")
        ads = scope_held and not reloading
    elif hud.take("ads") and not reloading:
        ads = not ads
        if ads:
            hud.lock = false
    if hud.take("reload") and not main.sd_blocks_reload():
        _start_reload()
    if hud.take("swap"):
        _swap_to("pistol" if cur != "pistol" else primary_pick)
    if hud.take("w1"):
        _swap_to(primary_pick)
    if hud.take("w2"):
        _swap_to("pistol")
    if hud.take("gren"):
        _throw_grenade()
    if (sprint and not was_sprint) or reloading:
        ads = false
    was_sprint = sprint
    # firing auto-aims down sights (sprint is already blocked while firing)
    if hud.aim_fire and not reloading and not sprint and not sniper:
        ads = true
    cd -= dt
    gren_cd -= dt
    idle += dt
    if idle > 0.1:
        recoil_p = lerpf(recoil_p, 0.0, 1.0 - exp(-6.0 * dt))
        bloom = lerpf(bloom, 0.0, 1.0 - exp(-5.0 * dt))
    if idle > 0.25:
        shots = 0
    if bolt_t > 0.0:
        # after a shot: the bolt cycles and the scope comes back in over 0.5 s (if still held)
        bolt_t -= dt
        if scope_held:
            ads_t = minf(1.0, ads_t + dt / 0.5)
        else:
            ads_t = maxf(0.0, ads_t - dt * 4.0)
    else:
        ads_t = lerpf(ads_t, 1.0 if ads else 0.0, 1.0 - exp(-float(WEAPONS[cur].get("ads_speed", 12.0)) * dt))
    var use_s := sprint and is_on_floor() and not firing and idle > 0.25 and not reloading and not ads
    sp_t = lerpf(sp_t, 1.0 if use_s else 0.0, 1.0 - exp(-(9.0 if use_s else 30.0) * dt))
    var sw_off := 0.0
    if swap_t > 0.0:
        swap_t = minf(1.0, swap_t + dt / 0.38)
        sw_off = sin(swap_t * PI) * 0.5
        if swap_t >= 0.5 and swap_to != "":
            _do_swap_switch()
        if swap_t >= 1.0:
            swap_t = 0.0
    var a := ads_t
    var hip: Vector3 = WEAPONS[cur]["hip"]
    var adsp: Vector3 = WEAPONS[cur]["ads"]
    if cur == "sniper":
        adsp = Vector3(0.0, -0.12 * VIEW_SCALE, -0.1 + 0.102 * VIEW_SCALE)
    elif cur == "marksman":
        adsp = Vector3(0.0, -0.11 * VIEW_SCALE, -0.1 + 0.012 * VIEW_SCALE)
    elif cur == "assault":
        adsp = Vector3(0.0, -0.09 * VIEW_SCALE, -0.12 - 0.12 * VIEW_SCALE)
    elif cur == "lmg":
        adsp = Vector3(0.0, -0.24, -0.5)
    var scoped := cur == "sniper" or cur == "marksman"
    for n in scope_body:
        n.visible = not (scoped and ads_t > 0.6)
    hud.set_scope(scoped and ads_t > 0.9)
    var x := lerpf(lerpf(hip.x, hip.x - 0.08, sp_t), adsp.x, a)
    var y := lerpf(lerpf(hip.y, hip.y - 0.04, sp_t), adsp.y, a)
    var z := lerpf(lerpf(hip.z, hip.z + 0.08, sp_t), adsp.z, a)
    var rx := 0.45 * sp_t * (1.0 - a)
    var ry := -0.5 * sp_t * (1.0 - a)
    var rz := 0.0
    y += (sin(t * 1.4) * 0.002 - sw_off) * (1.0 - a)
    kick = lerpf(kick, 0.0, 1.0 - exp(-20.0 * dt))
    z += kick * 0.045 * (1.0 - 0.5 * a) * (1.0 - a)
    rx += kick * 0.035 * (1.0 - a)
    if sliding:
        y += 0.03 * (1.0 - a)
        z -= 0.05 * (1.0 - a)
        rz += 0.12 * (1.0 - a)
    var rrot := Vector3.ZERO
    var rtime := float(WEAPONS[cur].get("reload", 2.0))
    if reloading and cur == "shotgun":
        rrot = _shotgun_reload_step(dt)
    elif reloading:
        reload_t += dt
        rrot = _reload_pose(clampf(reload_t / rtime, 0.0, 1.0))
        hud.set_reload(true, clampf(reload_t / rtime, 0.0, 1.0))
        if reload_t >= rtime:
            var n := mini(int(WEAPONS[cur]["mag"]) - mag, reserve)
            mag += n
            reserve -= n
            reloading = false
            hud.set_ammo(mag, reserve)
    else:
        _reset_parts()
        hud.set_reload(false)
    rx += rrot.x
    ry += rrot.y
    rz += rrot.z
    gun.position = Vector3(x, y, z)
    gun.rotation = Vector3(rx, ry, rz)
    _update_arms()
    if bolt_t > 0.0 and rparts.has("bolt"):
        (rparts["bolt"] as Node3D).position = (rrest["bolt"][0] as Vector3) + Vector3(0, 0, 0.1 * sin(PI * (1.0 - bolt_t / 0.5)))
    if pump_t > 0.0 and not reloading and rparts.has("pump"):
        pump_t -= dt
        (rparts["pump"] as Node3D).position = (rrest["pump"][0] as Vector3) + Vector3(0, 0, 0.08 * sin(PI * (1.0 - maxf(pump_t, 0.0) / float(WEAPONS[cur]["rate"]))))
    var fire_now: bool = firing and not sniper and (bool(WEAPONS[cur]["auto"]) or not was_firing)
    was_firing = firing
    if cur == "shotgun" and fire_now and cd > 0.0 and not reloading:
        shot_queued = true
    if cur == "shotgun" and shot_queued and cd <= 0.0 and not reloading:
        shot_queued = false
        fire_now = true
    if fire_now and not reloading and cd <= 0.0 and swap_t <= 0.0:
        if mag > 0:
            _shoot()
        else:
            cd = 0.3
            _start_reload()
    if flash_t > 0.0:
        flash_t -= dt
        if flash_t <= 0.0:
            flash_mesh.visible = false
    hud.xh_gap = lerpf(hud.xh_gap, 4.0 + _spread() * 900.0, 1.0 - exp(-18.0 * dt))
    hud.xh_alpha = maxf(0.0, 1.0 - a * 1.6)

func _shoot() -> void:
    mag -= 1
    cd = float(WEAPONS[cur]["rate"])
    main.shot_fired(cam.global_position)
    shots += 1
    idle = 0.0
    hud.set_ammo(mag, reserve)
    var pellets := int(WEAPONS[cur].get("pellets", 1))
    var s := _spread()
    if pellets > 1:
        s = float(WEAPONS[cur]["pspread"]) * (1.0 - 0.6 * ads_t)
    var rng := float(WEAPONS[cur].get("range", 120.0))
    var zdmg: Dictionary = WEAPONS[cur].get("zdmg", {})
    var org := cam.global_position
    var counted := false
    var traced := false
    var trace_from := muzzle.global_position if ads_t < 0.5 else org - cam.global_transform.basis.z * 0.6
    for i in pellets:
        var d := cam.global_transform.basis * Vector3((randf() - 0.5) * 2.0 * s, (randf() - 0.5) * 2.0 * s, -1.0).normalized()
        var wr: Dictionary = main.world_ray(org, org + d * rng)
        var wd := rng
        if not wr.is_empty():
            var wp: Vector3 = wr["position"]
            wd = org.distance_to(wp)
        var bh: Dictionary = main.bot_ray(org, d, wd)
        var end := org + d * wd
        if not bh.is_empty():
            var bt: float = bh["t"]
            end = org + d * bt
            main.hit_bot(bh["bot"], bh["zone"], float(WEAPONS[cur]["dmg"]) * _falloff(bt), zdmg, not counted)
            counted = true
        elif not wr.is_empty() and i < 3:
            main.impact(wr["position"], wr["normal"])
        if not traced:
            main.spawn_tracer(trace_from, end)
            traced = true
    main.play("shot", 0.8)
    flash_mesh.visible = true
    flash_t = 0.045
    if rparts.has("pump"):
        pump_t = float(WEAPONS[cur]["rate"])
    var aa := 1.0 - 0.55 * ads_t
    kick = minf(1.0, kick + 0.7 * aa)
    recoil_p = minf(0.35, recoil_p + (0.0065 + minf(float(shots), 24.0) * 0.0002) * aa * float(WEAPONS[cur].get("recoil", 1.0)))
    yaw += (randf() - 0.5) * 0.0028 * aa
    bloom = minf(1.0, bloom + 0.18)

# ---------- damage / death / respawn ----------
func hurt(dmg: float, src := Vector3.ZERO) -> void:
    if dead:
        return
    hp -= dmg
    last_hit = t
    hud.flash(0.7)
    if src != Vector3.ZERO:
        hud.dir_hit(src)
    main.play("hurt", 0.8)
    recoil_p += 0.01
    if hp <= 0.0:
        hp = 0.0
        hud.hp = 0.0
        dead = true
        hud.show_death(main.kills)
        main.on_player_death()

func respawn() -> void:
    var s: Vector2 = main.spawn_point(null)
    dead = false
    position = Vector3(s.x, main.ground_height(s.x, s.y) + 0.2, s.y)
    velocity = Vector3.ZERO
    yaw = atan2(s.x, s.y)
    pitch = 0.0
    recoil_p = 0.0
    slide_t = 0.0
    crouch = false
    sprint = false
    eye = 1.7
    hp = 100.0
    last_hit = t
    _reset_slots()
    reloading = false
    ads = false
    ads_t = 0.0
    hud._clear_input()
    hud.look = Vector2.ZERO
    hud.mv = Vector2.ZERO
    was_firing = false
    was_air = false
    land_dip = 0.0
    shake_amt = 0.0
    cam.h_offset = 0.0
    cam.v_offset = 0.0
    head.rotation.x = 0.0
    head.position.y = eye
    hud.lock = false
    hud.flash(1.0)
    hud.set_ammo(mag, reserve)


# ---------- weapons: swap, grenades, ammo pickups, screen shake ----------
func _clear_model() -> void:
    rparts.clear()
    rrest.clear()
    scope_body = []
    arm_nodes = {}
    for c in gun.get_children():
        gun.remove_child(c)
        c.queue_free()

func _build_model(id: String) -> void:
    match id:
        "pistol": _build_pistol_model()
        "smg": _build_smg_model()
        "lmg": _build_lmg_model()
        "sniper": _build_sniper_model()
        "shotgun": _build_shotgun_model()
        "marksman": _build_marksman_model()
        _: _build_rifle_model()

func _build_pistol_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var glove := _mat(Color(0.09, 0.1, 0.12))
    var sleeve := _mat(Color(0.27, 0.33, 0.18))
    _box(gun, Vector3(0.05, 0.065, 0.2), Vector3(0, 0.02, -0.2), gm)
    _box(gun, Vector3(0.048, 0.085, 0.07), Vector3(0, -0.035, -0.17), pl)
    _box(gun, Vector3(0.012, 0.014, 0.1), Vector3(0, 0.07, -0.12), gm)
    _rpart("mag", _box(gun, Vector3(0.044, 0.14, 0.06), Vector3(0, -0.11, -0.05), pl))
    _box(gun, Vector3(0.12, 0.1, 0.12), Vector3(-0.02, -0.12, 0.02), glove)
    _box(gun, Vector3(0.1, 0.1, 0.3), Vector3(-0.07, -0.2, 0.2), sleeve)
    muzzle = Marker3D.new()
    muzzle.position = Vector3(0, 0.02, -0.33)
    gun.add_child(muzzle)
    flash_mesh = MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.05
    sm.height = 0.1
    flash_mesh.mesh = sm
    flash_mesh.material_override = _mat(Color(1, 0.75, 0.3), true)
    flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    flash_mesh.visible = false
    muzzle.add_child(flash_mesh)

# Shared hands and forearms for the new models (same layout as the AR).
# Two-bone arm: where the elbow sits between shoulder s and wrist w, bending toward 'bend'.
func _elbow(s: Vector3, w: Vector3, bend: Vector3) -> Vector3:
    var l1 := 0.45
    var l2 := 0.5
    var v := w - s
    var d := clampf(v.length(), 0.05, l1 + l2 - 0.01)
    var dir := v.normalized()
    var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
    var perp := (bend - dir * bend.dot(dir)).normalized()
    return s + dir * a + perp * h

# A box piece for an arm segment, so the arm keeps the blocky look of the hand.
func _limb_new(m: Material, r: float) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(r * 2.0, 1.0, r * 2.0)
    mi.mesh = bm
    mi.material_override = m
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gun.add_child(mi)
    return mi

# Stretches a box piece so it runs exactly from a to b.
func _limb_set(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
    var bm := mi.mesh as BoxMesh
    var len := maxf(a.distance_to(b), 0.001)
    bm.size = Vector3(bm.size.x, len, bm.size.z)
    var dir := (b - a) / len
    var ref := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
    var x := ref.cross(dir).normalized()
    var z := x.cross(dir).normalized()
    mi.basis = Basis(x, dir, z)
    mi.position = (a + b) * 0.5

# A square block at the elbow, so the bend has no gap.
func _joint(pos: Vector3, r: float, m: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(r * 2.0, r * 2.0, r * 2.0)
    mi.mesh = bm
    mi.material_override = m
    mi.position = pos
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gun.add_child(mi)
    return mi

# The left hand: one node holding the palm and thumb, so it moves as a single piece.
func _build_left_hand(glove: Material, fz := -0.42) -> void:
    var hand := Node3D.new()
    hand.position = Vector3(-0.02, -0.07, fz)
    gun.add_child(hand)
    _box(hand, Vector3(0.09, 0.09, 0.16), Vector3.ZERO, glove)
    _box(hand, Vector3(0.03, 0.03, 0.07), Vector3(0.05, 0.035, 0.02), glove)
    _rpart("lglove", hand)

# Each arm is one blocky piece that runs from its back end straight into its hand, like the other guns.
func _build_arms(sleeve: Material) -> void:
    arm_nodes = {}
    arm_nodes["larm"] = _limb_new(sleeve, 0.05)
    _update_arms()
    var ra := _limb_new(sleeve, 0.05)
    _limb_set(ra, ARM_BACK_R, RIGHT_WRIST)

# Keeps both arms attached to their hands every frame, so they follow the hands through reloads.
func _update_arms() -> void:
    if arm_nodes.has("larm") and rparts.has("lglove"):
        var w: Vector3 = (rparts["lglove"] as Node3D).position
        _limb_set(arm_nodes["larm"], ARM_BACK_L, w)
    if arm_nodes.has("rarm") and rparts.has("rglove"):
        var rw: Vector3 = (rparts["rglove"] as Node3D).position
        _limb_set(arm_nodes["rarm"], ARM_BACK_R, rw)

func _hands(fore_z: float, one_piece := false) -> void:
    var glove := _mat(Color(0.09, 0.1, 0.12))
    var sleeve := _mat(Color(0.27, 0.33, 0.18))
    if one_piece:
        _build_left_hand(glove, fore_z)
        arm_nodes["larm"] = _limb_new(sleeve, 0.05)
        _rpart("rglove", _box(gun, Vector3(0.09, 0.1, 0.1), RIGHT_WRIST, glove))
        arm_nodes["rarm"] = _limb_new(sleeve, 0.05)
        _update_arms()
        return
    _rpart("lglove", _box(gun, Vector3(0.09, 0.09, 0.16), Vector3(-0.02, -0.07, fore_z), glove))
    _rpart("larm", _box(gun, Vector3(0.1, 0.1, 0.34), Vector3(-0.09, -0.16, fore_z + 0.24), sleeve))
    _box(gun, Vector3(0.09, 0.1, 0.1), Vector3(0.0, -0.1, 0.12), glove)
    _box(gun, Vector3(0.1, 0.1, 0.3), Vector3(0.08, -0.18, 0.3), sleeve)

# Muzzle point and muzzle flash for the new models.
func _add_muzzle(z: float, y: float) -> void:
    muzzle = Marker3D.new()
    muzzle.position = Vector3(0, y, z)
    gun.add_child(muzzle)
    flash_mesh = MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.05
    sm.height = 0.1
    flash_mesh.mesh = sm
    flash_mesh.material_override = _mat(Color(1, 0.75, 0.3), true)
    flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    flash_mesh.visible = false
    muzzle.add_child(flash_mesh)

# VIPER SMG: short and compact with a long magazine.
func _build_smg_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    _box(gun, Vector3(0.06, 0.072, 0.24), Vector3(0, 0.03, 0.0), gm)
    _box(gun, Vector3(0.034, 0.034, 0.2), Vector3(0, 0.03, -0.3), pl)
    _box(gun, Vector3(0.05, 0.02, 0.2), Vector3(0, 0.07, -0.12), gm)
    _rpart("mag", _box(gun, Vector3(0.03, 0.22, 0.05), Vector3(0, -0.11, 0.0), pl))
    _rpart("spare", _box(gun, Vector3(0.03, 0.22, 0.05), Vector3(-0.2, -0.2, -0.3), pl))
    _box(gun, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.09, 0.14), pl)
    _box(gun, Vector3(0.04, 0.05, 0.14), Vector3(0, 0.0, 0.26), tanm)
    _hands(-0.36, true)
    _add_muzzle(-0.42, 0.03)

# WARDEN LMG: heavy receiver, shrouded barrel, bipod and side ammo box.
func _build_lmg_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    _box(gun, Vector3(0.09, 0.1, 0.34), Vector3(0, 0.03, 0.0), gm)
    _rpart("charge", _box(gun, Vector3(0.02, 0.03, 0.05), Vector3(-0.05, 0.04, 0.04), gm))   # charging handle, left side
    _box(gun, Vector3(0.075, 0.075, 0.3), Vector3(0, 0.03, -0.3), pl)
    _box(gun, Vector3(0.03, 0.03, 0.2), Vector3(0, 0.03, -0.6), gm)
    _box(gun, Vector3(0.012, 0.13, 0.012), Vector3(-0.03, -0.07, -0.56), pl)
    _box(gun, Vector3(0.012, 0.13, 0.012), Vector3(0.03, -0.07, -0.56), pl)
    _rpart("ammo", _box(gun, Vector3(0.1, 0.12, 0.14), Vector3(0.07, -0.01, 0.0), tanm))
    _box(gun, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.1, 0.12), pl)
    _box(gun, Vector3(0.05, 0.08, 0.22), Vector3(0, -0.01, 0.32), pl)
    _hands(-0.42, true)
    _add_muzzle(-0.72, 0.03)

# See-through lens glass.
func _glass_mat() -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.3, 0.6, 0.75, 0.2)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.disable_fog = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

# Scope body parts (tube, bells, eyepiece, turrets, mounts) that are hidden while looking through the scope.
func _scope_part(n: Node3D) -> void:
    scope_body.append(n)

# Cylinder piece for scope parts. rot is in radians: (PI/2, 0, 0) lays it along Z, (0, 0, PI/2) along X.
func _cyl(pos: Vector3, r: float, h: float, rot: Vector3, m: Material) -> MeshInstance3D:
    var cm := CylinderMesh.new()
    cm.top_radius = r
    cm.bottom_radius = r
    cm.height = h
    cm.radial_segments = 12
    var mi := MeshInstance3D.new()
    mi.mesh = cm
    mi.material_override = m
    mi.position = pos
    mi.rotation = rot
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gun.add_child(mi)
    return mi

# LONGSHOT sniper: long barrel, a real scope with lenses and turrets, bolt handle.
func _build_sniper_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    _box(gun, Vector3(0.05, 0.07, 0.28), Vector3(0, 0.03, 0.0), gm)              # receiver
    _box(gun, Vector3(0.028, 0.028, 0.7), Vector3(0, 0.035, -0.55), pl)          # long barrel
    _scope_part(_box(gun, Vector3(0.02, 0.05, 0.04), Vector3(0, 0.085, -0.33), gm))  # front scope mount
    _scope_part(_box(gun, Vector3(0.02, 0.05, 0.04), Vector3(0, 0.085, -0.16), gm))  # rear scope mount
    _scope_part(_cyl(Vector3(0, 0.12, -0.26), 0.022, 0.3, Vector3(PI / 2, 0, 0), pl))   # scope tube
    _scope_part(_cyl(Vector3(0, 0.12, -0.4), 0.03, 0.05, Vector3(PI / 2, 0, 0), gm))    # objective bell
    _scope_part(_cyl(Vector3(0, 0.12, -0.12), 0.026, 0.04, Vector3(PI / 2, 0, 0), gm))  # eyepiece
    _scope_part(_cyl(Vector3(0, 0.155, -0.26), 0.012, 0.025, Vector3(0, 0, 0), gm))     # elevation turret
    _scope_part(_cyl(Vector3(0.034, 0.12, -0.26), 0.012, 0.025, Vector3(0, 0, PI / 2), gm))  # windage turret
    _rpart("bolt", _box(gun, Vector3(0.02, 0.02, 0.04), Vector3(0.035, 0.05, 0.04), tanm))  # bolt handle
    _rpart("mag", _box(gun, Vector3(0.036, 0.13, 0.05), Vector3(0, -0.1, 0.0), pl))  # magazine
    _box(gun, Vector3(0.036, 0.12, 0.05), Vector3(0, -0.09, 0.14), pl)           # grip
    _box(gun, Vector3(0.055, 0.1, 0.34), Vector3(0, -0.01, 0.32), tanm)          # stock
    _rpart("spare", _box(gun, Vector3(0.036, 0.13, 0.05), Vector3(-0.2, -0.2, -0.3), pl))
    _hands(-0.38, true)
    _add_muzzle(-0.92, 0.035)

# BREACHER shotgun: wide receiver, fat barrel, tube magazine and pump.
func _build_shotgun_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    _box(gun, Vector3(0.08, 0.09, 0.26), Vector3(0, 0.03, 0.0), gm)
    _box(gun, Vector3(0.05, 0.05, 0.36), Vector3(0, 0.04, -0.31), pl)
    _box(gun, Vector3(0.03, 0.03, 0.42), Vector3(0, -0.01, -0.2), pl)
    _rpart("pump", _box(gun, Vector3(0.07, 0.05, 0.12), Vector3(0, -0.01, -0.36), tanm))
    _rpart("shell", _box(gun, Vector3(0.025, 0.025, 0.07), Vector3(0.2, -0.02, -0.15), tanm))
    _box(gun, Vector3(0.04, 0.13, 0.05), Vector3(0, -0.1, 0.1), pl)
    _box(gun, Vector3(0.05, 0.1, 0.22), Vector3(0, 0.0, 0.33), tanm)
    _hands(-0.36, true)
    _add_muzzle(-0.5, 0.04)

# HAWK DMR: tan handguard, muzzle brake, flat optic on a rail, angled magazine and cheek-riser stock.
func _build_marksman_model() -> void:
    var gm := _mat(Color(0.19, 0.2, 0.23))
    var pl := _mat(Color(0.09, 0.1, 0.11))
    var tanm := _mat(Color(0.72, 0.6, 0.38))
    _box(gun, Vector3(0.05, 0.075, 0.3), Vector3(0, 0.03, 0.0), gm)              # receiver
    _box(gun, Vector3(0.03, 0.02, 0.22), Vector3(0, 0.075, -0.02), gm)           # top rail
    _scope_part(_box(gun, Vector3(0.036, 0.05, 0.12), Vector3(0, 0.11, -0.1), pl))      # optic body
    _scope_part(_cyl(Vector3(0, 0.11, -0.18), 0.02, 0.05, Vector3(PI / 2, 0, 0), pl))   # sunshade
    _scope_part(_cyl(Vector3(0, 0.11, -0.03), 0.018, 0.03, Vector3(PI / 2, 0, 0), gm))  # eyepiece
    _scope_part(_cyl(Vector3(0, 0.14, -0.1), 0.01, 0.02, Vector3(0, 0, 0), gm))         # turret knob
    _box(gun, Vector3(0.058, 0.058, 0.24), Vector3(0, 0.02, -0.28), tanm)        # tan handguard
    _box(gun, Vector3(0.026, 0.026, 0.36), Vector3(0, 0.03, -0.56), pl)          # medium barrel
    _box(gun, Vector3(0.04, 0.04, 0.07), Vector3(0, 0.03, -0.74), gm)            # muzzle brake
    var mg := _box(gun, Vector3(0.034, 0.17, 0.05), Vector3(0, -0.1, -0.02), pl)  # magazine
    mg.rotation.x = 0.15
    _rpart("mag", mg)
    _rpart("charge", _box(gun, Vector3(0.012, 0.02, 0.04), Vector3(0.0, 0.095, 0.05), gm))  # charging handle
    _box(gun, Vector3(0.038, 0.12, 0.05), Vector3(0, -0.09, 0.13), pl)           # grip
    _box(gun, Vector3(0.05, 0.08, 0.26), Vector3(0, -0.01, 0.3), tanm)           # stock
    _box(gun, Vector3(0.04, 0.03, 0.12), Vector3(0, 0.03, 0.22), gm)             # cheek riser
    _rpart("spare", _box(gun, Vector3(0.034, 0.17, 0.05), Vector3(-0.2, -0.2, -0.3), pl))
    _hands(-0.3, true)
    _add_muzzle(-0.8, 0.03)

# ---------- reload animations: each weapon moves its own named parts (p goes 0 -> 1 over the reload) ----------
var mag_dropped := false     # the thrown magazine has been spawned this reload
var throw_land := Vector3.ZERO   # world point where the thrown magazine lands
var shell_total := 0            # shells to load in this reload
var shells_added := 0           # shells loaded so far in this reload
var reload_fire_req := false    # fire was pressed during the reload
var shot_queued := false        # shotgun: a tap came in during the cooldown
var rparts := {}   # part name -> node that moves during a reload
var rrest := {}    # part name -> [position, rotation] at rest
var scope_body: Array = []   # scope parts hidden while aiming through the scope
var arm_nodes := {}          # first-person arm pieces (rifle only)

func _rpart(pname: String, n: Node3D) -> void:
    rparts[pname] = n
    rrest[pname] = [n.position, n.rotation]

func _ss(x: float) -> float:
    return x * x * (3.0 - 2.0 * x)

# Ramps 0 -> 1 across [a, b], holds at 1 until c, then eases back to 0 by d.
func _hold(p: float, a: float, b: float, c: float, d: float) -> float:
    var up := _ss(clampf((p - a) / (b - a), 0.0, 1.0))
    var down := _ss(clampf((p - c) / (d - c), 0.0, 1.0))
    return up * (1.0 - down)

func _reset_parts() -> void:
    for k in rparts:
        var n: Node3D = rparts[k]
        var r: Array = rrest[k]
        n.position = r[0]
        n.rotation = r[1]
        n.visible = k != "shell" and k != "spare"

func _move(pname: String, p: float, a: float, b: float, c: float, d: float, off: Vector3) -> void:
    if not rparts.has(pname):
        return
    var r: Array = rrest[pname]
    (rparts[pname] as Node3D).position = r[0] + off * _hold(p, a, b, c, d)

func _turn(pname: String, p: float, a: float, b: float, c: float, d: float, rot: Vector3) -> void:
    if not rparts.has(pname):
        return
    var r: Array = rrest[pname]
    (rparts[pname] as Node3D).rotation = r[1] + rot * _hold(p, a, b, c, d)

# Moves this weapon's parts for progress p and returns the gun-level tilt to add this frame.
# Moves smoothly through keyframes (times ascending, vals the same length) and returns the position at p.
func _keys(p: float, times: Array, vals: Array) -> Vector3:
    if p <= float(times[0]):
        return vals[0]
    for i in range(1, times.size()):
        if p <= float(times[i]):
            var t := _ss(clampf((p - float(times[i - 1])) / (float(times[i]) - float(times[i - 1])), 0.0, 1.0))
            return (vals[i - 1] as Vector3).lerp(vals[i], t)
    return vals[vals.size() - 1]

func _abs_keys(pname: String, p: float, times: Array, vals: Array) -> void:
    if rparts.has(pname):
        (rparts[pname] as Node3D).position = _keys(p, times, vals)

func _vis(pname: String, on: bool) -> void:
    if rparts.has(pname):
        (rparts[pname] as Node3D).visible = on

# VANGUARD (AR) reload: left hand pulls the magazine out, grabs a spare from the pouch and seats it.
# VANGUARD (AR) reload, 2.2 s: grip the magazine, pull it down, wind up, flick it away.
# It flies in an arc with a spin and lands. The hand then fetches a fresh magazine from the body and seats it.
func _pose_assault(p: float) -> Vector3:
    var t := p * 2.2
    var M: Vector3 = rrest["mag"][0]          # magazine in the well
    var Rg: Vector3 = rrest["lglove"][0]      # left hand at the forward grip
    var G := Vector3(-0.04, -0.16, -0.02)     # hand on the magazine
    var P := Vector3(-0.04, -0.30, 0.04)      # hand pulls the magazine down
    var W := Vector3(-0.12, -0.22, 0.22)      # windup: hand back toward the shoulder
    var F := Vector3(-0.20, -0.20, -0.20)     # flick: hand snaps forward and releases
    var B := Vector3(0.05, -0.95, 0.2)        # hand drops to the body, out of view
    var D := M - G                            # magazine offset while held
    var gt := [0.0, 0.30, 0.45, 0.55, 0.62, 1.00, 1.30, 1.70, 1.85, 2.2]
    var gv := [Rg, G, P, W, F, F, B, G, G, Rg]
    _abs_keys("lglove", t, gt, gv)
    var hand := _keys(t, gt, gv)
    var g := gun.global_transform
    var mag: Node3D = rparts["mag"]
    if t < 0.62:
        mag.position = hand + D
        mag.rotation = Vector3.ZERO
    elif t < 1.00:
        var u := clampf((t - 0.62) / 0.38, 0.0, 1.0)
        var start := g * F
        var world := start.lerp(throw_land, u) + Vector3(0.0, 0.4 * 4.0 * u * (1.0 - u), 0.0)   # gravity-like arc
        mag.position = g.affine_inverse() * world
        mag.rotation = Vector3(u * TAU * 2.0, u * 0.6, 0.0)                                   # tumbling spin
    else:
        mag.position = M
        mag.rotation = Vector3.ZERO
    _vis("mag", t < 1.00 or t >= 1.85)
    if t >= 1.00 and not mag_dropped:
        mag_dropped = true
        _drop_world_mag()
    _vis("spare", t >= 1.30 and t < 1.85)
    if t >= 1.30:
        (rparts["spare"] as Node3D).position = hand + D   # fresh magazine comes up with the hand
    var slap := _hold(t, 1.70, 1.76, 1.80, 1.86)
    return Vector3(0.07 * slap, 0.0, 0.12 * _hold(t, 0.30, 0.45, 0.62, 1.00))

# A point on the ground in front and to the left of the camera, where the thrown magazine lands.
func _land_point() -> Vector3:
    var f := -cam.global_transform.basis.z
    var flat := Vector3(f.x, 0.0, f.z).normalized()
    var left := -cam.global_transform.basis.x
    var p := cam.global_position + flat * 1.2 + left * 0.45
    return Vector3(p.x, main.ground_height(p.x, p.z) + 0.1, p.z)

# The thrown magazine stays in the world for 10 seconds, then goes away.
func _drop_world_mag(sz := Vector3(0.034, 0.2, 0.05)) -> void:
    var d := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = sz
    d.mesh = bm
    d.material_override = _mat(Color(0.09, 0.1, 0.11))
    main.add_child(d)
    d.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 1.5)), throw_land)
    _free_later(d)

func _free_later(d: Node3D) -> void:
    await get_tree().create_timer(10.0).timeout
    if is_instance_valid(d):
        d.queue_free()

# VIPER (SMG) reload, 1.6 s: pull the magazine, throw it, fetch a fresh one from the body, seat it with a slap.
func _pose_smg(p: float) -> Vector3:
    var t := p * 1.6
    var M: Vector3 = rrest["mag"][0]         # magazine in the well
    var Rg: Vector3 = rrest["lglove"][0]     # left hand at the forward grip
    var G := Vector3(-0.035, -0.13, -0.01)   # left hand on the magazine
    var P := Vector3(-0.035, -0.28, 0.02)    # hand pulls the magazine down
    var T := Vector3(-0.22, -0.18, -0.45)    # hand flings the magazine forward-left
    var B := Vector3(0.05, -0.95, 0.2)       # hand drops to the body, out of view
    var D := M - G                           # magazine offset while held
    var gt := [0.0, 0.25, 0.40, 0.60, 0.85, 1.15, 1.30, 1.60]
    var gv := [Rg, G, P, T, B, G, G, Rg]
    _abs_keys("lglove", t, gt, gv)
    var ph := P + D
    var land := gun.global_transform.affine_inverse() * throw_land
    var apex := (land + ph) * 0.5 + Vector3(0, 0.25, 0)
    _abs_keys("mag", t, [0.0, 0.25, 0.40, 0.50, 0.60, 1.30, 1.60], [M, M, ph, apex, land, M, M])
    _vis("mag", t < 0.60 or t >= 1.30)
    if t >= 0.60 and not mag_dropped:
        mag_dropped = true
        _drop_world_mag(Vector3(0.03, 0.22, 0.05))
    _abs_keys("spare", t, [0.0, 0.85, 1.15, 1.30, 1.60], [B + D, B + D, M, M, M])
    _vis("spare", t >= 0.85 and t < 1.30)
    var slap := _hold(t, 1.12, 1.2, 1.25, 1.32)
    return Vector3(0.07 * slap, 0, 0.1 * _hold(t, 0.0, 0.25, 0.6, 1.15))

# A world piece that falls to the ground and stays for 10 seconds.
func _drop_world_part(sz: Vector3, col: Color, rot: Vector3, pos: Vector3) -> void:
    var d := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = sz
    d.mesh = bm
    d.material_override = _mat(col)
    main.add_child(d)
    d.global_transform = Transform3D(Basis.from_euler(rot), pos)
    _free_later(d)

# WARDEN (LMG) reload, 3.0 s: the left hand struggles to pull the side ammo box out, the box drops,
# a fresh box goes in, and the left hand pulls the charging handle back.
func _pose_lmg(p: float) -> Vector3:
    var t := p * 3.0
    var A: Vector3 = rrest["ammo"][0]         # ammo box in the right-side slot
    var R: Vector3 = rrest["lglove"][0]       # left hand at the forward grip
    var G := Vector3(0.04, -0.03, -0.02)      # hand reaches across to the box
    var O := G + Vector3(0.20, -0.02, 0.0)    # box pulled fully out
    var B := Vector3(0.05, -0.95, 0.2)        # hand drops to the body, out of view
    var H := Vector3(-0.085, 0.04, 0.04)       # hand grips the charging handle
    var Z := Vector3(0.0, 0.0, 0.10)          # how far the handle is pulled back
    var D := A - G                            # box offset while held
    # struggle shake, strong on both pulls
    var amp := 0.006 * _hold(t, 0.40, 0.50, 0.70, 0.78) + 0.012 * _hold(t, 0.85, 0.95, 1.10, 1.20)
    var shake := Vector3(sin(t * 38.0), cos(t * 31.0) * 0.6, sin(t * 27.0) * 0.3) * amp
    var gt := [0.0, 0.40, 0.75, 0.85, 1.20, 1.45, 1.70, 2.05, 2.25, 2.30, 2.45, 2.55, 2.60, 2.75, 3.0]
    var gv := [R, G, G, G, O, O, B, G, H, H, H + Z, H + Z, H + Z, R, R]
    var hand := _keys(t, gt, gv) + shake
    (rparts["lglove"] as Node3D).position = hand
    _move("charge", t, 2.30, 2.45, 2.55, 2.70, Z)
    var g := gun.global_transform
    var box: Node3D = rparts["ammo"]
    var rel := g * (O + D)                    # where the box is when the hand lets go
    if t < 0.40:
        box.position = A
    elif t < 0.75:
        box.position = hand + D + Vector3(0.04 * _hold(t, 0.45, 0.55, 0.60, 0.75), 0.0, 0.0)   # first pull: out a little, slips back
    elif t < 1.20:
        box.position = hand + D                                                                # second pull: moves with the hand
    elif t < 1.45:
        var u := clampf((t - 1.20) / 0.25, 0.0, 1.0)
        var fall := Vector3(rel.x, lerpf(rel.y, main.ground_height(rel.x, rel.z) + 0.06, u * u), rel.z)
        box.position = g.affine_inverse() * fall                                               # drops straight down
    elif t < 1.70:
        box.position = A
    elif t < 2.05:
        box.position = hand + D                                                                # fresh box comes up
    else:
        box.position = A
    _vis("ammo", t < 1.45 or t >= 1.70)
    if t >= 1.45 and not mag_dropped:
        mag_dropped = true
        _drop_world_part(Vector3(0.1, 0.12, 0.14), Color(0.72, 0.6, 0.38), Vector3.ZERO,
                         Vector3(rel.x, main.ground_height(rel.x, rel.z) + 0.06, rel.z))
    # the box clicks in and the gun jolts; the barrel lifts on each pull and rolls on the second
    var pull1 := _hold(t, 0.40, 0.50, 0.70, 0.78)
    var pull2 := _hold(t, 0.85, 0.95, 1.10, 1.20)
    var jolt := _hold(t, 2.05, 2.10, 2.14, 2.18)
    return Vector3(-0.08 * pull1 - 0.06 * pull2 + 0.03 * jolt, 0.0, 0.04 * pull1 + 0.10 * pull2)

# LONGSHOT (sniper) reload: the gun rolls to show the well, the magazine drops straight down,
# the left hand fetches a fresh magazine from the body, then the right hand cycles the bolt.
func _pose_sniper(p: float) -> Vector3:
    var t: float = p * float(WEAPONS["sniper"]["reload"])
    var M: Vector3 = rrest["mag"][0]          # magazine in the well
    var Rg: Vector3 = rrest["lglove"][0]      # left hand at the forward grip
    var RR: Vector3 = rrest["rglove"][0]      # right hand at the grip
    var B0: Vector3 = rrest["bolt"][0]        # bolt handle at rest
    var G := Vector3(-0.04, -0.12, 0.0)       # left hand on the magazine
    var D: Vector3 = M - G                    # magazine offset while held
    var BODY := Vector3(0.05, -0.95, 0.2)     # hand drops to the body, out of view
    var BODY2 := Vector3(0.05, -0.6, 0.2)     # hand pulls the fresh magazine up
    var UP := Vector3(0.0, 0.02, 0.0)         # seating push
    var BK: Vector3 = B0 + Vector3(0.05, 0.0, 0.0)   # right hand grips beside the bolt handle
    var BACK := Vector3(0.0, 0.0, 0.1)        # bolt pulled back

    # Left hand: reach to the well, fetch from the body, seat, return to the handguard.
    _abs_keys("lglove", t, [0.0, 0.20, 0.40, 0.70, 0.90, 1.20, 1.30, 1.35, 1.45, 3.0],
        [Rg, G, G, BODY, BODY2, G, G + UP, G, Rg, Rg])

    # Magazine: falls straight down between 0.2 and 0.4 s, then the fresh one sits in the well.
    var g: Transform3D = gun.global_transform
    var floor_w: Vector3 = g * M
    floor_w.y = main.ground_height(floor_w.x, floor_w.z) + 0.03
    var land: Vector3 = g.affine_inverse() * floor_w
    var mag_pos: Vector3
    if t < 0.40:
        mag_pos = _keys(t, [0.0, 0.20, 0.40], [M, M, land])
    else:
        mag_pos = M + UP * _hold(t, 1.20, 1.30, 1.33, 1.40)
    (rparts["mag"] as Node3D).position = mag_pos
    _vis("mag", t < 0.40 or t >= 1.20)
    if t >= 0.40 and not mag_dropped:
        mag_dropped = true
        _drop_world_part(Vector3(0.036, 0.13, 0.05), Color(0.09, 0.1, 0.11), Vector3(0.0, 0.0, 0.15), floor_w)

    # Fresh magazine: rides in the left hand from the body to the well.
    _abs_keys("spare", t, [0.70, 0.90, 1.20], [BODY + D, BODY2 + D, M])
    _vis("spare", t >= 0.70 and t < 1.20)

    # Right hand: leaves the grip, cycles the bolt, returns to the grip. The bolt moves with the hand.
    var tR := [0.0, 1.45, 1.55, 1.75, 1.90, 2.10, 2.60, 3.0]
    _abs_keys("rglove", t, tR, [RR, RR, BK, BK + BACK, BK, BK, RR, RR])
    _abs_keys("bolt", t, tR, [B0, B0, B0, B0 + BACK, B0, B0, B0, B0])

    # Gun rolls about 10 degrees to show the well, then comes back level for aim.
    return Vector3(0.0, 0.0, 0.17 * _hold(t, 0.0, 0.20, 2.10, 2.60))

# HAWK (DMR) reload, 2.2 s: the gun rolls to show the well, the left hand pulls the magazine down,
# winds up and flicks it away. It flies in an arc with a spin and lands. The hand fetches a fresh
# magazine from the body and seats it, then the right hand pulls the charging handle back.
func _pose_marksman(p: float) -> Vector3:
    var t: float = p * float(WEAPONS["marksman"]["reload"])
    var M: Vector3 = rrest["mag"][0]          # magazine in the well
    var MR: Vector3 = rrest["mag"][1]         # its angled rest rotation
    var Rg: Vector3 = rrest["lglove"][0]      # left hand at the forward grip
    var RR: Vector3 = rrest["rglove"][0]      # right hand at the grip
    var CH: Vector3 = rrest["charge"][0]      # charging handle at rest
    var G := Vector3(-0.04, -0.13, -0.02)     # left hand on the magazine
    var P := Vector3(-0.04, -0.27, 0.02)      # hand pulls the magazine down
    var W := Vector3(-0.12, -0.22, 0.22)      # windup: hand back toward the shoulder
    var F := Vector3(-0.20, -0.20, -0.20)     # flick: hand snaps forward and releases
    var B := Vector3(0.05, -0.95, 0.2)        # hand drops to the body, out of view
    var B2 := Vector3(0.05, -0.6, 0.2)        # hand pulls the fresh magazine up
    var UP := Vector3(0.0, 0.02, 0.0)         # seating push
    var D: Vector3 = M - G                    # magazine offset while held
    var CHG: Vector3 = CH + Vector3(0.0, -0.02, 0.0)   # right hand on the charging handle
    var BACK := Vector3(0.0, 0.0, 0.08)       # charging handle pulled back

    # Left hand: grip, pull down, wind up, flick away, fetch from the body, seat, return to the handguard.
    var tL := [0.0, 0.20, 0.40, 0.50, 0.58, 0.64, 0.95, 1.05, 1.25, 1.33, 1.40, 1.50, 2.2]
    var vL := [Rg, G, G, P, W, F, B, B2, G, G + UP, G, Rg, Rg]
    var hand: Vector3 = _keys(t, tL, vL)
    (rparts["lglove"] as Node3D).position = hand

    # Magazine: stays in the well, rides the hand while pulled, is thrown in an arc, then the fresh one seats.
    var g: Transform3D = gun.global_transform
    var mag: Node3D = rparts["mag"]
    if t < 0.20:
        mag.position = M
        mag.rotation = MR
    elif t < 0.64:
        mag.position = hand + D
        mag.rotation = MR
    elif t < 1.10:
        var u := clampf((t - 0.64) / 0.46, 0.0, 1.0)
        var start: Vector3 = g * (F + D)
        var world := start.lerp(throw_land, u) + Vector3(0.0, 0.4 * 4.0 * u * (1.0 - u), 0.0)   # gravity-like arc
        mag.position = g.affine_inverse() * world
        mag.rotation = Vector3(u * TAU * 2.0, u * 0.6, 0.0)                                       # tumbling spin
    else:
        mag.position = M + UP * _hold(t, 1.25, 1.33, 1.36, 1.42)
        mag.rotation = MR
    _vis("mag", t < 1.10 or t >= 1.25)
    if t >= 1.10 and not mag_dropped:
        mag_dropped = true
        _drop_world_mag(Vector3(0.034, 0.17, 0.05))

    # Fresh magazine: rides in the hand from the body to the well.
    (rparts["spare"] as Node3D).position = hand + D
    _vis("spare", t >= 0.95 and t < 1.25)

    # Right hand: reaches up, pulls the charging handle back, lets go, returns to the grip.
    var tR := [0.0, 1.40, 1.52, 1.66, 1.76, 2.00, 2.2]
    _abs_keys("rglove", t, tR, [RR, RR, CHG, CHG + BACK, CHG, RR, RR])
    _abs_keys("charge", t, tR, [CH, CH, CH, CH + BACK, CH, CH, CH])

    # Gun rolls about 6 degrees to show the well, then comes back level.
    return Vector3(0.0, 0.0, 0.10 * _hold(t, 0.0, 0.20, 1.25, 1.40))

# BREACHER (shotgun) reload timing, in seconds.
const SHELL_START := 0.25   # gun tilts up before the first shell
const SHELL_T := 0.36       # one shell cycle
const PUMP_T := 0.30        # pump after the last shell

# BREACHER (shotgun) reload: one shell at a time. Each shell goes in when its cycle ends, so the
# player can stop after any shell by pressing fire, which fires straight away.
func _shotgun_reload_step(dt: float) -> Vector3:
    if hud.firing and not was_firing:
        reload_fire_req = true
    reload_t += dt
    var loaded_end: float = SHELL_START + float(shell_total) * SHELL_T
    while shells_added < shell_total and reload_t >= SHELL_START + float(shells_added + 1) * SHELL_T:
        shells_added += 1
        mag += 1
        reserve -= 1
        hud.set_ammo(mag, reserve)
        if reload_fire_req:
            _end_shotgun_reload(true)
            return Vector3.ZERO
    if reload_t >= loaded_end + PUMP_T:
        _end_shotgun_reload(false)
        return Vector3.ZERO
    hud.set_reload(true, clampf(reload_t / (loaded_end + PUMP_T), 0.0, 1.0))
    return _pose_shotgun(reload_t, loaded_end)

func _end_shotgun_reload(shoot: bool) -> void:
    reloading = false
    reload_fire_req = false
    hud.set_ammo(mag, reserve)
    if shoot and mag > 0:
        shot_queued = true

# BREACHER pose: the gun tilts up and to the left, the left hand takes each shell from the body,
# carries it to the loading port on the left of the receiver, pushes it in and returns to the body.
# After the last shell the right hand works the pump and the left hand returns to the handguard.
func _pose_shotgun(t: float, loaded_end: float) -> Vector3:
    var B := Vector3(0.05, -0.95, 0.2)        # hand at the body, out of view
    var Rg: Vector3 = rrest["lglove"][0]      # left hand at the forward grip
    var RR: Vector3 = rrest["rglove"][0]      # right hand at the grip
    var PORT := Vector3(-0.045, 0.0, -0.05)   # loading port on the left side of the receiver
    var PUSH := Vector3(0.0, 0.0, -0.03)      # pushing the shell in
    var SH := Vector3(0.0, 0.03, -0.03)       # shell held in the fingers
    var P0: Vector3 = rrest["pump"][0]        # pump forend at rest
    var PK := P0 + Vector3(0.0, -0.02, 0.0)   # right hand on the pump
    var BACKP := Vector3(0.0, 0.0, 0.08)      # pump pulled back

    var hand: Vector3
    var shell_on := false
    if t < SHELL_START:
        hand = _keys(t, [0.0, SHELL_START], [Rg, B])
    elif t < loaded_end:
        var i := int((t - SHELL_START) / SHELL_T)
        var c := (t - SHELL_START) - float(i) * SHELL_T
        hand = _keys(c, [0.0, 0.20, 0.25, 0.30, SHELL_T], [B, PORT, PORT + PUSH, PORT, B])
        shell_on = c >= 0.02 and c < 0.24
    else:
        hand = _keys(t - loaded_end, [0.0, PUMP_T], [B, Rg])
    (rparts["lglove"] as Node3D).position = hand
    (rparts["shell"] as Node3D).position = hand + SH
    _vis("shell", shell_on)

    var tp := t - loaded_end
    (rparts["rglove"] as Node3D).position = _keys(tp, [0.0, 0.10, 0.16, 0.22, 0.30], [RR, PK, PK + BACKP, PK, RR])
    (rparts["pump"] as Node3D).position = P0 + BACKP * _hold(tp, 0.10, 0.16, 0.16, 0.22)

    var tilt := _hold(t, 0.0, SHELL_START, loaded_end, loaded_end + 0.25)
    return Vector3(0.2 * tilt, 0.0, -0.1 * tilt)

func _reload_pose(p: float) -> Vector3:
    match cur:
        "pistol":
            _move("mag", p, 0.0, 0.25, 0.6, 0.9, Vector3(0, -0.2, 0.0))
            return Vector3(0, 0, 0.15 * _hold(p, 0.0, 0.25, 0.6, 0.9))
        "smg":
            return _pose_smg(p)
        "lmg":
            return _pose_lmg(p)
        "sniper":
            return _pose_sniper(p)
        "shotgun":
            if rparts.has("shell"):
                var sh: Node3D = rparts["shell"]
                sh.visible = p >= 0.1 and p < 0.45
                sh.position = (rrest["shell"][0] as Vector3).lerp(Vector3(0, -0.01, -0.12), _ss(clampf((p - 0.1) / 0.3, 0.0, 1.0)))
            _move("pump", p, 0.6, 0.7, 0.75, 0.9, Vector3(0, 0, 0.08))
            var tilt := _hold(p, 0.0, 0.1, 0.45, 0.55)
            return Vector3(0.2 * tilt, 0, 0.1 * tilt)
        "marksman":
            return _pose_marksman(p)
        "assault":
            return _pose_assault(p)
        _:
            _move("mag", p, 0.0, 0.3, 0.6, 0.9, Vector3(0, -0.22, 0.04))
            _turn("mag", p, 0.0, 0.3, 0.6, 0.9, Vector3(0.2, 0, 0))
            return Vector3(0, 0, 0.25 * _hold(p, 0.0, 0.3, 0.6, 0.9))

func _swap_to(id: String) -> void:
    if id == cur or swap_t > 0.0 or dead:
        return
    swap_to = id
    swap_t = 0.0001
    reloading = false
    ads = false

func _do_swap_switch() -> void:
    slots[cur] = {"mag": mag, "res": reserve}
    cur = swap_to
    swap_to = ""
    mag = int(slots[cur]["mag"])
    reserve = int(slots[cur]["res"])
    _clear_model()
    _build_model(cur)
    hud.set_weapon(WEAPONS[cur]["name"])
    hud.set_ammo(mag, reserve)

# Builds a weapon model into a preview holder (used by the loadout page) without touching the live gun.
func build_preview(holder: Node3D, id: String) -> void:
    var s_gun = gun
    var s_parts = rparts
    var s_rest = rrest
    var s_muzzle = muzzle
    var s_flash = flash_mesh
    var s_scope = scope_body
    var s_arms = arm_nodes
    rparts = {}
    rrest = {}
    scope_body = []
    arm_nodes = {}
    for c in holder.get_children():
        holder.remove_child(c)
        c.queue_free()
    gun = holder
    _build_model(id)
    gun = s_gun
    rparts = s_parts
    rrest = s_rest
    muzzle = s_muzzle
    flash_mesh = s_flash
    scope_body = s_scope
    arm_nodes = s_arms

# Field of view when aiming: scoped weapons zoom in.
func _ads_fov() -> float:
    match cur:
        "sniper":
            return 26.0
        "marksman":
            return 34.0
        _:
            return 52.0

func _reset_slots() -> void:
    swap_t = 0.0
    bolt_t = 0.0
    was_scope = false
    pump_t = 0.0
    swap_to = ""
    cur = primary_pick
    slots = {cur: {"mag": int(WEAPONS[cur]["mag"]), "res": int(WEAPONS[cur]["max"])}, "pistol": {"mag": 12, "res": 60}}
    _clear_model()
    _build_model(cur)
    mag = int(WEAPONS[cur]["mag"])
    reserve = int(WEAPONS[cur]["max"])
    reloading = false
    gren_cd = 0.0
    grenades = MAX_GREN
    hud.set_weapon(WEAPONS[cur]["name"])
    hud.set_grenades(grenades)
    hud.set_ammo(mag, reserve)

func _throw_grenade() -> void:
    if grenades <= 0 or gren_cd > 0.0 or dead or swap_t > 0.0:
        return
    grenades -= 1
    gren_cd = 1.2
    hud.set_grenades(grenades)
    var dir := -cam.global_transform.basis.z
    var g := Grenade.new()
    g.main = main
    main.add_child(g)
    g.launch(cam.global_position + dir * 0.6, dir * 15.0 + Vector3(0, 4.0, 0) + velocity * 0.4)

# Adds up to 30 rounds to the active weapon's reserve; returns how many were added.
func ammo_pickup() -> int:
    var mx: int = WEAPONS[cur]["max"]
    var got: int = maxi(0, mini(30, mx - reserve))
    reserve += got
    return got

func shake(a: float) -> void:
    shake_amt = maxf(shake_amt, a)


# Dust kicked up behind the player while sliding on the ground.
func _setup_dust() -> void:
    dust = CPUParticles3D.new()
    dust.emitting = false
    dust.amount = 16
    dust.lifetime = 0.6
    dust.direction = Vector3.UP
    dust.spread = 60.0
    dust.initial_velocity_min = 0.6
    dust.initial_velocity_max = 1.6
    dust.gravity = Vector3(0, -1.5, 0)
    dust.scale_amount_min = 0.8
    dust.scale_amount_max = 1.6
    dust.position = Vector3(0, 0.08, 0)
    var sm := SphereMesh.new()
    sm.radius = 0.09
    sm.height = 0.18
    sm.material = _mat(Color(0.75, 0.68, 0.52), true)
    dust.mesh = sm
    add_child(dust)
