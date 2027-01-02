"""Modelle für den hohen Norden. Wird von make_props.py nach town_props.py ausgeführt und nutzt dieselben Helfer."""



def skin(p, rows, mat, flip=False):
    """Gewölbte Fläche. Schnee zeichnet nur die Vorderseite, `flip` dreht sie um."""
    p.sheet(rows[::-1] if flip else rows, mat)


# --- Hundeschlitten: Kufen, Ladefläche, Lehne zum Festhalten. Fährt nach +z ---
p = Prop("dog_sled")
for x in (-0.27, 0.27):
    p.box([x, 0.035, -0.25], [0.055, 0.03, 3.1], "Metal", along=2)
    p.box([x, 0.065, -0.25], [0.05, 0.035, 3.1], "Wood", along=2)
    curve(p, [[x, 0.06, 1.28], [x, 0.10, 1.45], [x, 0.22, 1.60], [x * 0.9, 0.36, 1.62], [x * 0.6, 0.44, 1.52]], [0.026] * 5, "Wood", 6)
    for z in (-0.95, -0.35, 0.3, 0.95):
        p.log([x, 0.07, z], [x * 0.93, 0.34, z], 0.022, "Wood", 6)
    p.box([x * 0.97, 0.36, 0.05], [0.04, 0.045, 2.3], "Wood", along=2)
    # Seitenstangen steigen nach hinten zur Lehne an
    p.log([x, 0.36, 1.2], [x, 0.80, -0.95], 0.017, "Wood", 6)
    p.log([x, 0.07, -0.95], [x, 0.98, -1.12], 0.024, "Wood", 6)
    for z in (-0.5, 0.0, 0.5):
        p.log([x, 0.36, z], [x, 0.36 + (1.2 - z) / 2.15 * 0.44, z], 0.012, "Wood", 5, None)
curve(p, [[-0.27, 0.98, -1.12], [-0.22, 1.05, -1.15], [0, 1.08, -1.16], [0.22, 1.05, -1.15], [0.27, 0.98, -1.12]], [0.024] * 5, "Wood", 6)
p.log([-0.27, 0.62, -1.04], [0.27, 0.62, -1.04], 0.016, "Wood", 6)
curve(p, [[-0.17, 0.44, 1.52], [0, 0.45, 1.66], [0.17, 0.44, 1.52]], [0.026] * 3, "Wood", 6)
for i in range(5):
    p.box([-0.2 + i * 0.1, 0.385, 0.05], [0.08, 0.02, 2.3], "Planks", along=2)
# Ladung unter Segeltuch, verschnürt, obenauf ein Fell
rows = []
for z, w, h in ((1.0, 0.16, 0.10), (0.88, 0.22, 0.22), (0.5, 0.25, 0.30), (0.1, 0.25, 0.36), (-0.35, 0.25, 0.40), (-0.72, 0.23, 0.34), (-0.82, 0.18, 0.12)):
    rows.append([[math.cos(a) * w * (1 + 0.04 * math.sin(a * 5 + z * 9)), 0.39 + max(0.0, math.sin(a)) ** 0.6 * h, z] for a in [math.pi * k / 8 for k in range(9)]])
p.sheet(rows, "Canvas")
for z, h in ((0.68, 0.265), (0.28, 0.335), (-0.12, 0.385), (-0.52, 0.375)):
    curve(p, [[math.cos(a) * 0.262, 0.385 + max(0.0, math.sin(a)) ** 0.6 * (h + 0.012), z] for a in [math.pi * k / 8 for k in range(9)]], [0.010] * 9, "Rope", 5)
p.box([0, 0.14, -1.5], [0.44, 0.03, 0.10], "Metal", along=0)      # Bremse
p.build()

# --- Erdhaus: Treibholz, Grassoden, Schnee. Der Eingang ist ein niedriger Gang nach +z ---
p = Prop("sod_house")
rows = []
for t, (r, y) in enumerate(((3.9, -0.45), (3.75, 0.2), (3.3, 0.9), (2.7, 1.45), (1.9, 1.85), (1.0, 2.05), (0.42, 2.12))):
    row = []
    for k in range(25):
        a = -math.tau * k / 24
        bump = 1 + 0.05 * math.sin(3 * a + 1.0) + 0.03 * math.sin(7 * a + t)
        row.append([math.sin(a) * r * bump, y + 0.05 * math.sin(5 * a + t * 2), math.cos(a) * r * 0.92 * bump - 0.9])
    rows.append(row)
