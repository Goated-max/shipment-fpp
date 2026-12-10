extends Node
# Search and destroy (offline practice, Desert Foundry only, 2v2).
# Your side is you and one bot teammate. The other side is two bots.
# Each round one of the four players is picked at random to carry the bomb. The side they are on
# attacks, the other side defends. The carrier plants the bomb by standing in site A or B and holding
# for 5 s (bots do it on their own). Once started it cannot be stopped. Defenders defuse it the same way, for 5 s.
# The bomb goes off 40 s after the plant, which wins for the attackers.
# All defenders dead: attackers win at once. All attackers dead before a plant: defenders win.
# Time runs out before a plant: defenders win.
# If you die: with no teammate left you lose at once. With a teammate left, the round ends at once
# and your side wins with a chance equal to its share of the living fighters (teammates / all).
# First to 4 round wins takes the match.

const WIN_ROUNDS := 4
const FREEZE_T := 10.0
const LIVE_T := 120.0
const PLANT_T := 5.0
const DEFUSE_T := 5.0
const DEFUSE_R := 2.5
const FUSE_T := 40.0
const OVER_T := 4.0
var MY_SPAWNS: Array[Vector2] = []
var ENEMY_SPAWNS: Array[Vector2] = []

enum { FREEZE, LIVE, PLANTED, OVER }

var main: Main
var active := false
var phase: int = FREEZE
var phase_t := 0.0
var round_no := 0
var you_wins := 0
var bots_wins := 0
var att := 0               # team attacking this round (0 = your side, 1 = the other side)
var carrier                # the Player or Bot holding the bomb, or null
var carrier_site := "A"
var plant_t := 0.0
var defuse_t := 0.0
var fuse := 0.0
var planted_site := ""
var bomb: MeshInstance3D
var beacon: MeshInstance3D
var plant_busy := false
var defuse_busy := false
var plant_pending := "A"

# Site zones on the ground as Rect2(min x, min z, width, depth).
var SITES := {
    "A": Rect2(27.0, -17.5, 5.0, 4.5),    # inside the slag shed
    "B": Rect2(-3.0, 20.0, 6.0, 5.0),     # south cross, between the containers
}

# Sites and spawns come from the map: Desert Foundry keeps its own, the Yard reads its grid.
func _apply_map() -> void:
    if main.map_id == "yard" or main.map_id == "depot" or main.map_id == "container":
        var yb = main.map_root
        SITES = yb.sites()
        MY_SPAWNS = yb.my_spawns()
        ENEMY_SPAWNS = yb.enemy_spawns()
        return
    SITES = {"A": Rect2(27.0, -17.5, 5.0, 4.5), "B": Rect2(-3.0, 20.0, 6.0, 5.0)}
    var mine: Array[Vector2] = [Vector2(-22, 42), Vector2(-8, 43), Vector2(20, 42), Vector2(-6, 36)]
    var theirs: Array[Vector2] = [Vector2(-22, -42), Vector2(-6, -44), Vector2(10, -44), Vector2(24, -42), Vector2(30, -34), Vector2(-30, -34)]
    MY_SPAWNS = mine
    ENEMY_SPAWNS = theirs

func start(m: Main) -> void:
    main = m
    restart()

# The rules run only on Desert Foundry, and only when search and destroy is chosen.
func map_ok() -> bool:
    return (main.map_id == "desert" or main.map_id == "yard" or main.map_id == "depot" or main.map_id == "container") and main.game_mode == "sd"

func active_now() -> bool:
    return active and map_ok()

# While a round is running, dying does not bring you back until the next round.
func blocks_respawn() -> bool:
    return true

func job_time(kind: String) -> float:
    if kind == "plant":
        return PLANT_T
    if kind == "defuse":
        return DEFUSE_T
    return 9999.0

# Planting and defusing use their own button now, so the reload button never blocks.
func wants_hold() -> bool:
    return false

func _human_defends() -> bool:
    return att == 1

func _near_bomb(p: Vector3) -> bool:
    if bomb == null or not is_instance_valid(bomb):
        return false
    return Vector2(p.x, p.z).distance_to(Vector2(bomb.global_position.x, bomb.global_position.z)) < DEFUSE_R

