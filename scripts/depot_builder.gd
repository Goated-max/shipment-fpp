extends Node3D
# Freight Depot: an 80 x 100 m map built from a text grid. Each grid cell is a 2 m square.
# '#' solid wall, container or rock; '.' open ground; 'u' upper room floor (3 m, stair only);
# '^' stair; 'D' doorway; 'N' attacker spawn (north); 'S' defender spawn (south); 'A' and 'B' bomb sites.
# The ground is flat. Plain colours only, no textures for now.

const MAP_NAME := "FREIGHT DEPOT"
const CELL := 2.0
const ROWS := 50
const COLS := 40
const WALL_H := 4.5
const UPPER_H := 3.0
const STONE := Color(0.55, 0.52, 0.48)
const WOOD := Color(0.5, 0.36, 0.22)
const GROUND := Color(0.82, 0.74, 0.58)

const LAYOUT := [
	"########################################",
	"#############..............#############",
	"#############...NNNNNNNN...#############",
	"#############...NNNNNNNN...#############",
	"#############..............#############",
	"#############..............#############",
	"#################......#################",
	"#############...#......###########.....#",
	"#############...#......###########.....#",
	"#############...#......###########.....#",
	"#############...#......###########.....#",
	"#############...#......#...............#",
	"#############...#......#...............#",
	"#......................................#",
	"#......................................#",
	"#############...#......############....#",
	"####uuuuu#..#...#......############....#",
	"####uuuuu#..#...#..##..###uuuuuuu##....#",
	"##.#uuuuu#..D...#..##..###uuuuuuu##....#",
	"##.###^###..#...#......###uuuuuuu##....#",
	"##..........#...#......###uuuuuuu##....#",
	"#############...#......######^#####....#",
	"#......................##.........D....#",
	"#......................##.........#....#",
	"#############...#......############....#",
	"#############...#......................#",
	"#############...#......................#",
	"#...............#......#######.####....#",
	"#...............#......##.........#....#",
	"#......................##.........#....#",
	"#......................##......##.#....#",
	"####.########...#......##..A...##......#",
	"#...........#...#.##..............#....#",
	"#...........#...#.##...##.........#....#",
	"#...........#...#......##.........#....#",
	"#...........D...#......##.........#....#",
	"#.....B.....#...#......############....#",
	"#...........#...#......#...............#",
	"#...........#...#......................#",
	"#...........#...#......................#",
	"########D####...#......#...............#",
	"#...............#......#...............#",
	"#......................................#",
	"#......................................#",
	"#############..............#############",
	"#############....SSSSSS....#############",
	"#############....SSSSSS....#############",
	"########################################",
	"########################################",
	"########################################",
]

# ---------- grid helpers (static, so the game can call them without an instance) ----------

static func _center(r: int, c: int) -> Vector2:
    return Vector2(float(c) * CELL + 1.0 - float(COLS), float(r) * CELL + 1.0 - float(ROWS))

# Callout names shown on the HUD as you walk around.
static func get_callout_name(p: Vector3) -> String:
    var x: float = p.x
    var z: float = p.z
    if z < -36.0:
        return "NORTH BAY"
    if z > 36.0:
        return "SOUTH BAY"
    if x > 8.0 and z > 2.0 and z < 22.0:
        return "EAST COURT"
    if x < -14.0 and z > 14.0:
        return "SOUTH-WEST YARD"
    if x > 8.0 and z > -20.0 and z < 0.0:
        return "EAST HOUSE"
    if x < -14.0 and z > -20.0 and z < -6.0:
        return "WEST HOUSE"
    if x < -6.0 and x > -14.0:
        return "WEST LANE"
    if x > 28.0:
        return "EAST LANE"
    return "MAIN STREET"

# ---------- lists and zones the game reads from an instance ----------

func _cells_with(ch: String) -> Array[Vector2]:
    var out: Array[Vector2] = []
    for r in range(ROWS):
        for c in range(COLS):
            if LAYOUT[r][c] == ch:
                out.append(_center(r, c))
    return out

func my_spawns() -> Array[Vector2]:
    return _cells_with("S")

func enemy_spawns() -> Array[Vector2]:
    return _cells_with("N")

func spawn_list() -> Array[Vector2]:
    var out: Array[Vector2] = []
    out.append_array(_cells_with("N"))
    out.append_array(_cells_with("S"))
    return out

# Bot patrol points: a spread of open ground cells (not in upper rooms).
func patrol_list() -> Array[Vector2]:
    var out: Array[Vector2] = []
    for r in range(ROWS):
        for c in range(COLS):
            if LAYOUT[r][c] == "." and (r * 7 + c * 3) % 4 == 0:
                out.append(_center(r, c))
    return out

