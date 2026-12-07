class_name Bot
extends CharacterBody3D

# Behaviour profiles. close/far: strafe distances, engage: range to start shooting,
# speed: chase speed, strafe: circling speed, rate/burst: fire cadence, spread: accuracy scale.
const ROLES := {
    "rusher": {"name": "RUSHER", "close": 3.5, "far": 7.0, "engage": 30.0, "speed": 4.4, "strafe": 2.9, "rate": 0.11, "burst": 6, "spread": 1.3},
    "strafer": {"name": "STRAFER", "close": 13.0, "far": 21.0, "engage": 60.0, "speed": 3.0, "strafe": 2.0, "rate": 0.2, "burst": 3, "spread": 0.8},
    "soldier": {"name": "SOLDIER", "close": 9.0, "far": 17.0, "engage": 45.0, "speed": 3.6, "strafe": 2.3, "rate": 0.16, "burst": 4, "spread": 1.0},
}
var role: Dictionary = ROLES["soldier"]
var role_name := "SOLDIER"
var team := -1          # search and destroy: 0 = your side, 1 = the other side, -1 = no team

var main: Main
var hp := 140.0
var alive := false
var state := 0          # 0 patrol, 1 chase, 2 strafe + shoot
var see := false
var lt := 0.0
var react := 0.0
var cd := 0.0
var n := 0
var lost := 0.0
var last := Vector2.ZERO
var sd := 1.0
var st := 1.0
var ph := 0.0
var aim := 0.0
var sk := 0.0
var sx := 0.0
var sz := 0.0
var yaw := 0.0
var dead_t := 0.0
var tgt := Vector2.ZERO
var model: Node3D
var camo_o: StandardMaterial3D
var camo_d: StandardMaterial3D
var skin_enemy := false
var bomb_mark: MeshInstance3D
var job := ""           # "plant" or "defuse" while this bot has a bomb job
var job_site := Vector2.ZERO
var job_name := ""
var job_t := 0.0
var job_busy := false   # a plant or defuse has started and cannot be stopped
var hvel := Vector2.ZERO      # horizontal velocity, eased so starts, stops and turns take time
var slide_t := 0.0            # time left in a slide
var cover_on := false
var cover_pt := Vector2.ZERO
var cover_t := 0.0
const ACCEL := 14.0
var steer_t := 0.0             # time until the wall check is redone
var steer_dir := Vector2.ZERO  # the clear direction the bot is actually walking
var prog_t := 0.0             # time since the bot last checked it was getting somewhere
var prog_pos := Vector2.ZERO
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var muzzle: Marker3D

func _ready() -> void:
    collision_layer = 0
    collision_mask = 1
    floor_snap_length = 0.35
    var cs := CollisionShape3D.new()
    var sh := CapsuleShape3D.new()
    sh.radius = 0.4
    sh.height = 1.8
    cs.shape = sh
    cs.position.y = 0.9
    add_child(cs)
    model = Node3D.new()
    model.scale = Vector3.ONE * Main.FIG_SCALE
    add_child(model)
    var skin := _mat(Color(0.82, 0.62, 0.48))
    var oliv := _mat(Color(0.29, 0.36, 0.16))
    var dark := _mat(Color(0.18, 0.23, 0.1))
    camo_o = oliv
    camo_d = dark
    var gunm := _mat(Color(0.09, 0.1, 0.11))
    var vest := _mat(Color(0.12, 0.14, 0.17))
    var visor := _mat(Color(0.9, 0.2, 0.15))
    _part(model, Vector3(0.44, 0.56, 0.26), Vector3(0, 1.15, 0), oliv, true)
    _part(model, Vector3(0.46, 0.34, 0.3), Vector3(0, 1.2, 0), vest, false)
    _part(model, Vector3(0.38, 0.2, 0.24), Vector3(0, 0.8, 0), dark, true)
    _part(model, Vector3(0.25, 0.27, 0.25), Vector3(0, 1.62, 0), skin, true)
    _part(model, Vector3(0.27, 0.12, 0.27), Vector3(0, 1.75, 0), dark, false)
    _part(model, Vector3(0.22, 0.06, 0.04), Vector3(0, 1.64, -0.13), visor, false)
    bomb_mark = MeshInstance3D.new()
    var bmb := BoxMesh.new()
    bmb.size = Vector3(0.3, 0.22, 0.3)
    bomb_mark.mesh = bmb
    bomb_mark.material_override = _mat(Color(0.9, 0.1, 0.08))
    bomb_mark.position = Vector3(0, 2.05, 0)
    bomb_mark.visible = false
    model.add_child(bomb_mark)
    for sgn in [-1.0, 1.0]:
        var lp := Node3D.new()
        lp.position = Vector3(0.1 * sgn, 0.72, 0)
        model.add_child(lp)
        _part(lp, Vector3(0.16, 0.72, 0.17), Vector3(0, -0.36, 0), oliv, true)
        _part(lp, Vector3(0.18, 0.12, 0.26), Vector3(0, -0.66, -0.03), gunm, false)
        legs.append(lp)
        var ap := Node3D.new()
        ap.position = Vector3(0.29 * sgn, 1.38, 0)
        model.add_child(ap)
        _part(ap, Vector3(0.12, 0.5, 0.13), Vector3(0, -0.24, 0), oliv, true)
        arms.append(ap)
    # rifle held by the right arm (arms[1])
    _part(arms[1], Vector3(0.07, 0.5, 0.09), Vector3(0, -0.55, 0), gunm, false)
    muzzle = Marker3D.new()
    muzzle.position = Vector3(0, -0.82, 0)
    arms[1].add_child(muzzle)