skin(p, rows[:3], "Dirt", True)
skin(p, [[q if i else [q[0], q[1] - 0.25 - 0.22 * math.sin(3 * k) ** 2, q[2]] for k, q in enumerate(r)] for i, r in enumerate(rows[2:])], "Snow", True)
p.box([0, 2.14, -0.9], [0.74, 0.07, 0.74], "Glass")               # Fenster aus Darmhaut
for a in range(4):
    turn = rot("y", a * math.pi / 2)
    p.log(turn @ np.array([-0.5, 2.15, 0.42]) + [0, 0, -0.9], turn @ np.array([0.5, 2.15, 0.42]) + [0, 0, -0.9], 0.06, "Driftwood", 6)
# Gang: Stämme, darüber Soden und Schnee
for sign in (-1, 1):
    for i in range(4):
        p.log([sign * 0.66, 0.13 + i * 0.26, 2.0], [sign * 0.66, 0.13 + i * 0.26, 4.35], 0.13, "Driftwood", 6)
skin(p, [[[x, 1.10 + 0.42 * math.cos(x / 1.25 * 1.45), z] if abs(x) < 1.2 else [x * 1.12, 0.0, z] for x in (-1.25, -0.9, -0.45, 0, 0.45, 0.9, 1.25)] for z in (1.9, 2.8, 3.7, 4.3)], "Snow")
for z in (4.30,):
    for x in (-0.62, 0.62):
        p.log([x, -0.1, z + 0.1], [x, 1.28, z + 0.06], 0.11, "Driftwood", 7)
    p.log([-0.95, 1.33, z + 0.08], [0.98, 1.36, z + 0.08], 0.12, "Driftwood", 7)
p.box([0, 0.56, 4.18], [1.1, 1.2, 0.08], "Hide", along=1)         # Fellvorhang
for x, y, z, a in ((-2.9, 0.0, 1.5, 0.5), (2.8, 0.0, 1.3, -0.4), (3.3, 0.0, -2.6, -0.3)):
    p.log([x, y, z], [x + math.sin(a) * 0.5, y + 1.9, z - 0.3], 0.06, "Driftwood", 6, end_radius=0.035)
p.build()

# --- Treibholzstapel ---
p = Prop("driftwood")
for i, (x, y, z, a, length, r) in enumerate(((-0.5, 0.16, 0, 0.1, 4.2, 0.17), (0.1, 0.14, 0.2, -0.12, 3.6, 0.15), (0.6, 0.18, -0.1, 0.2, 4.6, 0.19), (-0.15, 0.43, 0.1, -0.05, 3.4, 0.14),
                                             (0.35, 0.45, -0.2, 0.32, 3.9, 0.13), (1.1, 0.10, 0.4, 0.6, 2.6, 0.10), (-1.1, 0.10, -0.3, -0.5, 2.4, 0.09))):
    d = np.array([math.sin(a), 0.02, math.cos(a)]) * length / 2
    c = np.array([x, y, z])
    p.log(c - d, c + d, r, "Driftwood", 7, "Driftwood", r * 0.6)
for x, z, a in ((-0.9, -2.0, 0.4), (-0.3, -1.9, -0.5), (0.9, 2.1, 0.9)):   # Wurzeln
    p.log([x, 0.16, z], [x + math.sin(a) * 0.6, 0.55, z - 0.25], 0.06, "Driftwood", 5, end_radius=0.02)
p.build()

# --- Haus der Walfänger: lange Bretterbaracke ---
p = Prop("station")
hx, hz, top = 6.2, 3.6, 3.0
base(p, hx, hz)
p.box([0, top / 2, hz], [hx * 2, top, 0.12], "Paint", along=0)
p.box([0, top / 2, -hz], [hx * 2, top, 0.12], "Paint", along=0)
for sign in (-1, 1):
    p.box([sign * hx, top / 2, 0], [0.12, top, hz * 2], "Paint", along=2)
    for z in (-hz, hz):
        p.box([sign * hx, top / 2, z], [0.2, top, 0.2], "Trim", along=1)
    # Giebel an den Schmalseiten
    pts = [[sign * hx, top, -hz], [sign * hx, top, hz], [sign * hx, top + 1.9, 0]]
    if sign > 0:
        pts = [pts[1], pts[0], pts[2]]
    p.face(pts, [np.array([q[2], q[1]]) / TILE["Paint"] for q in pts], "Paint")
    opening(p, "x+" if sign > 0 else "x-", 0.0, 0.9, 1.0, 1.95, hx + 0.06, "window")