func site_at(p: Vector3) -> String:
    for k in SITES:
        if (SITES[k] as Rect2).has_point(Vector2(p.x, p.z)):
            return k
    return ""

func restart() -> void:
    you_wins = 0
    bots_wins = 0
    round_no = 0
    _apply_map()
    _build_markers()
    _assign_teams()
    if not map_ok():
        active = false
        main.hud.set_plant_btn(false, "PLANT")
        return
    active = true
    start_round()

func start_round() -> void:
    round_no += 1
    phase = FREEZE
    phase_t = FREEZE_T
    plant_t = 0.0
    defuse_t = 0.0
    fuse = 0.0
    planted_site = ""
    plant_busy = false
    defuse_busy = false
    _clear_bomb()
    _free_bomb()
    for b in main.bots:
        b.clear_job()
        b.set_carrier(false)
    main.hud.hide_death()
    main.player.respawn()
    _pick_carrier()
    _place_teams()
    _assign_jobs()
    _show_board()
    var role := "ATTACKER" if att == 0 else "DEFENDER"
    main.mui.popup("YOU ARE THE %s" % role)
    if carrier == main.player:
        main.mui.feed("YOU HAVE THE BOMB", Color(1, 0.4, 0.3))
    elif carrier != null:
        main.mui.feed("%s HAS THE BOMB" % (carrier as Bot).role_name, Color(1, 0.4, 0.3))

# The attackers start in the north base, where the enemy bots started. The defenders start in the south base.
func _place_teams() -> void:
    var my_zone: Array[Vector2] = ENEMY_SPAWNS if att == 0 else MY_SPAWNS
    var en_zone: Array[Vector2] = MY_SPAWNS if att == 0 else ENEMY_SPAWNS
    var ps := _pick_spawn(my_zone)
    main.player.position = Vector3(ps.x, main.ground_height(ps.x, ps.y) + 0.2, ps.y)
    main.player.velocity = Vector3.ZERO
    for i in main.bots.size():
        var b: Bot = main.bots[i]
        b.spawn(_pick_spawn(my_zone if b.team == 0 else en_zone))

# Bot 0 fights on your side, the other bots on the other side. Enemies wear the rust camo.
func _assign_teams() -> void:
    for i in main.bots.size():
        var b: Bot = main.bots[i]
        b.team = 0 if i == 0 else 1
        b.set_enemy_skin(b.team == 1)

# True while a plant or defuse has started. Movement is locked during it.
func locked_now() -> bool:
    return plant_busy or defuse_busy



# The plant or defuse button shows only when it can be used right now.
func _update_plant_ui() -> void:
    var show := false
    var text := "PLANT"
    if plant_busy:
        show = true
        text = "PLANTING %d%%" % int(plant_t / PLANT_T * 100.0)
    elif defuse_busy:
        show = true
        text = "DEFUSING %d%%" % int(defuse_t / DEFUSE_T * 100.0)
    elif phase == LIVE and carrier == main.player and not main.player.dead and site_at(main.player.global_position) != "":
        show = true
    elif phase == PLANTED and _human_defends() and not main.player.dead and _near_bomb(main.player.global_position):
        show = true
        text = "DEFUSE"
    main.hud.set_plant_btn(show, text)

# Before the plant: the attackers hold the carrier site, and the defenders spread across both sites.
func _assign_jobs() -> void:
    var order := ["A", "B"]
    order.shuffle()
    var k := 0
    for b in main.bots:
        if b == carrier:
            continue
        if b.team == att:
            _hold_job(b, carrier_site)
        else:
            _hold_job(b, order[k % 2])
            k += 1

func _hold_job(b: Bot, site: String) -> void:
    b.set_job("guard", (SITES[site] as Rect2).get_center(), site)

# One of the four players is picked at random to carry the bomb. Their side attacks.
func _pick_carrier() -> void:
    var cands: Array = [main.player]
    for b in main.bots:
        cands.append(b)
    var pick = cands[randi() % cands.size()]
    if pick == main.player:
        att = 0
    else:
        att = (pick as Bot).team
    _give_bomb(pick)

func _give_bomb(who) -> void:
    carrier = who
    carrier_site = "A" if randi() % 2 == 0 else "B"
    if who == main.player:
        main.hud.set_bomb(true)
    else:
        (who as Bot).set_carrier(true)
        var c: Vector2 = (SITES[carrier_site] as Rect2).get_center()
        (who as Bot).set_job("plant", c, carrier_site)