func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    return m

func _part(par: Node3D, sz: Vector3, pos: Vector3, m: Material, shadow: bool) -> void:
    var mi := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size = sz
    mi.mesh = b
    mi.material_override = m
    mi.position = pos
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    par.add_child(mi)

# Enemy bots wear a rust camo. Your side stays olive.
func set_enemy_skin(on: bool) -> void:
    if on == skin_enemy or camo_o == null:
        return
    skin_enemy = on
    camo_o.albedo_color = Color(0.46, 0.25, 0.13) if on else Color(0.29, 0.36, 0.16)
    camo_d.albedo_color = Color(0.3, 0.14, 0.08) if on else Color(0.18, 0.23, 0.1)

# Red marker above the head while this bot carries the bomb.
func set_carrier(on: bool) -> void:
    if bomb_mark != null:
        bomb_mark.visible = on

func set_job(kind: String, site: Vector2, site_name: String) -> void:
    job = kind
    job_site = site
    job_name = site_name
    job_t = 0.0
    job_busy = false

func clear_job() -> void:
    job = ""
    job_t = 0.0
    job_busy = false

# A teammate spotted an enemy: come and help, from where they saw it.
func hear(pos: Vector3) -> void:
    if not alive:
        return
    last = Vector2(pos.x, pos.z)
    lost = 0.0
    if state == 0:
        state = 1

func spawn(s: Vector2) -> void:
    var y: float = main.ground_height(s.x, s.y)
    global_position = Vector3(s.x, y + 0.05, s.y)
    velocity = Vector3.ZERO
    hvel = Vector2.ZERO
    hp = 140.0
    alive = true
    dead_t = 0.0
    visible = true
    model.rotation = Vector3.ZERO
    model.position = Vector3.ZERO
    state = 0
    see = false
    lost = 0.0
    last = s
    react = 0.5
    cd = 1.0
    slide_t = 0.0
    cover_on = false
    steer_t = 0.0
    steer_dir = Vector2.ZERO
    prog_t = 0.0
    prog_pos = s
    _pick_wp()

func _pick_wp() -> void:
    var tries := 0
    while tries < 6:
        tries += 1
        tgt = main.active_patrol[randi() % main.active_patrol.size()]
        if tgt.distance_to(Vector2(global_position.x, global_position.z)) > 8.0:
            return

func alert() -> void:
    var pp := main.player.global_position
    last = Vector2(pp.x, pp.z)
    lost = 0.0
    if state == 0:
        state = 1

func die() -> void:
    alive = false
    dead_t = 0.0
    velocity = Vector3.ZERO
    hvel = Vector2.ZERO
    slide_t = 0.0

