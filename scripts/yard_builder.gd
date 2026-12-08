extends Node3D
# Yard: a 64 x 48 m map built from a text grid. Each grid cell is a 2 m square.
# '#' wall, rock or crate; '.' open ground; 'u' upper room floor (3 m, reached by stairs only);
# '^' stairs; 'D' doorway; 'W' window (a 1 m sill you jump onto); 'N' attacker spawn (north);
# 'S' defender spawn (south); 'A' and 'B' bomb sites.
# The ground is one smooth height field, so slopes can be walked and bots steer over them.
# Load it with preload() and call the static helpers, or create an instance and use its lists.

const MAP_NAME := "THE YARD"
const CELL := 2.0
const ROWS := 24
const COLS := 32
const WALL_H := 4.5
const UPPER_H := 3.0
const SILL_H := 1.0
const STONE := Color(0.55, 0.52, 0.48)
const WOOD := Color(0.5, 0.36, 0.22)
const TEX := 128

var _sand: ImageTexture
var _stone: ImageTexture
var _wood: ImageTexture

const LAYOUT := [
	"################################",
	"####....NNNNN..............#####",
	"####....NNNNN#............######",
	"##.##..##...##.............#.###",
	"##.#.....####.#...............##",
	"#....................#W#####..##",
	"#..#.....##..........#.#uuu#...#",
	"#....................#.#uuu#####",
	"#....................D.#uuu#..##",
	"#....................#.#^###..##",
	"#.................#..#...A.D..##",
	"#....................###W#######",
	"#..##.#....................#...#",
	"#..#####W#..#..................#",
	"#..#uuu#.#.....................#",
	"#..#uuu^.#..............##.....#",
	"#..#uuu#.D..........#.........##",
	"#..####..#....................##",
	"##.#######........#.##.........#",
	"##................##...#...#####",
	"###....B..........#SSSSSS...####",
	"####......#.......#SSSSSS...####",
	"######.....#.....#........######",
	"################################",
]
const HEIGHTS := [
	"00000000000000000000000000000000",
	"00000000000000000000000000000000",
	"00000000000000000000000000000000",
	"00000000000000000000000000000000",
	"00000000000011111000000000000000",
	"00000000000011211000000000000000",
	"00000000000011111000000066600000",
	"00000000000000000000000066600000",
	"00000000000000022000000066600000",
	"00000000000011111110000030000000",
	"00000000000012222210000000000000",
	"00000000000012333210000000000000",
	"00000000000012222210000000000000",
	"00000000000011101110000010000000",
	"00006660000000000011012000000000",
	"00006660000000000000002100000000",
	"00006660000000000000000001200000",
	"00000000000000000000000000000000",
	"00000000000000000000000000000000",
	"00000133332100000000000000000000",
	"00000133332100000000000000000000",
	"00000133332100000000000000000000",
	"00000022220000000000000000000000",
	"00000000000000000000000000000000",
]

# ---------- grid helpers (static, so the game can call them without an instance) ----------

static func cell_height(r: int, c: int) -> float:
    if r < 0 or r >= ROWS or c < 0 or c >= COLS:
        return 0.0
    var ch: String = LAYOUT[r][c]
    if ch == "u" or ch == "^":
        return 0.0
    return float(int(HEIGHTS[r][c])) * 0.5

static func point_height(i: int, j: int) -> float:
    var total := 0.0
    var n := 0
    for r in [j - 1, j]:
        for c in [i - 1, i]:
            if r >= 0 and r < ROWS and c >= 0 and c < COLS:
                total += cell_height(r, c)
                n += 1
    return total / float(maxi(n, 1))

# Walking height at a world position, so the player and bots stand on the slopes.
static func ground(x: float, z: float) -> float:
    var fx: float = clampf((x + 32.0) / CELL, 0.0, 31.999)
    var fz: float = clampf((z + 24.0) / CELL, 0.0, 23.999)
    var i: int = int(fx)
    var j: int = int(fz)
    var tx: float = fx - float(i)
    var tz: float = fz - float(j)
    var h00: float = point_height(i, j)
    var h10: float = point_height(i + 1, j)
    var h01: float = point_height(i, j + 1)
    var h11: float = point_height(i + 1, j + 1)
    return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

static func _center(r: int, c: int) -> Vector2:
    return Vector2(float(c) * CELL - 31.0, float(r) * CELL - 23.0)