func _clear_bomb() -> void:
    if carrier == main.player:
        main.hud.set_bomb(false)
    elif carrier != null and is_instance_valid(carrier):
        (carrier as Bot).set_carrier(false)
        (carrier as Bot).clear_job()
    carrier = null

func _free_bomb() -> void:
    if bomb != null and is_instance_valid(bomb):
        bomb.queue_free()
    if beacon != null and is_instance_valid(beacon):
        beacon.queue_free()
    bomb = null
    beacon = null

# The spawn farthest from everyone already standing.
func _pick_spawn(list: Array[Vector2]) -> Vector2:
    var best: Vector2 = list[0]
    var bd := -1.0
    var pp := main.player.global_position
    for s in list:
        var db := s.distance_to(Vector2(pp.x, pp.z))
        for b in main.bots:
            if b.alive:
                db = minf(db, s.distance_to(Vector2(b.global_position.x, b.global_position.z)))
        if db > bd:
            bd = db
            best = s
    return best

func tick(dt: float) -> void:
    _update_plant_ui()
    match phase:
        FREEZE:
            phase_t -= dt
            main.mui.set_timer(maxf(phase_t, 0.0), 0, WIN_ROUNDS)
            if phase_t <= 0.0:
                phase = LIVE
                phase_t = LIVE_T
                main.mui.popup("GO")
        LIVE:
            phase_t -= dt
            main.mui.set_timer(maxf(phase_t, 0.0), 0, WIN_ROUNDS)
            if _alive_side(1 - att) == 0:
                _end_round(att, "DEFENDERS DOWN")
            elif main.player.dead:
                _human_down()
            elif _alive_side(att) == 0:
                _end_round(1 - att, "ATTACKERS DOWN")
            elif phase_t <= 0.0:
                _end_round(1 - att, "TIME UP, NO PLANT")
            else:
                _carrier_check()
                _plant_check(dt)
        PLANTED:
            fuse -= dt
            main.mui.set_timer(maxf(fuse, 0.0), 0, WIN_ROUNDS)
            if _alive_side(1 - att) == 0:
                _end_round(att, "DEFENDERS DOWN")
            elif main.player.dead:
                _human_down()
            elif fuse <= 0.0:
                _explode()
                _end_round(att, "BOMB EXPLODED")
            else:
                _defuse_check(dt)
        OVER:
            phase_t -= dt
            if phase_t <= 0.0:
                if you_wins >= WIN_ROUNDS or bots_wins >= WIN_ROUNDS:
                    main.end_match("YOU WIN" if you_wins >= WIN_ROUNDS else "BOTS WIN")
                else:
                    start_round()

# The carrier died before the plant: the bomb goes to a living attacker.
func _carrier_check() -> void:
    if carrier == null or carrier == main.player:
        return
    if (carrier as Bot).alive:
        return
    _clear_bomb()
    var pool: Array = []
    if att == 0 and not main.player.dead:
        pool.append(main.player)
    for b in main.bots:
        if b.team == att and b.alive:
            pool.append(b)
    if pool.is_empty():
        return
    _give_bomb(pool[randi() % pool.size()])

# Only the carrier plants, by standing in a site and holding the PLANT button. Bots plant on their own.
# Planting starts when you hold PLANT in a site. From then on it cannot be stopped: you are locked
# in place and it finishes after PLANT_T seconds, even if you let go. Dying cancels it.
func _plant_check(dt: float) -> void:
    if carrier != main.player or main.player.dead:
        plant_t = 0.0
        plant_busy = false
        return
    if not plant_busy:
        if not main.hud.plant_held:
            return
        var site := site_at(main.player.global_position)
        if site == "":
            return
        plant_busy = true
        plant_pending = site
        plant_t = 0.0
    plant_t += dt
    if plant_t >= PLANT_T:
        _plant(plant_pending)