# Hit by the player or by the other side. Being shot turns the bot toward the shooter.
func hurt(dmg: float, src := Vector3.ZERO) -> void:
    if not alive:
        return
    hp -= dmg
    if hp <= 0.0:
        die()
        return
    if src != Vector3.ZERO:
        last = Vector2(src.x, src.z)
        lost = 0.0
        if state == 0:
            state = 1
    react = minf(react, 0.2)

# Who this bot fights right now. Free for all (or no team): the player.
# Search and destroy: the other side fights your side, and your side fights the other side.
func _pick_foe() -> Node3D:
    if team < 0 or not main.sd_on():
        return main.player
    var cands: Array = []
    if team == 1:
        if main.player.hp > 0.0:
            cands.append(main.player)
        for b in main.bots:
            if b != self and b.alive and b.team == 0:
                cands.append(b)
    else:
        for b in main.bots:
            if b != self and b.alive and b.team == 1:
                cands.append(b)
    var best: Node3D = null
    var bd := 1.0e9
    for c in cands:
        var dd := (c as Node3D).global_position.distance_to(global_position)
        if dd < bd:
            bd = dd
            best = c
    return best

func _foe_alive(f) -> bool:
    if f is Bot:
        return (f as Bot).alive
    return (f as Player).hp > 0.0

# Tell the teammates where an enemy was seen.
func _share(pos: Vector3) -> void:
    if team < 0:
        return
    for b in main.bots:
        if b != self and b.alive and b.team == team:
            b.hear(pos)

# Cover: a spot about 5 m away that the foe cannot see. Our own spot if none is found.
func _find_cover(from: Vector3) -> Vector2:
    var here := Vector2(global_position.x, global_position.z)
    var eye := from + Vector3(0, 1.6, 0)
    for i in 8:
        var ang := TAU * float(i) / 8.0
        var cand := here + Vector2(cos(ang), sin(ang)) * 5.0
        var r: Dictionary = main.world_ray(eye, Vector3(cand.x, global_position.y + 1.2, cand.y))
        if not r.is_empty():
            return cand
    return here

# Looks ahead with rays and picks the nearest clear direction to the wanted one.
# If every direction is blocked, the bot turns around.
# How far the bot can go in a direction before a wall, up to 4 m.
func _clear_dist(dir: Vector2) -> float:
    var o := global_position + Vector3(0, 0.9, 0)
    var to := o + Vector3(dir.x, 0.0, dir.y) * 4.0
    var r: Dictionary = main.world_ray(o, to)
    if r.is_empty():
        return 4.0
    var rp: Vector3 = r["position"]
    return o.distance_to(rp)

# Picks the direction that goes furthest before a wall, preferring the way it wants to go.
# Only when every direction is blocked does it turn around.
func _steer(want: Vector2) -> Vector2:
    var best: Vector2 = -want
    var best_score: float = -1.0e9
    for i in range(13):
        var a: float = (float(i) - 6.0) * 0.26
        var dv: Vector2 = want.rotated(a)
        var clear: float = _clear_dist(dv)
        var score: float = clear - absf(a) * 0.8
        if score > best_score:
            best_score = score
            best = dv
    if _clear_dist(best) < 0.6:
        return -want
    return best

