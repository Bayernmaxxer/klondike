"""Gebäude und Straßendinge für Dawson City. Wird von make_props.py ausgeführt und nutzt dessen Helfer.

Die Vorderseite zeigt nach +z, der Boden liegt bei y = 0.
"""


def plank_box(p, half_x, half_z, height, front="Paint", side="Grey", holes=()):
    """Bretterwände aus waagerechten Schalbrettern, vorn auf Wunsch gestrichen."""
    p.box([0, height / 2, half_z], [half_x * 2, height, 0.12], front, along=0)
    p.box([0, height / 2, -half_z], [half_x * 2, height, 0.12], side, along=0)
    for sign in (-1, 1):
        p.box([sign * half_x, height / 2, 0], [0.12, height, half_z * 2], side, along=2)
        for z in (-half_z, half_z):
            p.box([sign * half_x, height / 2, z], [0.2, height, 0.2], "Trim", along=1)


def base(p, half_x, half_z):
    p.box([0, -0.35, 0], [half_x * 2 - 0.1, 0.9, half_z * 2 - 0.1], "Planks", along=1, faces="xXzZ")


def walkway(p, half_x, z0, z1, y=0.24):
    p.box([0, y - 0.03, (z0 + z1) / 2], [half_x * 2, 0.07, z1 - z0], "Grey", along=2)
    p.box([0, y - 0.35, z1 - 0.06], [half_x * 2, 0.62, 0.08], "Planks", along=0)
    p.box([0, y - 0.14, z1 + 0.2], [min(2.2, half_x * 1.6), 0.06, 0.42], "Wood", along=0)


def awning(p, half_x, z0, z1, y, posts=3):
    turn = rot("x", math.atan2(0.3, z1 - z0))
    p.box([0, y, (z0 + z1) / 2], [half_x * 2, 0.05, (z1 - z0) * 1.04], "Grey", turn, along=2)
    p.sheet([[[x / 5 * (half_x + 0.03), y + 0.11 + 0.04 * math.sin(x * 1.9 + t) + (0.5 - t / 3) * 0.31, (z0 + z1) / 2 + (t / 3 - 0.5) * (z1 - z0 + 0.1)]
              for x in range(-5, 6)] for t in range(4)], "Snow")
    for i in range(posts):
        x = -half_x + 0.12 + i * (2 * half_x - 0.24) / (posts - 1)
        p.box([x, (y - 0.12) / 2, z1 - 0.12], [0.11, y - 0.12, 0.11], "Trim", along=1)
    p.box([0, y - 0.2, z1 - 0.12], [half_x * 2, 0.14, 0.09], "Trim", along=0)


def cornice(p, half_x, y, z):
    p.box([0, y, z + 0.08], [half_x * 2 + 0.3, 0.16, 0.34], "Trim", along=0)
    p.box([0, y - 0.18, z + 0.06], [half_x * 2 + 0.12, 0.1, 0.2], "Trim", along=0)
    p.sheet([[[x / 4 * (half_x + 0.16), y + 0.08 + (0.09 if t in (1, 2) else 0.0), z - 0.09 + t * 0.12] for x in range(-4, 5)] for t in range(4)], "Snow")


