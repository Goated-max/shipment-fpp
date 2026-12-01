extends Node
# Search and destroy (offline practice, Desert Foundry only).
# You are the attacker and the bots are the defenders.
# Round: 10 s freeze, then 120 s to plant. Plant by holding RLD inside a site for 3 s.
# The bomb goes off 40 s after the plant, which wins the round for you.
# Your death, or time running out before a plant, wins the round for the bots.
# First to 4 round wins takes the match. Defusing comes in the next step.

const WIN_ROUNDS := 4
const FREEZE_T := 10.0
const LIVE_T := 120.0
const PLANT_T := 3.0
const FUSE_T := 40.0
const OVER_T := 4.0

enum { FREEZE, LIVE, PLANTED, OVER }

var main: Main
var active := false
var phase: int = FREEZE
var phase_t := 0.0
var round_no := 0
var you_wins := 0
var bots_wins := 0
var plant_t := 0.0
var fuse := 0.0
var plant_site := ""
var bomb: MeshInstance3D

# Site zones on the ground as Rect2(min x, min z, width, depth).
var SITES := {
    "A": Rect2(27.0, -17.5, 5.0, 4.5),    # inside the slag shed
    "B": Rect2(-3.0, 20.0, 6.0, 5.0),     # south cross, between the containers
}

func start(m: Main) -> void:
    main = m
    restart()

# The rules run only on Desert Foundry, and only when search and destroy is chosen.
func map_ok() -> bool:
    return main.map_id == "desert" and main.game_mode == "sd"

func active_now() -> bool:
    return active and map_ok()

# While a round is running, dying does not bring you back until the next round.
func blocks_respawn() -> bool:
    return true

# True when holding RLD should plant, so the reload button is not used for it.
func wants_hold() -> bool:
    return phase == LIVE and not main.player.dead and site_at(main.player.global_position) != ""

func site_at(p: Vector3) -> String:
    for k in SITES:
        if (SITES[k] as Rect2).has_point(Vector2(p.x, p.z)):
            return k
    return ""

func restart() -> void:
    you_wins = 0
    bots_wins = 0
    round_no = 0
    _build_markers()
    if not map_ok():
        active = false
        return
    active = true
    start_round()

func start_round() -> void:
    round_no += 1
    phase = FREEZE
    phase_t = FREEZE_T
    plant_t = 0.0
    fuse = 0.0
    plant_site = ""
    if bomb != null and is_instance_valid(bomb):
        bomb.queue_free()
    bomb = null
    main.hud.hide_death()
    main.player.respawn()
    for b in main.bots:
        b.spawn(main.spawn_point(b))
    _show_board()
    main.mui.popup("ROUND %d" % round_no)

func tick(dt: float) -> void:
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
            if _bots_alive() == 0:
                _end_round(true, "ALL BOTS DOWN")
            elif main.player.dead:
                _end_round(false, "YOU WERE ELIMINATED")
            elif phase_t <= 0.0:
                _end_round(false, "TIME UP, NO PLANT")
            else:
                _plant_check(dt)
        PLANTED:
            fuse -= dt
            main.mui.set_timer(maxf(fuse, 0.0), 0, WIN_ROUNDS)
            if fuse <= 0.0:
                _explode()
                _end_round(true, "BOMB EXPLODED")
        OVER:
            phase_t -= dt
            if phase_t <= 0.0:
                if you_wins >= WIN_ROUNDS or bots_wins >= WIN_ROUNDS:
                    main.end_match("YOU WIN" if you_wins >= WIN_ROUNDS else "BOTS WIN")
                else:
                    start_round()

func _plant_check(dt: float) -> void:
    var site := site_at(main.player.global_position)
    if site == "" or not main.hud.reload_held or main.player.dead:
        plant_t = 0.0
        return
    plant_t += dt
    main.mui.popup("PLANTING %s  %d%%" % [site, int(plant_t / PLANT_T * 100.0)])
    if plant_t >= PLANT_T:
        _plant(site)

func _plant(site: String) -> void:
    plant_site = site
    fuse = FUSE_T
    phase = PLANTED
    var c := (SITES[site] as Rect2).get_center()
    bomb = _box(Vector3(c.x, main.ground_height(c.x, c.y) + 0.2, c.y), Vector3(0.5, 0.35, 0.5), Color(0.85, 0.12, 0.1), false)
    main.mui.feed("BOMB PLANTED AT %s" % site, Color(1, 0.4, 0.3))
    main.mui.popup("BOMB PLANTED")

func _explode() -> void:
    if bomb != null and is_instance_valid(bomb):
        main._boom(bomb.global_position)
    main.player.shake(0.6)

func _end_round(you_won: bool, why: String) -> void:
    if you_won:
        you_wins += 1
    else:
        bots_wins += 1
    phase = OVER
    phase_t = OVER_T
    main.mui.feed(why, Color(1, 0.8, 0.3) if you_won else Color(1, 0.35, 0.35))
    main.mui.popup("ROUND WON" if you_won else "ROUND LOST")
    _show_board()

func _bots_alive() -> int:
    var n := 0
    for b in main.bots:
        if b.alive:
            n += 1
    return n

func _show_board() -> void:
    main.set_board("ROUND %d    YOU %d  -  %d BOTS" % [round_no, you_wins, bots_wins])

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
