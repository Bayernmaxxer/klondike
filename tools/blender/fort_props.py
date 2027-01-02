"""Modelle für Fort und Feldlager. Wird von make_props.py nach north_props.py ausgeführt und nutzt dieselben Helfer."""

# --- Palisade: 6 m breites Stück, Außenseite nach +z ---
p = Prop("palisade")
for i in range(20):
    x = -2.85 + i * 0.3
    top = 2.75 + 0.14 * math.sin(i * 2.7)
    p.log([x, -0.7, 0.03 * math.sin(i * 1.9)], [x, top, 0.0], 0.155, "Bark", 6, None)
    p.log([x, top, 0.0], [x, top + 0.34, 0.0], 0.155, "Wood", 6, None, 0.02)
for y in (0.8, 2.0):
    p.log([-3.0, y, -0.2], [3.0, y, -0.2], 0.08, "Wood", 6)
p.sheet([[[x, y + 0.08 * math.sin(x * 1.7), z] for x in np.linspace(-3.0, 3.0, 7)] for z, y in ((1.5, -0.25), (0.8, 0.3), (0.16, 0.55))], "Snow")
p.build()

# --- Tor: zwei Pfosten, Querbalken, offene Flügel. Durchgang 4 m ---
p = Prop("fort_gate")
for s in (-1, 1):
    p.log([s * 2.35, -0.6, 0], [s * 2.35, 4.3, 0], 0.22, "Bark", 8)
    for i in range(7):
        p.log([s * 2.35, -0.05, -0.35 - i * 0.29], [s * 2.35, 2.75, -0.35 - i * 0.29], 0.14, "Bark", 6, "Wood")
    for y in (0.6, 2.1):
        p.box([s * 2.17, y, -1.2], [0.08, 0.18, 2.1], "Wood", along=2)
p.log([-2.9, 4.05, 0], [2.9, 4.05, 0], 0.19, "Bark", 8)
p.box([0, 3.45, 0.12], [3.7, 0.62, 0.07], "Sign", along=0)
for x in (-1.6, 1.6):
    p.log([x, 3.7, 0.1], [x, 4.05, 0.05], 0.02, "Rope", 5, None)
p.sheet([[[x, 4.24 + y, z] for x in np.linspace(-2.9, 2.9, 7)] for z, y in ((0.17, -0.06), (0.0, 0.08), (-0.17, -0.06))], "Snow")
p.build()

# --- Wachturm mit Leiter ---
p = Prop("watchtower")
for x in (-1.35, 1.35):
    for z in (-1.35, 1.35):
        p.log([x * 1.15, -0.6, z * 1.15], [x, 6.6, z], 0.13, "Bark", 7)
for a, b in (((-1.5, 0.4, 1.5), (1.4, 3.6, 1.4)), ((1.5, 0.4, -1.5), (-1.4, 3.6, -1.4)), ((1.5, 0.4, 1.5), (1.4, 3.6, -1.4)), ((-1.5, 0.4, -1.5), (-1.4, 3.6, 1.4))):
    p.log(a, b, 0.07, "Wood", 6)
p.box([0, 4.1, 0], [3.3, 0.14, 3.3], "Planks", along=0)
for s in (-1, 1):
    for y in (4.45, 4.8, 5.15):
        p.box([0, y, s * 1.5], [3.1, 0.24, 0.07], "Planks", along=0)
        p.box([s * 1.5, y, 0], [0.07, 0.24, 3.1], "Planks", along=2)
for s in (-1, 1):
    turn = rot("z", -s * 0.42)
    p.box(np.array([s * 0.98, 6.95, 0]), [2.25, 0.07, 4.2], "Grey", turn, along=0)
    p.box(np.array([s * 0.98, 6.95, 0]) + turn @ np.array([0, 0.10, 0]), [2.3, 0.15, 4.25], "Snow", turn, along=0)
for x in (-0.28, 0.28):
    p.log([x, -0.2, 2.35], [x, 4.6, 1.62], 0.045, "Wood", 6)