opening(p, "z+", 0.0, 1.05, 0.06, 2.1, hz + 0.06, "door")
for x in (-4.4, -2.3, 2.3, 4.4):
    opening(p, "z+", x, 0.95, 1.0, 1.95, hz + 0.06, "window")
# Dach quer: First in x-Richtung
slope = math.atan2(1.9, hz)
length = (hz + 0.45) / math.cos(slope)
for sign in (-1, 1):
    turn = rot("x", sign * slope)
    mid = np.array([0, top - math.tan(slope) * 0.45 + math.tan(slope) * (hz + 0.45) / 2, sign * (hz + 0.45) / 2])
    p.box(mid, [hx * 2 + 0.8, 0.08, length], "Grey", turn, along=2)
    p.box(mid + turn @ np.array([0, 0.12, 0]), [hx * 2 + 0.9, 0.16, length + 0.05], "Snow", turn, along=0)
for x in (-3.6, 3.2):
    p.log([x, top, -1.0], [x, top + 3.1, -1.0], 0.11, "Metal", 8, "Metal")
p.box([0, 0.02, hz + 0.75], [2.2, 0.12, 1.3], "Grey", along=2)
# Schnee an den Wänden gegen den Wind
for z, s in ((-hz - 0.1, -1),):
    p.sheet([[[x, y, z + s * w] for x in np.linspace(-hx - 0.4, hx + 0.4, 9)[::1]] for y, w in ((-0.4, 2.2), (0.35, 1.3), (1.0, 0.5), (1.3, 0.0))], "Snow")
p.build()

# --- Walfangschiff: Dampfbark, im Eis überwintert. Bug nach +z, Eis bei y = 0 ---
p = Prop("whaler")
DECKW = 2.75
frames = [(-17.0, 2.0, 3.45), (-15.0, 3.0, 3.2), (-10.0, 3.7, 2.9), (-3.0, 4.0, 2.75), (4.0, 3.95, 2.8), (8.7, 3.5, 2.97), (10.4, 3.22, 3.07), (14.0, 2.1, 3.4), (16.5, 0.9, 3.75), (17.8, 0.06, 4.0)]
levels = ((-0.6, 0.80), (0.5, 0.93), (1.6, 1.0), (None, 1.0))
for sign in (-1, 1):
    rows = []
    for y, k in levels:
        rows.append([[sign * w * k * (1.0 if y is None or z < 12 else 0.82 + 0.18 * max(y, 0) / 3.4), h if y is None else y, z] for z, w, h in frames])
    skin(p, rows, "Hull")
    p.sheet([[[sign * (w + 0.05), h + o, z] for z, w, h in frames] for o in (0.02, 0.16)], "White", False, True)
    for a, c in zip(frames[:-1], frames[1:]):
        if sign > 0 and a[0] == 8.7:
            continue                                                  # Gangway
        p.sheet([[[sign * (w - o), h + y, z] for z, w, h in (a, c)] for y, o in ((0.0, 0.0), (0.75, 0.0), (0.75, 0.09), (0.0, 0.09))], "Hull", False, True)
        p.sheet([[[sign * (w + 0.07 - o), h + 0.76 + y, z] for z, w, h in (a, c)] for y, o in ((-0.1, 0.0), (0.0, 0.0), (0.0, 0.2))], "Trim", False, True)
    # Schneewall gegen die Kälte rund um den Rumpf, auf der Seite der Gangway schmaler
    wide = 0.45 if sign > 0 else 1.0
    skin(p, [[[sign * (w * 0.95 + o * wide * min(1.0, w / 2.0)), y * min(1.0, 0.1 + w / 2.6) + 0.10 * math.sin(z * 1.3 + o), z] for z, w, h in frames] for y, o in ((-0.1, 3.0), (0.6, 2.0), (1.25, 0.9), (1.55, 0.0))], "Snow", sign > 0)
p.sheet([[[-2.0, y, -17.0], [2.0, y, -17.0]] for y in (-0.6, 4.2)], "Hull", False, True)
for (za, wa, ha), (zb, wb, hb) in zip(frames[:-1], frames[1:]):
    p.sheet([[[-wa, ha, za], [wa, ha, za]], [[-wb, hb, zb], [wb, hb, zb]]][::-1], "Grey", False, True)