func _plant(site: String) -> void:
    _clear_bomb()
    plant_busy = false
    planted_site = site
    fuse = FUSE_T
    phase = PLANTED
    defuse_t = 0.0
    var c := (SITES[site] as Rect2).get_center()
    var g := main.ground_height(c.x, c.y)
    _free_bomb()
    bomb = _box(Vector3(c.x, g + 0.2, c.y), Vector3(0.5, 0.35, 0.5), Color(0.85, 0.12, 0.1), false)
    beacon = _box(Vector3(c.x, g + 3.0, c.y), Vector3(0.6, 6.0, 0.6), Color(1.0, 0.2, 0.15), true)
    for b in main.bots:
        if b.team == 1 - att and b.alive:
            b.set_job("defuse", c, site)
    main.mui.feed("BOMB PLANTED AT SITE %s" % site, Color(1, 0.4, 0.3))
    main.mui.popup("BOMB PLANTED AT SITE %s" % site)
    _show_board()

# Defenders hold the DEFUSE button next to the bomb to defuse it.
# Defusing works the same way: once started it finishes after DEFUSE_T seconds, and dying cancels it.
func _defuse_check(dt: float) -> void:
    if not _human_defends() or main.player.dead:
        defuse_t = 0.0
        defuse_busy = false
        return
    if not defuse_busy:
        if not main.hud.plant_held or not _near_bomb(main.player.global_position):
            return
        defuse_busy = true
        defuse_t = 0.0
    defuse_t += dt
    if defuse_t >= DEFUSE_T:
        _defused()

func _defused() -> void:
    _end_round(1 - att, "BOMB DEFUSED")

# Called by a bot when its planting or defusing is finished.
func bot_job_done(b: Bot) -> void:
    if phase == LIVE and b.job == "plant" and b == carrier:
        _plant(carrier_site)
    elif phase == PLANTED and b.job == "defuse":
        _defused()

func _explode() -> void:
    if bomb != null and is_instance_valid(bomb):
        main._boom(bomb.global_position)
    main.player.shake(0.6)

# You are dead. With no teammate left, your side loses at once. With a teammate left, the round
# ends at once and your side wins with a chance equal to its share of the living fighters.
func _human_down() -> void:
    var mates := _alive_bots(0)
    if mates == 0:
        _end_round(1, "YOU WERE ELIMINATED")
        return
    var foes := _alive_bots(1)
    var chance := float(mates) / float(mates + foes)
    if randf() < chance:
        _end_round(0, "TEAMMATE WON IT")
    else:
        _end_round(1, "TEAMMATE WAS OVERRUN")

func _end_round(winner: int, why: String) -> void:
    if winner == 0:
        you_wins += 1
    else:
        bots_wins += 1
    phase = OVER
    phase_t = OVER_T
    plant_busy = false
    defuse_busy = false
    _clear_bomb()
    _free_bomb()
    for b in main.bots:
        b.clear_job()
    main.mui.feed(why, Color(1, 0.8, 0.3) if winner == 0 else Color(1, 0.35, 0.35))
    main.mui.popup("ROUND WON" if winner == 0 else "ROUND LOST")
    _show_board()

# Living fighters on one side (0 = your side, you included while alive).
func _alive_side(t: int) -> int:
    var n := _alive_bots(t)
    if t == 0 and not main.player.dead:
        n += 1
    return n

func _alive_bots(t: int) -> int:
    var n := 0
    for b in main.bots:
        if b.team == t and b.alive:
            n += 1
    return n

func _show_board() -> void:
    var role := "ATTACK" if att == 0 else "DEFEND"
    var extra := "    BOMB @ %s" % planted_site if phase == PLANTED else ""
    main.set_board("ROUND %d    %s    YOU %d - %d THEM%s" % [round_no, role, you_wins, bots_wins, extra])

# Site markers and the bomb live under the map root, so a map change removes them.
func _build_markers() -> void:
    if not map_ok() or main.map_root == null:
        return
    for k in SITES:
        var r: Rect2 = SITES[k]
        var c := r.get_center()
        var col := Color(1.0, 0.55, 0.1) if k == "A" else Color(0.3, 0.7, 1.0)
        _box(Vector3(c.x, main.ground_height(c.x, c.y) + 0.05, c.y), Vector3(r.size.x, 0.06, r.size.y), col, true)

func _box(pos: Vector3, sz: Vector3, col: Color, marker: bool) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = sz
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    if marker:
        m.albedo_color = Color(col.r, col.g, col.b, 0.35)
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mi.material_override = m
    mi.position = pos
    main.map_root.add_child(mi)
    return mi