def shop_front(name, half_x, half_z, eave, front_top, windows, door, upper=(), porch=2.0, awning_at=2.75, balcony=False):
    """Haus mit hoher Blendfassade, wie sie Goldgräberstädte prägte."""
    p = Prop(name)
    base(p, half_x, half_z)
    plank_box(p, half_x, half_z, eave)
    rise = half_x * 0.55
    gable(p, half_x, -half_z - 0.07, eave, rise, "Planks", -1)
    gable_roof(p, half_x, half_z - 0.38, eave, rise, 0.3)
    p.box([0, (eave + front_top) / 2, half_z + 0.02], [half_x * 2 + 0.1, front_top - eave, 0.14], "Paint", along=0)
    for sign in (-1, 1):
        p.box([sign * half_x, front_top / 2, half_z + 0.05], [0.2, front_top, 0.16], "Trim", along=1)
    cornice(p, half_x, front_top + 0.05, half_z)
    for entry in windows:
        opening(p, "z+", *entry, half_z + 0.11, "window")
    for entry in door:
        opening(p, "z+", *entry, half_z + 0.11, "door")
    for entry in upper:
        opening(p, "z+", *entry, half_z + 0.11, "window")
    opening(p, "x+", 0.0, 0.9, 1.2, 2.2, half_x + 0.07, "window")
    opening(p, "x-", 0.0, 0.9, 1.2, 2.2, half_x + 0.07, "window")
    walkway(p, half_x, half_z, half_z + porch)
    if balcony:
        y, z1 = 3.0, half_z + porch
        p.box([0, y, half_z + porch / 2], [half_x * 2, 0.09, porch], "Grey", along=2)
        p.box([0, y - 0.13, z1 - 0.1], [half_x * 2, 0.18, 0.1], "Trim", along=0)
        for i in range(5):
            x = -half_x + 0.12 + i * (2 * half_x - 0.24) / 4
            p.box([x, y / 2, z1 - 0.1], [0.12, y, 0.12], "Trim", along=1)
            p.box([x, y + 0.5, z1 - 0.1], [0.08, 0.95, 0.08], "Trim", along=1)
        for h in (0.35, 0.95):
            p.box([0, y + h, z1 - 0.1], [half_x * 2, 0.06, 0.06], "Trim", along=0)
            for sign in (-1, 1):
                p.box([sign * (half_x - 0.12), y + h, half_z + porch / 2], [0.06, 0.06, porch], "Trim", along=2)
        for i in range(int(half_x * 2 / 0.22)):
            p.box([-half_x + 0.2 + i * 0.22, y + 0.65, z1 - 0.1], [0.03, 0.56, 0.03], "Trim", along=1)
    else:
        awning(p, half_x, half_z + 0.05, half_z + porch, awning_at)
    p.box([0, front_top - 0.75, half_z + 0.13], [half_x * 1.62, 0.72, 0.06], "Sign", along=0)  # Schildfläche
    p.log([half_x * 0.45, eave, -half_z * 0.5], [half_x * 0.45, eave + rise + 0.9, -half_z * 0.5], 0.11, "Metal", 8, "Metal")
    p.build()


shop_front("store", 4.0, 5.0, 3.0, 5.2, [(-2.35, 1.9, 0.75, 2.3), (2.35, 1.9, 0.75, 2.3)], [(0.0, 1.2, 0.24, 2.3)])
shop_front("saloon", 4.6, 6.0, 5.4, 7.4, [(-2.9, 1.6, 0.85, 2.3), (2.9, 1.6, 0.85, 2.3)], [(0.0, 1.5, 0.24, 2.4)],
           [(-3.0, 0.95, 3.7, 5.1), (0.0, 0.95, 3.7, 5.1), (3.0, 0.95, 3.7, 5.1)], 2.4, balcony=True)
shop_front("office", 2.75, 3.6, 2.8, 4.4, [(1.2, 1.5, 0.85, 2.2)], [(-1.1, 1.05, 0.24, 2.25)], porch=1.7, awning_at=2.6)

# --- Blockhütte ---
p = Prop("cabin")
door, window = ("z+", -0.75, 0.95, 0.1, 1.95), ("z+", 1.05, 0.75, 0.95, 1.65)
top = log_walls(p, 2.2, 1.9, 2.15, 0.13, door, [window])
opening(p, *door, 1.9, "door")
opening(p, *window, 1.9, "window")
gable(p, 2.2, 1.92, top - 0.05, 1.1, "Planks", 1)
gable(p, 2.2, -1.92, top - 0.05, 1.1, "Planks", -1)
gable_roof(p, 2.2, 1.9, top, 1.1, 0.45)
p.box([0, -0.3, 0], [4.4, 0.75, 3.8], "Stone", along=0, faces="xXzZ")
p.box([-0.75, 0.04, 2.35], [1.3, 0.08, 0.7], "Wood", along=0)
p.log([1.2, 2.0, -0.8], [1.2, 3.9, -0.8], 0.085, "Metal", 8, "Metal")
p.build()