for i in range(13):
    t = i / 13
    p.log([-0.3, 0.1 + t * 4.3, 2.3 - t * 0.66], [0.3, 0.1 + t * 4.3, 2.3 - t * 0.66], 0.025, "Wood", 5, None)
p.build()

# --- Großes Mannschaftszelt mit Ofenrohr, Öffnung nach +z ---
p = Prop("wall_tent")
hx, hz, wall, top = 1.7, 2.3, 1.15, 2.45
for s in (-1, 1):
    p.sheet([[[s * (hx - 0.03 * math.sin(k * 1.3)), y, z] for k, z in enumerate(np.linspace(-hz, hz, 7))] for y in (-0.15, wall)][::s], "Canvas")
    p.sheet([[[s * x, y - 0.05 * math.sin(math.pi * (k % 2)), z] for k, z in enumerate(np.linspace(-hz - 0.1, hz + 0.1, 7))] for x, y in ((hx + 0.18, wall - 0.12), (hx * 0.5, (wall + top) / 2 - 0.05), (0, top))][::s], "Canvas")
    p.sheet([[[s * x, y + 0.09 + 0.03 * math.sin(k * 2.0), z] for k, z in enumerate(np.linspace(-hz, hz, 7))] for x, y in ((hx * 0.95, wall + 0.07), (hx * 0.5, (wall + top) / 2 + 0.02), (0.02, top))][::s], "Snow")
    for z in (-1.9, 0, 1.9):
        p.log([s * (hx + 0.15), wall - 0.1, z], [s * (hx + 1.0), -0.05, z], 0.012, "Rope", 4, None)
        p.log([s * (hx + 1.0), -0.1, z], [s * (hx + 1.05), 0.2, z], 0.03, "Wood", 5)
for z, s in ((-hz, -1), (hz, 1)):
    wide = [[-hx, -0.15, z], [hx, -0.15, z], [hx, wall, z], [0, top, z], [-hx, wall, z]]
    if s > 0:
        for sx in (-1, 1):                                             # zurückgeschlagene Bahnen
            half = [[sx * 0.55, -0.15, z + 0.04], [sx * hx, -0.15, z], [sx * hx, wall, z], [0, top, z]]
            half = half if sx > 0 else half[::-1]
            p.face(half, [np.array([q[0], q[1]]) / TILE["Canvas"] for q in half], "Canvas")
        gap = [[-0.56, -0.15, z - 0.05], [0.56, -0.15, z - 0.05], [0, top - 0.04, z - 0.05]]
        p.face(gap, [[0, 0], [1, 0], [0.5, 1]], "Dark")
    else:
        wide.reverse()
        p.face(wide, [np.array([q[0], q[1]]) / TILE["Canvas"] for q in wide], "Canvas")
p.log([0, -0.1, hz + 0.02], [0, top + 0.1, hz + 0.02], 0.04, "Wood", 6)
p.log([0.75, 1.5, -1.1], [0.75, 3.1, -1.1], 0.06, "Metal", 7, "Metal")
p.build()

# --- Feldkanone, Rohr nach +z ---
p = Prop("field_gun")
def wheel(x):
    ring = [[x, 0.68 + 0.64 * math.cos(a), 0.64 * math.sin(a)] for a in [math.tau * k / 16 for k in range(17)]]
    curve(p, ring, [0.045] * 17, "Wood", 5)
    for k in range(10):
        a = math.tau * k / 10
        p.log([x, 0.68, 0], [x, 0.68 + 0.62 * math.cos(a), 0.62 * math.sin(a)], 0.022, "Wood", 5, None)
    p.log([x - 0.09, 0.68, 0], [x + 0.09, 0.68, 0], 0.085, "Metal", 8, "Metal")