# Bomb zones in world coordinates: a 6 m square around each site cell.
func sites() -> Dictionary:
    var out := {}
    for ch in ["A", "B"]:
        var cells: Array[Vector2] = _cells_with(ch)
        if cells.size() > 0:
            var cc: Vector2 = cells[0]
            out[ch] = Rect2(cc.x - 3.0, cc.y - 3.0, 6.0, 6.0)
    return out

# ---------- building the map ----------

func _ready() -> void:
    _build()

func _build() -> void:
    _build_floor()
    _build_walls()
    _build_upper_floors()
    _build_stairs()
    _build_catch()

func _mat(col: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    m.roughness = 0.9
    return m

# One solid box, with or without a visible mesh.
func _solid(pos: Vector3, size: Vector3, col: Color, show_mesh: bool = true) -> void:
    var body := StaticBody3D.new()
    body.position = pos
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(cs)
    if show_mesh:
        var mi := MeshInstance3D.new()
        var bm := BoxMesh.new()
        bm.size = size
        mi.mesh = bm
        mi.material_override = _mat(col)
        body.add_child(mi)
    add_child(body)

# A solid box covering cells c0..c1 (x) and r0..r1 (z), standing on base with the given height.
func _block(c0: int, c1: int, r0: int, r1: int, base: float, height: float, col: Color) -> void:
    var size := Vector3(float(c1 - c0 + 1) * CELL, height, float(r1 - r0 + 1) * CELL)
    var centre := Vector3(float(c0 + c1 + 1) - float(COLS), base + height * 0.5, float(r0 + r1 + 1) - float(ROWS))
    _solid(centre, size, col)

# The flat ground across the whole grid.
func _build_floor() -> void:
    _solid(Vector3(0.0, -0.5, 0.0), Vector3(float(COLS) * CELL, 1.0, float(ROWS) * CELL), GROUND)

# Walls and containers: runs of '#' become solid boxes.
func _build_walls() -> void:
    for r in range(ROWS):
        var c := 0
        while c < COLS:
            if LAYOUT[r][c] != "#":
                c += 1
                continue
            var start := c
            while c < COLS and LAYOUT[r][c] == "#":
                c += 1
            _block(start, c - 1, r, r, 0.0, WALL_H, STONE)

# Upper room floors sit 3 m up, enclosed by walls, reached only by a stair.
func _build_upper_floors() -> void:
    for r in range(ROWS):
        var c := 0
        while c < COLS:
            if LAYOUT[r][c] != "u":
                c += 1
                continue
            var start := c
            while c < COLS and LAYOUT[r][c] == "u":
                c += 1
            _block(start, c - 1, r, r, UPPER_H - 0.3, 0.3, WOOD)

func _build_stairs() -> void:
    var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    for r in range(ROWS):
        for c in range(COLS):
            if LAYOUT[r][c] != "^":
                continue
            var g := Vector2i(-1, -1)
            var u := Vector2i(-1, -1)
            for dv in dirs:
                var nr: int = r + dv.y
                var nc: int = c + dv.x
                if nr < 0 or nr >= ROWS or nc < 0 or nc >= COLS:
                    continue
                var ch: String = LAYOUT[nr][nc]
                if ch == "u":
                    u = Vector2i(nc, nr)
                elif ch != "#" and ch != "^":
                    g = Vector2i(nc, nr)
            if g.x >= 0 and u.x >= 0:
                _ramp(g, u)

# A ramp from the ground cell g up to the upper room cell u: a 4 m run for a 3 m rise, about 37 degrees.
func _ramp(g: Vector2i, u: Vector2i) -> void:
    var gp: Vector2 = _center(g.y, g.x)
    var up: Vector2 = _center(u.y, u.x)
    var d: Vector2 = up - gp
    var run: float = d.length()
    var rise: float = UPPER_H
    var slope: float = atan2(rise, run)
    var length: float = sqrt(run * run + rise * rise)
    var mid: Vector2 = (gp + up) * 0.5
    var yaw: float = atan2(d.x, d.y)
    var body := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(CELL, 0.2, length)
    cs.shape = bs
    body.add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(CELL, 0.2, length)
    mi.mesh = bm
    mi.material_override = _mat(WOOD)
    body.add_child(mi)
    body.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -slope), Vector3(mid.x, UPPER_H * 0.5 - 0.1, mid.y))
    add_child(body)

# An invisible floor far below the map, so anything that does fall stops there.
func _build_catch() -> void:
    _solid(Vector3(0.0, -6.0, 0.0), Vector3(160.0, 1.0, 160.0), GROUND, false)