# --- Großes Blockhaus für die Polizei ---
p = Prop("log_house")
door, w1, w2 = ("z+", 0.0, 1.1, 0.12, 2.1), ("z+", -2.4, 0.95, 1.0, 1.9), ("z+", 2.4, 0.95, 1.0, 1.9)
top = log_walls(p, 4.0, 2.9, 2.55, 0.14, door, [w1, w2])
opening(p, *door, 2.9, "door")
opening(p, *w1, 2.9, "window")
opening(p, *w2, 2.9, "window")
gable(p, 4.0, 2.93, top - 0.05, 1.7, "Planks", 1)
gable(p, 4.0, -2.93, top - 0.05, 1.7, "Planks", -1)
gable_roof(p, 4.0, 2.9, top, 1.7, 0.6)
p.box([0, -0.3, 0], [8.0, 0.8, 5.8], "Stone", along=0, faces="xXzZ")
walkway(p, 4.0, 2.95, 4.9, 0.18)
awning(p, 4.0, 3.0, 4.9, 2.55, 4)
p.box([0, 3.05, 3.02], [3.4, 0.55, 0.06], "Sign", along=0)
p.log([2.2, 2.4, -1.2], [2.2, 5.3, -1.2], 0.1, "Metal", 8, "Metal")
p.build()

# --- Offene Werkstatt für die Schmiede ---
p = Prop("workshop")
hx, hz, eave = 3.6, 3.0, 2.9
for x in (-hx, 0, hx):
    for z in (-hz, hz):
        p.box([x, eave / 2, z], [0.18, eave, 0.18], "Wood", along=1)
p.box([0, eave - 0.05, hz], [hx * 2, 0.2, 0.18], "Wood", along=0)
p.box([0, eave / 2, -hz - 0.1], [hx * 2, eave, 0.07], "Planks", along=1)
for sign in (-1, 1):
    p.box([sign * (hx + 0.1), eave / 2, -0.4], [0.07, eave, hz * 2 - 0.8], "Planks", along=1)
gable(p, hx, hz + 0.02, eave, 1.3, "Planks", 1)
gable(p, hx, -hz - 0.02, eave, 1.3, "Planks", -1)
gable_roof(p, hx, hz, eave, 1.3, 0.45)
p.box([0, 3.45, hz + 0.1], [3.2, 0.55, 0.06], "Sign", along=0)
p.box([-1.9, 0.45, -1.7], [1.7, 0.95, 1.3], "Stone", along=0)                      # Esse
p.box([-1.9, 0.96, -1.7], [1.2, 0.08, 0.8], "Embers", along=0)
p.box([-1.9, 2.0, -2.2], [1.1, 0.5, 0.9], "Metal")
p.log([-1.9, 2.2, -2.3], [-1.9, 5.0, -2.3], 0.16, "Metal", 8, "Metal")
p.log([0.4, 0, -0.3], [0.4, 0.55, -0.3], 0.26, "Bark", 9)                          # Amboss auf Klotz
p.box([0.4, 0.62, -0.3], [0.34, 0.14, 0.2], "Metal")
p.box([0.4, 0.76, -0.3], [0.62, 0.16, 0.16], "Metal")
p.log([0.7, 0.77, -0.3], [0.95, 0.79, -0.3], 0.075, "Metal", 7, "Metal", 0.02)
p.box([2.6, 0.85, -2.2], [1.6, 0.08, 0.8], "Planks")                                # Werkbank
for x in (1.9, 3.3):
    p.box([x, 0.42, -2.2], [0.1, 0.84, 0.7], "Wood")
p.build()

# --- Kleine Holzkirche ---
p = Prop("church")
base(p, 3.0, 5.0)
plank_box(p, 3.0, 5.0, 3.4)
gable(p, 3.0, 5.07, 3.38, 2.9, "Paint", 1)
gable(p, 3.0, -5.07, 3.38, 2.9, "Planks", -1)
gable_roof(p, 3.0, 5.0, 3.4, 2.9, 0.35)
opening(p, "z+", 0.0, 1.4, 0.24, 2.5, 5.09, "door")
for side in ("x+", "x-"):
    for z in (-3.0, 0.0, 3.0):
        opening(p, side, z, 0.8, 1.3, 2.7, 3.07, "window")