wheel(-0.72)
wheel(0.72)
p.log([-0.72, 0.68, 0], [0.72, 0.68, 0], 0.05, "Metal", 6)
p.log([0, 0.84, -0.75], [0, 1.0, 1.15], 0.13, "Metal", 10, "Metal", 0.085)
p.log([0, 0.825, -0.9], [0, 0.84, -0.75], 0.07, "Metal", 8, "Metal", 0.13)
p.log([0, 0.985, 1.09], [0, 1.005, 1.2], 0.11, "Metal", 10, "Dark", 0.11)
for s in (-1, 1):
    p.log([s * 0.17, 0.75, 0.25], [s * 0.10, 0.08, -2.0], 0.06, "Wood", 6)
p.box([0, 0.08, -2.05], [0.34, 0.12, 0.3], "Metal")
p.build()

# --- Winterhaus aus Häuten: flache Kuppel über gebogenen Stangen ---
p = Prop("hide_house")
rows = []
levels = ((2.75, -0.35), (2.7, 0.3), (2.5, 0.95), (2.0, 1.55), (1.25, 1.95), (0.45, 2.1))
for t, (r, y) in enumerate(levels):
    rows.append([[math.sin(a) * r * (1 + 0.025 * math.sin(9 * a)), y + 0.05 * math.sin(4 * a + t), math.cos(a) * r * 0.86 * (1 + 0.025 * math.sin(9 * a))] for a in [-math.tau * k / 22 for k in range(23)]])
skin(p, rows, "Hide", True)
skin(p, [[[q[0] * 1.02, q[1] + 0.06 - (0.0 if i else 0.16 * math.sin(2.3 * k) ** 2), q[2] * 1.02] for k, q in enumerate(r)] for i, r in enumerate(rows[3:])], "Snow", True)
skin(p, [[[math.sin(a) * r, y + 0.06 * math.sin(5 * a), math.cos(a) * r * 0.88] for a in [-math.tau * k / 22 for k in range(23)]] for r, y in ((3.9, -0.3), (3.2, 0.25), (2.66, 0.6))], "Snow", True)
for k in range(6):
    a = math.tau * k / 6 + 0.3
    p.log([math.sin(a) * 2.9, 0.1, math.cos(a) * 2.5], [math.sin(a) * 1.0, 2.15, math.cos(a) * 0.9], 0.04, "Wood", 5)
p.box([0, 0.62, 2.46], [0.95, 1.45, 0.07], "Canvas", rot("x", -0.16), along=1)
for x in (-0.55, 0.55):
    p.log([x, -0.2, 2.62], [x * 0.85, 1.5, 2.3], 0.05, "Wood", 6)
p.build()

# --- Fahnenmast mit Sternenbanner ---
p = Prop("flagpole_us")
p.log([0, -0.5, 0], [0, 8.2, 0], 0.07, "Trim", 8, None, 0.045)
p.log([0, 8.2, 0], [0, 8.34, 0], 0.075, "Nugget", 8, "Nugget")
def wave(x):
    return 0.13 * math.sin(x * 3.1) * min(1.0, x)
xs = np.linspace(0.05, 2.45, 9)
for side in (1, -1):
    for i in range(13):
        y0, y1 = 8.0 - i * 0.1, 7.9 - i * 0.1
        mat = "Cloth#a3262b" if i % 2 == 0 else "White"
        first = xs if i > 6 else xs[3:]
        row = [[[x, y - 0.05 * x, wave(x) + side * 0.004] for x in first] for y in ((y1, y0) if side > 0 else (y0, y1))]
        p.sheet(row, mat)
    row = [[[x, y - 0.05 * x, wave(x) + side * 0.004] for x in xs[:4]] for y in ((7.3, 8.0) if side > 0 else (8.0, 7.3))]
    p.sheet(row, "Cloth#26345f")
p.build()

# --- Heuballen ---
p = Prop("hay")
for x, y, z, a in ((-0.5, 0.22, 0, 0.06), (0.52, 0.22, 0.05, -0.05), (0.0, 0.66, 0.0, 0.12)):
    turn = rot("y", a)
    p.box([x, y, z], [0.95, 0.44, 0.55], "Rope", turn, along=0)
p.box([0.0, 0.91, 0.0], [0.98, 0.07, 0.58], "Snow", rot("y", 0.12), along=0)
p.build()