# Winterdach: Bretterhaus über dem Mitteldeck, Dach mit Schnee
for sign in (-1, 1):
    p.box([sign * 3.0, DECKW + 1.05, -2.0], [0.1, 2.1, 17.0], "Grey", along=2)
    for z in (-7.5, 4.5):
        p.box([sign * 3.06, DECKW + 1.2, z], [0.05, 0.55, 0.6], "Glass", along=1)
for z, flip in ((-10.5, True), (6.5, False)):
    q = [[-3.0, DECKW, z], [3.0, DECKW, z], [3.0, DECKW + 2.1, z], [0, DECKW + 3.0, z], [-3.0, DECKW + 2.1, z]]
    q = q[::-1] if flip else q
    p.face(q, [np.array([a[0], a[1]]) / TILE["Grey"] for a in q], "Grey")
p.box([0, DECKW + 0.98, 6.54], [0.95, 1.95, 0.08], "Planks", along=1)
slope = math.atan2(0.9, 3.0)
for sign in (-1, 1):
    turn = rot("z", -sign * slope)
    mid = np.array([sign * 1.6, DECKW + 2.58, -2.0])
    p.box(mid, [3.5, 0.08, 17.4], "Grey", turn, along=0)
    p.box(mid + turn @ np.array([0, 0.11, 0]), [3.5, 0.15, 17.5], "Snow", turn, along=2)
# Achterdeck mit Steuerrad und Oberlicht
p.box([0, 3.55, -13.4], [2.2, 0.75, 2.2], "White", along=0)
p.box([0, 3.97, -13.4], [2.4, 0.1, 2.4], "Snow", along=0)
ring = [[0.5 * math.cos(a), 4.25 + 0.5 * math.sin(a), -15.4] for a in np.linspace(0, math.tau, 15)]
curve(p, ring, [0.03] * 15, "Wood", 5)
for i in range(4):
    a = i * math.pi / 4
    p.log([0.66 * math.cos(a), 4.25 + 0.66 * math.sin(a), -15.4], [-0.66 * math.cos(a), 4.25 - 0.66 * math.sin(a), -15.4], 0.02, "Wood", 5)
# Schornstein der Hilfsmaschine
p.log([0, DECKW + 2.3, -7.4], [0, 8.6, -7.6], 0.42, "Char", 12, "Char")
# Masten, Rahen, Wanten
for z, high, yards in ((9.0, 21.0, (9.5, 13.2, 16.6)), (-3.0, 22.5, (10.0, 14.0, 17.6)), (-12.2, 18.0, ())):
    p.log([0, 2.6, z], [0, high * 0.62, z - 0.15], 0.24, "Wood", 9, end_radius=0.18)
    p.log([0, high * 0.58, z - 0.05], [0, high, z - 0.3], 0.13, "Wood", 7, end_radius=0.06)
    for i, y in enumerate(yards):
        half = 5.6 - i * 1.15
        for s in (-1, 1):
            p.log([0, y, z + 0.28], [s * half, y + 0.04, z + 0.28], 0.11, "Wood", 6, end_radius=0.05)
        p.box([0, y + 0.13, z + 0.28], [half * 1.7, 0.16, 0.18], "Canvas", along=0)   # festgemachtes Segel
        p.box([0, y + 0.235, z + 0.28], [half * 1.6, 0.05, 0.15], "Snow", along=0)
    for s in (-1, 1):
        w = np.interp(z, [f[0] for f in frames], [f[1] for f in frames])
        for o in (-1.1, -0.3, 0.5):
            p.log([s * w, 3.5, z + o - 0.4], [0, high * 0.60, z], 0.022, "Tar", 4, None)
        for i in range(1, 11):
            t = i / 13
            a = np.array([s * w, 3.5, z - 1.5]) * (1 - t) + np.array([0, high * 0.60, z]) * t
            c = np.array([s * w, 3.5, z + 0.1]) * (1 - t) + np.array([0, high * 0.60, z]) * t
            p.log(a, c, 0.012, "Tar", 3, None)
        p.log([s * w, 3.5, z - 1.9], [0, high * 0.93, z - 0.25], 0.016, "Tar", 4, None)
if True:
    p.log([0, 3.9, 16.2], [0, 6.0, 23.5], 0.16, "Wood", 7, end_radius=0.07)          # Bugspriet
    for a, c in (([0, 5.95, 23.3], [0, 12.9, 8.9]), ([0, 5.2, 20.8], [0, 12.4, 8.9]), ([0, 5.95, 23.3], [0, 19.6, 8.8]), ([0, 12.9, 8.9], [0, 9.0, -3.0]), ([0, 20.5, 8.7], [0, 13.7, -3.1]),
                 ([0, 13.8, -3.1], [0, 7.5, -12.2]), ([0, 21.8, -3.3], [0, 11.0, -12.3]), ([0, 6.5, -12.6], [0, 6.0, -19.5])):
        p.log(a, c, 0.018, "Tar", 4, None)