p.box([0, 6.4, 3.9], [1.5, 2.2, 1.5], "Paint", along=1)
for sx in (-1, 1):
    for sz in (-1, 1):
        p.box([sx * 0.75, 6.4, 3.9 + sz * 0.75], [0.14, 2.2, 0.14], "Trim", along=1)
tip = np.array([0, 10.0, 3.9])
ring = [np.array([sx * 0.95, 7.45, 3.9 + sz * 0.95]) for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
for i in range(4):
    p.face([ring[i], ring[(i + 1) % 4], tip], [[0, 0], [1.2, 0], [0.6, 1.8]], "Grey")
p.box([0, 10.4, 3.9], [0.09, 1.2, 0.09], "Trim", along=1)
p.box([0, 10.6, 3.9], [0.6, 0.09, 0.09], "Trim", along=0)
walkway(p, 1.6, 5.0, 6.2)
p.build()

# --- Straßendinge ---
p = Prop("lamp_post")
p.box([0, 1.3, 0], [0.12, 2.9, 0.12], "Wood", along=1)
p.box([0.28, 2.65, 0], [0.6, 0.07, 0.07], "Wood", along=0)
p.log([0.5, 2.62, 0], [0.5, 2.5, 0], 0.008, "Metal", 4, None)
p.build()

p = Prop("flagpole")
p.log([0, -0.3, 0], [0, 8.2, 0], 0.075, "Trim", 7, "Trim", 0.035)
p.build()

p = Prop("hitching_post")
for x in (-1.2, 1.2):
    p.log([x, -0.3, 0], [x, 1.05, 0], 0.075, "Bark", 7)
p.log([-1.5, 1.0, 0], [1.5, 1.02, 0], 0.055, "Bark", 7)
p.build()

p = Prop("bench")
p.box([0, 0.45, 0], [1.6, 0.05, 0.36], "Planks", along=0)
for x in (-0.65, 0.65):
    p.box([x, 0.21, 0], [0.06, 0.44, 0.32], "Wood", along=1)
p.build()

p = Prop("lumber")
for layer in range(5):
    for i in range(6 - layer % 2):
        p.box([-0.75 + i * 0.29 + (layer % 2) * 0.12, 0.1 + layer * 0.13, random.uniform(-0.12, 0.12)], [0.24, 0.07, 3.6], "Planks", along=2)
    for z in (-1.2, 1.2):
        p.box([0, 0.04 + layer * 0.13, z], [1.7, 0.05, 0.07], "Wood", along=0)
p.build()

p = Prop("sled")
for x in (-0.28, 0.28):
    p.box([x, 0.05, 0], [0.05, 0.05, 2.3], "Wood", along=2)
    p.log([x, 0.05, 1.12], [x, 0.38, 1.5], 0.026, "Wood", 6)
    p.log([x, 0.05, -1.0], [x, 0.95, -1.35], 0.022, "Wood", 6)
    for z in (-0.8, 0, 0.8):
        p.box([x, 0.18, z], [0.04, 0.24, 0.05], "Wood", along=1)
p.log([-0.28, 0.95, -1.35], [0.28, 0.95, -1.35], 0.022, "Wood", 6)
p.log([-0.28, 0.38, 1.5], [0.28, 0.38, 1.5], 0.022, "Wood", 6)
for i in range(5):
    p.box([-0.24 + i * 0.12, 0.31, 0], [0.09, 0.025, 2.1], "Planks", along=2)
p.box([0, 0.5, -0.1], [0.52, 0.34, 1.3], "Canvas")
for z in (-0.5, 0.0, 0.4):
    p.box([0, 0.5, z], [0.54, 0.36, 0.025], "Rope", along=0)
p.build()

p = Prop("bag")
p.box([0, 0.13, 0], [0.42, 0.24, 0.2], "Leather")
p.box([0, 0.27, 0], [0.38, 0.05, 0.12], "Leather")
p.log([-0.09, 0.29, 0], [-0.06, 0.38, 0], 0.012, "Leather", 5)
p.log([0.09, 0.29, 0], [0.06, 0.38, 0], 0.012, "Leather", 5)
p.log([-0.06, 0.38, 0], [0.06, 0.38, 0], 0.012, "Leather", 5)
p.box([0, 0.2, 0.105], [0.05, 0.05, 0.02], "Metal")
p.build()