func _physics_process(dt: float) -> void:
    if not alive:
        dead_t += dt
        model.rotation.x = -1.5 * minf(1.0, dead_t * 3.0)
        if dead_t > 1.4:
            visible = false
        if dead_t > 3.5 and not main.sd_on():
            spawn(main.spawn_point(self))
        return
    var foe := _pick_foe()
    var has_foe := foe != null and _foe_alive(foe)
    var pp: Vector3 = foe.global_position if has_foe else global_position
    var p := global_position
    var here := Vector2(p.x, p.z)
    var dv := Vector2(pp.x - p.x, pp.z - p.z)
    var d := maxf(dv.length(), 0.001)
    var tov := dv / d

    # line of sight, re-checked about 5x per second
    lt -= dt
    if lt <= 0.0:
        lt = 0.2 + randf() * 0.1
        see = false
        if has_foe and d < 80.0:
            var o := p + Vector3(0, 1.6, 0)
            var tp := pp + Vector3(0, 1.2, 0)
            var ln := o.distance_to(tp)
            var r: Dictionary = main.world_ray(o, tp)
            if r.is_empty():
                see = true
            else:
                var rp: Vector3 = r["position"]
                see = o.distance_to(rp) > ln - 0.4
        if see:
            var fwd := Vector2(-sin(yaw), -cos(yaw))
            see = fwd.dot(tov) > -0.34
        if see:
            _share(pp)

    var was := state
    if see and d < 80.0:
        state = 2
        last = Vector2(pp.x, pp.z)
        lost = 0.0
    elif state > 0:
        lost += dt
        if lost > 4.0:
            state = 0
    if was != 2 and state == 2:
        react = 0.22 + randf() * 0.25
        if d > 7.0 and hvel.length() > 2.5 and randf() < 0.6:
            slide_t = 0.55
        elif d > 6.0 and randf() < 0.15:
            slide_t = 0.4

    # hurt: break line of sight and take cover for a few seconds
    if cover_on:
        cover_t -= dt
        if cover_t <= 0.0:
            cover_on = false
    elif hp < 60.0 and state == 2 and see:
        cover_on = true
        cover_pt = _find_cover(pp)
        cover_t = 4.0

    var mvd := Vector2.ZERO
    var sp := 0.0
    var face := Vector2.ZERO
    var can_shoot := false
    if cover_on:
        var ce := cover_pt - here
        var cl := ce.length()
        if cl > 0.8:
            mvd = ce / cl
            sp = float(role["speed"]) * 1.2
        face = tov if see else mvd
        can_shoot = see and d < 6.0
    elif state == 0:
        # patrol, or go to a job spot (guard, plant, defuse)
        var goal := job_site if job != "" else tgt
        var e := goal - here
        var ed := e.length()
        if ed > (1.0 if job != "" else 1.5):
            mvd = e / ed
            sp = 3.2
        elif job == "":
            _pick_wp()
    elif state == 1:
        # chase: run at the last known spot, or at the foe while it is in sight
        var tpos := Vector2(pp.x, pp.z) if see else last
        var e2 := tpos - here
        var ed2 := e2.length()
        if ed2 > 1.5:
            mvd = e2 / ed2
            sp = float(role["speed"]) * 1.15
        face = tov if see else mvd
    else:
        # fight: strafe around the foe, or push to where it was last seen
        if see:
            st -= dt
            if st <= 0.0:
                sd = -sd
                st = 1.0 + randf() * 1.6
            var rad := 0.0
            if d < float(role["close"]):
                rad = -1.0
            elif d > float(role["far"]):
                rad = 0.7
            mvd = Vector2(-tov.y * sd + tov.x * rad, tov.x * sd + tov.y * rad).normalized()
            sp = float(role["strafe"])
            face = tov
            can_shoot = true
            if d > float(role["engage"]):
                mvd = tov
                sp = float(role["speed"])
        else:
            var e3 := last - here
            var ed3 := e3.length()
            if ed3 > 1.2:
                mvd = e3 / ed3
                sp = float(role["speed"])
            face = mvd

    # committed to a plant or defuse: hold the spot and keep shooting, even under fire
    if not job_busy and (job == "plant" or job == "defuse") and here.distance_to(job_site) < 1.2:
        job_busy = true
    if job_busy:
        mvd = Vector2.ZERO
        sp = 0.0
        if has_foe and see:
            can_shoot = true

    # walls: steer around them. A wall straight ahead, with no way round, means turn around.
    if mvd.length() > 0.01:
        steer_t -= dt
        if steer_t <= 0.0 or steer_dir.dot(mvd) < 0.7:
            steer_t = 0.35
            steer_dir = _steer(mvd)
        mvd = steer_dir
    var facing_foe := see and state >= 1 and not cover_on
    if not facing_foe and mvd.length() > 0.01:
        face = mvd

    # movement with momentum: the bot eases into its speed, and a slide gives a short burst
    var boost := 1.0
    if slide_t > 0.0:
        slide_t -= dt
        boost = 1.6
    var want := mvd * sp * boost
    hvel = hvel.move_toward(want, ACCEL * dt)
    velocity.x = hvel.x
    velocity.z = hvel.y
    if is_on_floor():
        velocity.y = -1.0
    else:
        velocity.y -= 28.0 * dt
    move_and_slide()
    if is_on_wall() and mvd.length() > 0.01:
        steer_t = 0.0

    # the body drops and tips while sliding
    var sliding := slide_t > 0.0
    model.position.y = lerpf(model.position.y, -0.45 if sliding else 0.0, 1.0 - exp(-12.0 * dt))
    model.rotation.x = lerpf(model.rotation.x, -0.35 if sliding else 0.0, 1.0 - exp(-12.0 * dt))

    # turn toward the aim point, or the way it is walking
    if face.length() > 0.01:
        var want_yaw := atan2(-face.x, -face.y)
        var turn := 14.0 if role_name == "RUSHER" else 10.0
        yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-turn * dt))
    model.rotation.y = yaw
    var err := 0.0
    if face.length() > 0.01:
        err = absf(angle_difference(yaw, atan2(-face.x, -face.y)))

    react -= dt
    cd -= dt
    # only fire once the bot is facing the foe, so it has to turn to shoot
    if can_shoot and has_foe and see and react <= 0.0 and cd <= 0.0 and err < 0.12:
        _fire(d, foe)

    # finish the plant or defuse; it does not wait for the bot to be unseen
    if job_busy and job != "":
        job_t += dt
        if job_t >= main.sd_mode.job_time(job):
            job_busy = false
            main.sd_mode.bot_job_done(self)

    # stuck: no real progress for over a second means a new spot, and a turn around
    prog_t += dt
    if prog_t >= 1.2:
        if sp > 0.0 and here.distance_to(prog_pos) < 0.4:
            steer_t = 0.0
            steer_dir = _steer(Vector2.from_angle(randf() * TAU))
            hvel = Vector2.ZERO
            if job != "" and not job_busy:
                job_site += Vector2(randf() - 0.5, randf() - 0.5) * 3.0
            elif state == 0 and job == "":
                _pick_wp()
            elif not see:
                state = 0
        prog_pos = here
        prog_t = 0.0

    # limb animation
    ph += sp * dt * 3.2
    var mvf := 1.0 if sp > 0.0 else 0.0
    var sw := sin(ph)
    aim = lerpf(aim, 1.0 if (state == 2 and see) else 0.0, 1.0 - exp(-10.0 * dt))
    legs[0].rotation.x = sw * 0.7 * mvf
    legs[1].rotation.x = -sw * 0.7 * mvf
    arms[0].rotation.x = lerpf(-sw * 0.6 * mvf, 1.45, aim)
    arms[1].rotation.x = lerpf(sw * 0.6 * mvf, 1.45, aim)