p.log([0, 6.0, -12.3], [0, 6.0, -19.6], 0.10, "Wood", 6, end_radius=0.06)             # Besanbaum
p.log([0, 18.9, -3.45], [0, 20.0, -3.45], 0.52, "Hull", 10, "Hull")                   # Ausguck (Krähennest)
# Walboote in den Davits
for s in (-1, 1):
    for zc in (-1.0, ):
        rows = []
        for y, k in ((3.35, 0.15), (3.6, 0.62), (4.0, 0.9), (4.25, 1.0)):
            rows.append([[s * 4.75 + o * k * 0.85 * max(0.03, 1 - abs(t) ** 2.4), y + 0.30 * abs(t) ** 3, zc + t * 4.1] for t in np.linspace(-1, 1, 9) for o in (1,)])
        skin(p, rows, "White")
        rows = [[[2 * s * 4.75 - q[0], q[1], q[2]] for q in r] for r in rows]
        skin(p, rows, "White")
        skin(p, [[[s * 4.75 + o * 0.8 * max(0.03, 1 - abs(t) ** 2.4), 4.3 + 0.14 * (1 - abs(o)) + 0.30 * abs(t) ** 3, zc + t * 4.0] for t in np.linspace(-1, 1, 9)] for o in (-1, 0, 1)], "Snow")
        for z in (zc - 2.6, zc + 2.6):
            curve(p, [[s * 3.9, 3.4, z], [s * 3.95, 5.2, z], [s * 4.3, 5.75, z], [s * 4.8, 5.8, z]], [0.06] * 4, "Metal", 6)
            p.log([s * 4.75, 5.8, z], [s * 4.75, 4.4, z], 0.015, "Rope", 4, None)
# Rampe aus Schnee und Brettern hinauf aufs Vorschiff
for i in range(13):
    t = i / 12
    p.box([5.9 - 2.9 * 0.0, 0.10 + 3.0 * t, 1.6 + 7.4 * t], [1.35, 0.07, 0.56], "Planks", rot("x", -math.atan2(3.0, 7.4)), along=0)
for x in (5.25, 6.55):
    p.log([x, 0.05, 1.3], [x, 3.10, 9.1], 0.08, "Wood", 6)
    p.log([x, 1.0, 1.4], [x, 4.0, 9.1], 0.035, "Rope", 5)
    for t in (0, 0.33, 0.66, 1.0):
        p.log([x, 0.05 + 3.05 * t, 1.3 + 7.8 * t], [x, 1.05 + 3.0 * t, 1.3 + 7.8 * t], 0.035, "Wood", 5)
p.box([4.9, 3.0, 9.78], [3.4, 0.10, 1.4], "Planks", along=0)
for x, z in ((6.5, 10.35), (6.5, 9.2), (4.9, 10.35)):
    p.log([x, 0.0, z], [x, 2.95, z], 0.09, "Wood", 6)
p.build()

# --- Umiaq, das große Fellboot, umgedreht auf einem Gestell ---
p = Prop("umiaq")
for z in (-2.2, 2.2):
    for x in (-0.95, 0.95):
        p.log([x * 1.15, 0, z], [x * 0.85, 1.5, z], 0.055, "Driftwood", 6)
    p.log([-1.15, 1.45, z], [1.15, 1.45, z], 0.05, "Driftwood", 6)
rows = []
for o, y in ((-1.0, 0.0), (-0.86, 0.5), (-0.45, 0.72), (0, 0.76), (0.45, 0.72), (0.86, 0.5), (1.0, 0.0)):
    rows.append([[o * 0.92 * max(0.12, (1 - abs(t) ** 3)), 1.5 + y * (1 - 0.35 * abs(t) ** 4), t * 4.1] for t in np.linspace(-1, 1, 13)])
skin(p, rows, "Hide")
skin(p, [[[q[0] * 0.55, q[1] + 0.05, q[2] * 0.96] for q in r] for r in rows[2:5]], "Snow")
for s in (-1, 1):
    curve(p, [[s * 0.92 * max(0.12, (1 - abs(t) ** 3)), 1.48, t * 4.15] for t in np.linspace(-1, 1, 13)], [0.035] * 13, "Driftwood", 5)
p.build()