# Callout names shown on the HUD as you walk around.
static func get_callout_name(p: Vector3) -> String:
    var x: float = p.x
    var z: float = p.z
    if z < -12.0:
        return "NORTH YARD"
    if x > 8.0 and z > -18.0 and z < 0.0:
        return "EAST HOUSE"
    if x < -12.0 and z > -4.0 and z < 10.0:
        return "WEST HOUSE"
    if x < -8.0 and z > 10.0:
        return "PLATEAU"
    if z > 12.0:
        return "SOUTH YARD"
    if absf(x) < 8.0 and absf(z) < 8.0:
        return "CENTRAL HILL"
    return "THE YARD"

# ---------- lists the game reads from an instance ----------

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

# Bomb zones in world coordinates, as Rect2(min x, min z, width, depth).
func sites() -> Dictionary:
    return {
        "A": Rect2(16.0, -4.0, 6.0, 2.0),
        "B": Rect2(-19.0, 14.0, 6.0, 6.0),
    }

# ---------- building the map ----------

func _ready() -> void:
    _build()

func _build() -> void:
    _make_textures()
    _build_terrain()
    _build_walls()
    _build_upper_floors()
    _build_stairs()
    _build_boundary()
    _build_catch()

func _mat(col: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    m.roughness = 0.9
    return m

# A solid box covering cells c0..c1 (x) and r0..r1 (z), standing on base with the given height.
func _block(c0: int, c1: int, r0: int, r1: int, base: float, height: float, col: Color) -> void:
    var size := Vector3(float(c1 - c0 + 1) * CELL, height, float(r1 - r0 + 1) * CELL)
    var centre := Vector3(float(c0 + c1) * 0.5 * CELL - 31.0, base + height * 0.5, float(r0 + r1) * 0.5 * CELL - 23.0)
    var body := StaticBody3D.new()
    body.position = centre
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = _surface(col, size)
    body.add_child(mi)
    add_child(body)

# One smooth collision height field for walking, plus a coloured mesh for looks.
func _build_terrain() -> void:
    var shape := HeightMapShape3D.new()
    shape.map_width = COLS + 1
    shape.map_depth = ROWS + 1
    var data := PackedFloat32Array()
    data.resize((COLS + 1) * (ROWS + 1))
    for j in range(ROWS + 1):
        for i in range(COLS + 1):
            data[j * (COLS + 1) + i] = point_height(i, j)
    shape.map_data = data
    var body := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    cs.shape = shape
    cs.scale = Vector3(CELL, 1.0, CELL)
    body.add_child(cs)
    add_child(body)

    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in range(ROWS):
        for c in range(COLS):
            var x0: float = float(c) * CELL - 32.0
            var z0: float = float(r) * CELL - 24.0
            var x1: float = x0 + CELL
            var z1: float = z0 + CELL
            var v00 := Vector3(x0, point_height(c, r), z0)
            var v10 := Vector3(x1, point_height(c + 1, r), z0)
            var v01 := Vector3(x0, point_height(c, r + 1), z1)
            var v11 := Vector3(x1, point_height(c + 1, r + 1), z1)
            var col: Color = Color(0.86, 0.76, 0.55).lerp(Color(0.6, 0.45, 0.3), clampf(cell_height(r, c) / 3.0, 0.0, 1.0))
            st.set_color(col)
            st.set_uv(Vector2(v00.x, v00.z) * 0.25)
            st.add_vertex(v00)
            st.set_color(col)
            st.set_uv(Vector2(v11.x, v11.z) * 0.25)
            st.add_vertex(v11)
            st.set_color(col)
            st.set_uv(Vector2(v01.x, v01.z) * 0.25)
            st.add_vertex(v01)
            st.set_color(col)
            st.set_uv(Vector2(v00.x, v00.z) * 0.25)
            st.add_vertex(v00)
            st.set_color(col)
            st.set_uv(Vector2(v10.x, v10.z) * 0.25)
            st.add_vertex(v10)
            st.set_color(col)
            st.set_uv(Vector2(v11.x, v11.z) * 0.25)
            st.add_vertex(v11)
    st.generate_normals()
    var mesh := st.commit()
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    var m := StandardMaterial3D.new()
    m.albedo_texture = _sand
    m.vertex_color_use_as_albedo = true
    m.roughness = 1.0
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    add_child(mi)

# Walls and crates are solid rows of boxes. Windows get a low sill you can jump onto.
func _build_walls() -> void:
    for r in range(ROWS):
        var c := 0
        while c < COLS:
            if LAYOUT[r][c] != "#":
                c += 1
                continue
            var start := c
            var base: float = cell_height(r, c)
            while c < COLS and LAYOUT[r][c] == "#" and is_equal_approx(cell_height(r, c), base):
                c += 1
            _block(start, c - 1, r, r, base, WALL_H, STONE)
    for r in range(ROWS):
        for c in range(COLS):
            if LAYOUT[r][c] == "W":
                _block(c, c, r, r, cell_height(r, c), SILL_H, WOOD)

# Upper room floors sit 3 m up, with walls around them and a stair up from the ground.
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

# A ramp from the ground cell g up to the upper room cell u. The run is 4 m for a 3 m rise,
# which is about 37 degrees, so it stays walkable.
func _ramp(g: Vector2i, u: Vector2i) -> void:
    var gp: Vector2 = _center(g.y, g.x)
    var up: Vector2 = _center(u.y, u.x)
    var gh: float = cell_height(g.y, g.x)
    var d: Vector2 = up - gp
    var run: float = d.length()
    var rise: float = UPPER_H - gh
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
    mi.material_override = _surface(WOOD, Vector3(CELL, 0.2, length))
    body.add_child(mi)
    body.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -slope), Vector3(mid.x, (gh + UPPER_H) * 0.5 - 0.1, mid.y))
    add_child(body)