func _fire(d: float, foe) -> void:
    main.bot_fired(global_position)
    var o := muzzle.global_position
    var fv: Vector3 = foe.velocity
    # lead the target by a fifth of a second, so a moving target is hit
    var c: Vector3 = foe.global_position + Vector3(0, 1.1, 0) + Vector3(fv.x, 0.0, fv.z) * 0.2
    var dir := (c - o).normalized()
    # spread grows with distance
    var e := (0.004 + d * 0.00025) * float(role["spread"])
    if hvel.length() > 2.0:
        e *= 1.6
    dir += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0 * e
    dir = dir.normalized()
    var far := 120.0
    var r: Dictionary = main.world_ray(o, o + dir * far)
    var wd := far
    if not r.is_empty():
        var rp: Vector3 = r["position"]
        wd = o.distance_to(rp)
    var tt := (c - o).dot(dir)
    var hit := tt > 0.0 and tt < wd and (o + dir * tt).distance_to(c) < 0.45
    if not hit and not r.is_empty():
        main.impact(r["position"], r["normal"])
    main.spawn_tracer(o, o + dir * (tt if hit else wd))
    main.play("bshot", clampf(1.0 - d / 45.0, 0.1, 0.7))
    n += 1
    cd = (0.7 + randf() * 0.5) if n % int(role["burst"]) == 0 else float(role["rate"])
    if hit:
        foe.hurt(8.0, global_position)

func set_role(id: String) -> void:
    role = ROLES[id]
    role_name = role["name"]