# One solid box of rock, with or without a visible mesh.
func _solid(pos: Vector3, size: Vector3, show_mesh: bool = true) -> void:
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
        mi.material_override = _surface(STONE, size)
        body.add_child(mi)
    add_child(body)

# Rock all round the grid, 8 m high, so nothing can walk, jump or look out over the edge.
func _build_boundary() -> void:
    var half_x: float = float(COLS) * CELL * 0.5
    var half_z: float = float(ROWS) * CELL * 0.5
    var th: float = 4.0
    var hh: float = 8.0
    _solid(Vector3(0.0, hh * 0.5, -half_z - th * 0.5), Vector3(half_x * 2.0 + th * 2.0, hh, th))
    _solid(Vector3(0.0, hh * 0.5, half_z + th * 0.5), Vector3(half_x * 2.0 + th * 2.0, hh, th))
    _solid(Vector3(-half_x - th * 0.5, hh * 0.5, 0.0), Vector3(th, hh, half_z * 2.0))
    _solid(Vector3(half_x + th * 0.5, hh * 0.5, 0.0), Vector3(th, hh, half_z * 2.0))

# An invisible floor far below the map, so anything that does fall stops there.
func _build_catch() -> void:
    _solid(Vector3(0.0, -6.0, 0.0), Vector3(160.0, 1.0, 120.0), false)

# ---------- textures, made in code (no image files needed) ----------

# Noise that tiles seamlessly, sampled on a torus.
func _seamless(n: FastNoiseLite, x: int, y: int) -> float:
    var u: float = float(x) / float(TEX) * TAU
    var v: float = float(y) / float(TEX) * TAU
    return n.get_noise_4d(cos(u) * 2.0, sin(u) * 2.0, cos(v) * 2.0, sin(v) * 2.0) * 0.5 + 0.5

func _make_textures() -> void:
    var n := FastNoiseLite.new()
    n.seed = 11
    n.frequency = 1.0
    _sand = _sand_tex(n)
    _stone = _brick_tex(n)
    _wood = _plank_tex(n)

# Sand with soft grain. The colour is multiplied in, so the ground can be tinted by height.
func _sand_tex(n: FastNoiseLite) -> ImageTexture:
    var img := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
    for y in range(TEX):
        for x in range(TEX):
            var k: float = 0.9 + 0.1 * _seamless(n, x, y)
            img.set_pixel(x, y, Color(k, k * 0.98, k * 0.9))
    return ImageTexture.create_from_image(img)

# Brick walls: staggered rows with darker mortar lines.
func _brick_tex(n: FastNoiseLite) -> ImageTexture:
    var img := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
    for y in range(TEX):
        var off: int = 16 * ((y / 16) % 2)
        for x in range(TEX):
            var mortar: bool = (y % 16) < 2 or ((x + off) % 32) < 2
            var k: float = 0.86 + 0.14 * _seamless(n, x, y)
            if mortar:
                k = 0.55
            img.set_pixel(x, y, Color(k, k, k))
    return ImageTexture.create_from_image(img)

# Wooden planks: vertical boards with seams and grain.
func _plank_tex(n: FastNoiseLite) -> ImageTexture:
    var img := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
    for y in range(TEX):
        for x in range(TEX):
            var k: float = 0.86 + 0.14 * _seamless(n, x, y)
            if (x % 32) < 2:
                k = 0.55
            img.set_pixel(x, y, Color(k, k, k))
    return ImageTexture.create_from_image(img)

# A material for a box or ramp: the texture, tinted by the colour, tiled about every 3 m.
func _surface(col: Color, size: Vector3) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    var tex: Texture2D = _wood if col == WOOD else _stone
    m.albedo_texture = tex
    m.uv1_scale = Vector3(maxf(size.x, size.z) / 3.0, size.y / 3.0, 1.0)
    m.roughness = 0.9
    return m
