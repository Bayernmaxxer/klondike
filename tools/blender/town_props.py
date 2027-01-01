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

# --- Jagd und Stollen ---
p = Prop("rifle")
p.log([0, 0.0, 0.02], [0, 0.012, 0.72], 0.011, "Metal", 7, "Metal", 0.009)
p.log([0, -0.022, 0.05], [0, -0.012, 0.60], 0.010, "Metal", 6, "Metal")
p.box([0, -0.012, 0.22], [0.034, 0.036, 0.30], "Wood", along=2)
p.box([0, -0.012, -0.03], [0.034, 0.066, 0.20], "Metal", along=2)
p.box([0, -0.045, -0.20], [0.030, 0.050, 0.20], "Wood", rot("x", -0.22), along=2)
p.box([0, -0.085, -0.38], [0.036, 0.105, 0.22], "Wood", rot("x", -0.14), along=2)
p.box([0, -0.085, -0.02], [0.012, 0.012, 0.14], "Metal", along=2)
p.box([0, 0.030, 0.70], [0.005, 0.022, 0.012], "Metal")
p.build()

p = Prop("pickaxe")
p.log([0, 0, 0], [0, 0.86, 0], 0.017, "Wood", 7)
for sign in (-1, 1):
    p.log([0, 0.82, 0], [0, 0.80, sign * 0.17], 0.020, "Metal", 6, None, 0.017)
    p.log([0, 0.80, sign * 0.17], [0, 0.73, sign * 0.33], 0.017, "Metal", 6, None, 0.004)
p.build()

p = Prop("adit")
for sign in (-1, 1):
    p.log([sign * 1.12, -0.6, 0.12], [sign * 0.98, 2.30, 0.12], 0.15, "Bark", 9)
    p.log([sign * 1.12, -0.6, -1.0], [sign * 0.98, 2.30, -1.0], 0.14, "Bark", 9)
    for i in range(9):
        p.box([sign * (1.24 - i * 0.012), 0.06 + i * 0.27, -1.4], [0.07, 0.25, 3.2], "Grey", along=2)
    for i in range(6):
        size = random.uniform(0.35, 0.75)
        p.log([sign * (1.45 + random.random() * 0.7), -0.4, random.uniform(-0.5, 0.5)], [sign * (1.45 + random.random() * 0.5), size * 0.9, random.uniform(-0.8, 0.1)], size * 0.6, "Stone", 7, "Stone", size * 0.35)
p.log([-1.45, 2.42, 0.12], [1.45, 2.42, 0.12], 0.17, "Bark", 9)
p.log([-1.35, 2.42, -1.0], [1.35, 2.42, -1.0], 0.15, "Bark", 9)
for i in range(11):
    p.box([-1.25 + i * 0.25, 2.60, -1.35], [0.23, 0.06, 3.3], "Grey", along=2)
p.sheet([[[x / 5 * 1.5, 2.68 + (0.13 if 0 < t < 3 else 0.0) + 0.03 * math.sin(x * 1.7), 0.32 - t * 0.9] for x in range(-5, 6)] for t in range(4)], "Snow")
p.box([0, 1.2, -0.28], [2.2, 2.8, 0.06], "Dark")
p.box([0, -0.03, -1.2], [2.3, 0.06, 2.9], "Gravel")
p.box([0.35, 1.25, 0.30], [2.3, 0.16, 0.05], "Grey", rot("z", 0.42), along=0)
p.box([0.0, 2.05, 0.31], [0.95, 0.24, 0.04], "Sign", along=0)
p.build()

p = Prop("mine_frame")
for sign in (-1, 1):
    p.log([sign * 1.22, -0.2, 0], [sign * 1.05, 2.15, 0], 0.11, "Wood", 8)
p.log([-1.35, 2.24, 0], [1.35, 2.24, 0], 0.13, "Wood", 8)
p.build()

p = Prop("quartz")
random.seed(77)
for i in range(16):
    a, r = random.uniform(0, 6.28), random.uniform(0.0, 0.42)
    base_at = [math.cos(a) * r, math.sin(a) * r * 1.3, -0.12]
    size = random.uniform(0.05, 0.12)
    tip = [base_at[0] * 1.35 + random.uniform(-0.05, 0.05), base_at[1] * 1.35 + random.uniform(-0.05, 0.05), random.uniform(0.08, 0.30)]
    p.log(base_at, tip, size, "Quartz", 5, "Quartz", size * 0.35)
for i in range(14):
    a, r = random.uniform(0, 6.28), random.uniform(0.05, 0.40)
    x, y = math.cos(a) * r, math.sin(a) * r * 1.3
    p.box([x, y, random.uniform(0.02, 0.12)], [0.035, 0.025, 0.03], "Nugget", rot("z", a))
p.build()

# --- Claims ---
p = Prop("claim_post")
p.box([0, 0.55, 0], [0.11, 1.9, 0.11], "Wood", along=1)
p.box([0, 1.22, 0.02], [0.62, 0.42, 0.035], "Trim", along=0)
p.build()

p = Prop("windlass")
for k in range(4):
    y = -0.35 + k * 0.23
    for sign in (-1, 1):
        p.log([-0.85, y, sign * 0.68], [0.85, y, sign * 0.68], 0.11, "Bark", 7)
        p.log([sign * 0.68, y + 0.115, -0.85], [sign * 0.68, y + 0.115, 0.85], 0.11, "Bark", 7)
p.box([0, 0.20, 0], [1.2, 0.02, 1.2], "Dark")
for sign in (-1, 1):
    p.log([sign * 0.85, 0.3, -0.35], [sign * 0.85, 1.25, 0], 0.045, "Wood", 6)
    p.log([sign * 0.85, 0.3, 0.35], [sign * 0.85, 1.25, 0], 0.045, "Wood", 6)
p.log([-1.05, 1.22, 0], [1.05, 1.22, 0], 0.075, "Wood", 8)
p.log([-0.22, 1.22, 0], [0.22, 1.22, 0], 0.095, "Rope", 9, "Rope")
p.log([1.05, 1.22, 0], [1.05, 0.98, 0.12], 0.018, "Metal", 5)
p.log([1.05, 0.98, 0.12], [1.28, 0.98, 0.12], 0.018, "Metal", 5)
p.log([0.06, 1.18, 0.08], [0.06, 0.62, 0.08], 0.010, "Rope", 5, None)
for k in range(10):
    a, b = k * 0.628, (k + 1) * 0.628
    p.box([0.06 + math.cos(a) * 0.15, 0.48, 0.08 + math.sin(a) * 0.15], [0.10, 0.28, 0.022], "Planks", rot("y", math.pi / 2 - a), along=1)
p.build()

# --- Fundorte in der Wildnis ---
random.seed(1896)


def boulder(p, x, y, z, size, flat=0.55):
    """Unregelmäßiger Stein aus gestauchten Ringen."""
    ring, rows = 9, 6
    dents = [[random.uniform(0.82, 1.14) for _ in range(ring)] for _ in range(rows + 1)]
    turn = random.uniform(0, 6)
    points = []
    for i in range(rows + 1):
        a = math.pi * i / rows
        row = []
        for j in range(ring + 1):
            r = size * dents[i][j % ring] if 0 < i < rows else size
            b = turn - 2 * math.pi * (j % ring) / ring
            row.append([x + math.sin(a) * math.cos(b) * r, y - math.cos(a) * r * flat, z + math.sin(a) * math.sin(b) * r])
        points.append(row)
    p.sheet(points, "Stone")


p = Prop("cairn")
for layer in range(10):
    size = 0.60 - layer * 0.043
    y = 0.05 + layer * 0.155
    boulder(p, random.uniform(-0.03, 0.03), y, random.uniform(-0.03, 0.03), size * 0.95, 0.24 / size * 0.6)
    for k in range(5 if layer < 7 else 0):
        a = k * 6.28 / 5 + layer * 0.9
        boulder(p, math.cos(a) * size * 0.62, y, math.sin(a) * size * 0.62, size * random.uniform(0.44, 0.56), random.uniform(0.38, 0.5))
boulder(p, 0, 1.66, 0, 0.13, 1.5)
p.build()


def curve(p, points, radii, mat, sides=9):
    for i in range(len(points) - 1):
        # Etwas Überstand schließt die Naht im Knick.
        a, b = points[i], points[i + 1]
        over = 0.0 if i == len(points) - 2 else min(0.3, 0.35 * radii[i + 1] / max(0.01, math.dist(a, b)))
        p.log(a, [b[k] + (b[k] - a[k]) * over for k in range(3)], radii[i], mat, sides, mat if i in (0, len(points) - 2) else None, radii[i + 1])


p = Prop("mammoth")
for sign in (-1, 1):
    line, thick = [], []
    for i in range(15):
        t = i / 14
        a = -0.75 + t * 2.7
        line.append([sign * (0.42 + 0.62 * math.sin(t * 2.6)), -0.15 + 1.05 * (1 - math.cos(a * 0.92)) - 0.25 + t * 0.6, -0.2 + 1.45 * math.sin(a * 0.75) + t * 0.35])
        thick.append(0.125 * (1 - t) ** 0.6 + 0.016)
    curve(p, line, thick, "Bone")
for k in range(9):
    a = k * 0.7
    boulder(p, math.cos(a) * random.uniform(0.7, 1.5), 0.05, math.sin(a) * random.uniform(0.5, 1.0) - 0.7, random.uniform(0.18, 0.42))
boulder(p, 0, 0.1, -0.75, 0.62, 0.8)
p.build()

p = Prop("grave")
p.box([0, 0.62, 0], [0.13, 1.55, 0.045], "Grey", rot("z", 0.06), along=1)
p.box([0.02, 0.95, 0.04], [0.74, 0.13, 0.04], "Grey", rot("z", 0.02), along=0)
for k in range(16):
    a = k * 6.28 / 16
    boulder(p, math.cos(a) * 0.55, 0.06, 1.0 + math.sin(a) * 1.05, random.uniform(0.13, 0.21))
p.build()

p = Prop("boat")
rows = []
for side in range(-4, 5):
    t = side / 4
    row = []
    for i in range(13):
        z = -2.7 + i * 0.45
        full = max(0.02, 1 - abs(z / 2.75) ** 2.6)
        row.append([t * 0.82 * full, 0.08 + 0.62 * abs(t) ** 1.9 + 0.22 * abs(z / 2.7) ** 3, z])
    rows.append(row)
p.sheet(rows, "Grey", True, True)
for sign in (-1, 1):
    edge = [[sign * 0.84 * max(0.02, 1 - abs((-2.7 + i * 0.45) / 2.75) ** 2.6), 0.71 + 0.22 * abs((-2.7 + i * 0.45) / 2.7) ** 3, -2.7 + i * 0.45] for i in range(13)]
    curve(p, edge, [0.035] * 13, "Wood", 6)
for z in (-1.3, 0.1, 1.4):
    p.box([0, 0.52, z], [1.35, 0.05, 0.26], "Planks", along=0)
p.log([0.3, 0.6, -1.6], [1.25, 0.42, 1.2], 0.026, "Wood", 6)
p.box([1.33, 0.40, 1.45], [0.17, 0.03, 0.6], "Wood", rot("y", 0.33), along=2)
p.build()

p = Prop("burnt_tree")
trunk = [[0, -0.4, 0], [0.05, 1.3, 0.02], [0.0, 2.7, 0.05], [0.12, 4.0, 0.0]]
curve(p, trunk, [0.52, 0.40, 0.34, 0.27], "Char", 11)
curve(p, [[0.12, 4.0, 0], [0.75, 5.3, 0.1], [1.0, 6.9, 0.2], [1.5, 8.2, 0.15]], [0.22, 0.15, 0.09, 0.015], "Char", 8)
curve(p, [[0.1, 3.9, 0], [-0.55, 5.0, -0.1], [-0.7, 6.2, -0.35], [-1.3, 7.1, -0.4]], [0.20, 0.13, 0.07, 0.012], "Char", 8)
for x, y, z, dx, dy, dz in ((0.0, 2.6, 0.1, 1.5, 0.9, 0.7), (0.0, 3.2, 0.0, -1.4, 0.7, 0.9), (0.8, 5.5, 0.1, 1.1, 0.6, -0.7), (-0.6, 5.4, -0.2, -0.9, 0.9, 0.6), (0.95, 6.6, 0.2, -0.5, 0.9, 0.7), (0.05, 2.0, 0.0, -0.8, 0.35, -1.1)):
    curve(p, [[x, y, z], [x + dx * 0.55, y + dy * 0.45, z + dz * 0.5], [x + dx, y + dy, z + dz]], [0.075, 0.045, 0.008], "Char", 6)
p.build()

p = Prop("antlers")
for k in range(7):
    a = k * 0.9 + random.uniform(-0.2, 0.2)
    away = 0.0 if k == 0 else random.uniform(0.9, 2.3)
    ox, oz = math.cos(a) * away, math.sin(a) * away
    yaw = random.uniform(0, 6.28)
    big = random.uniform(0.8, 1.15)
    for sign in (-1, 1):
        def at(x, y, z):
            x, y, z = x * sign * big, y * big, z * big
            return [ox + x * math.cos(yaw) + z * math.sin(yaw), y - 0.05, oz - x * math.sin(yaw) + z * math.cos(yaw)]
        beam = [at(0.06, 0.05, 0), at(0.28, 0.35, -0.22), at(0.48, 0.72, -0.25), at(0.46, 1.05, -0.02), at(0.34, 1.25, 0.25)]
        curve(p, beam, [0.030, 0.027, 0.022, 0.017, 0.008], "Bone", 6)
        for i, tip in ((1, at(0.22, 0.48, 0.12)), (2, at(0.62, 0.90, -0.42)), (3, at(0.60, 1.25, 0.05)), (3, at(0.38, 1.22, -0.15))):
            p.log(beam[i], tip, 0.017, "Bone", 5, None, 0.004)
    p.log(at(0, 0.02, 0.0), at(0, -0.02, 0.42), 0.085 * big, "Bone", 8, "Bone", 0.045 * big)
p.build()

p = Prop("treasure")
for k in range(5):
    a = k * 6.28 / 5
    boulder(p, math.cos(a) * 1.25, 0.10, math.sin(a) * 1.25, random.uniform(0.28, 0.40), 0.7)
boulder(p, 0, 0.12, 0, 0.34, 0.45)
boulder(p, 0.03, 0.42, 0, 0.21, 0.6)
p.build()

p = Prop("chest")
p.box([0, 0.24, 0], [0.86, 0.42, 0.50], "Planks", along=0)
p.box([0, 0.56, -0.23], [0.86, 0.10, 0.50], "Planks", rot("x", -1.1), along=0)
for x in (-0.3, 0.3):
    p.box([x, 0.24, 0.0], [0.06, 0.44, 0.53], "Metal")
p.box([0, 0.38, 0], [0.76, 0.10, 0.40], "Leather")
for k in range(26):
    p.box([random.uniform(-0.33, 0.33), 0.44, random.uniform(-0.15, 0.15)], [0.05, 0.035, 0.045], "Nugget", rot("y", random.uniform(0, 3)))
p.build()

# --- Tr'ochëk: Gestelle zum Fischtrocknen und ein Rahmen zum Spannen von Elchhaut ---
random.seed(1851)


def fish_rack(name, broken):
    p = Prop(name)
    for z in (-1.5, 0.0, 1.5):
        for x in (-0.9, 0.9):
            if broken and (z, x) in ((1.5, 0.9), (0.0, -0.9)):
                p.log([x, -0.1, z], [x + 0.03, 0.28, z], 0.05, "Bark", 7)
                continue
            p.log([x, -0.3, z], [x * 0.96, 1.72, z], 0.05, "Bark", 7, end_radius=0.038)
    for x in (-0.87, 0.87):
        if broken and x > 0:
            p.log([x, 1.66, -1.7], [x + 0.25, 0.12, 1.2], 0.036, "Bark", 7)
        else:
            p.log([x, 1.70, -1.8], [x, 1.70, 1.8 if not broken else 0.2], 0.036, "Bark", 7)
    for i in range(7 if not broken else 2):
        z = -1.55 + i * 0.52
        p.log([-1.1, 1.76, z], [1.1, 1.76 if not broken else 1.66, z + random.uniform(-0.05, 0.05)], 0.022, "Bark", 6)
    if broken:
        for i in range(4):
            a = random.uniform(-0.9, 0.9)
            p.log([-0.7 + i * 0.3, 0.06, 0.5 + a * 0.6], [0.2 + i * 0.3, 0.10, 1.5 + a * 0.5], 0.022, "Bark", 6)
    p.build()


fish_rack("fish_rack", False)
fish_rack("fish_rack_broken", True)

p = Prop("hide_frame")
for x in (-0.85, 0.85):
    p.log([x, -0.2, 0.0], [x, 1.9, -0.25], 0.042, "Bark", 7)
for y in (0.28, 1.78):
    p.log([-1.0, y, -0.035 - y * 0.1], [1.0, y, -0.035 - y * 0.1], 0.035, "Bark", 7)
rows = []
for i in range(9):
    v = i / 8
    wide = 0.52 + 0.14 * math.sin(v * 9.0) * (0.4 + 0.6 * abs(v - 0.5)) + 0.07 * abs(v - 0.5)
    y = 0.42 + v * 1.2
    rows.append([[u * wide, y, -0.035 - y * 0.1 + 0.03 * (1 - u * u)] for u in (-1, -0.5, 0, 0.5, 1)])
p.sheet(rows, "Canvas", True, True)
for i, row in enumerate(rows[::2]):
    for end, x in ((row[0], -0.85), (row[-1], 0.85)):
        p.log(end, [x, end[1] + 0.03, end[2]], 0.006, "Rope", 4)
p.build()

# --- Der Yukon: Kanu aus Birkenrinde, Paddel, Flussdampfer und Landungssteg ---
# Wasserlinie bei y = 0, der Bug zeigt nach +z.
random.seed(1899)


def hull_rows(half, length, depth, rise, power, flat):
    rows = []
    for side in range(-5, 6):
        t, row = side / 5, []
        for i in range(17):
            z = -length + i * length / 8
            full = max(0.015, 1 - abs(z / length) ** power)
            row.append([t * half * full, -depth * full ** 0.5 + (depth + 0.24) * abs(t) ** flat + rise * abs(z / length) ** 4, z])
        rows.append(row)
    return rows


p = Prop("canoe")
rows = hull_rows(0.43, 2.35, 0.12, 0.26, 2.2, 2.6)
p.sheet(rows, "Birch", True, True)
for row in (rows[0], rows[-1]):
    curve(p, row, [0.022] * 17, "Wood", 6)
for z in (-1.35, -0.45, 0.55, 1.45):
    wide = 0.43 * (1 - abs(z / 2.35) ** 2.2)
    p.log([-wide, 0.13, z], [wide, 0.13, z], 0.018, "Wood", 6)
for i in range(1, 16):
    for a, b in zip(rows[:-1], rows[1:]):
        if i % 2:
            q, r = np.array(a[i]) + [0, 0.008, 0], np.array(b[i]) + [0, 0.008, 0]
            p.log(q, r, 0.011, "Wood", 4, None)
p.build()

p = Prop("paddle")
p.log([0, 0.62, 0], [0, -0.42, 0], 0.016, "Wood", 7)
p.box([0, 0.63, 0], [0.13, 0.035, 0.03], "Wood", along=0)
p.sheet([[[x * w, y, 0.0] for x in (-1, 0, 1)] for y, w in ((-0.38, 0.02), (-0.50, 0.062), (-0.72, 0.075), (-0.90, 0.055), (-0.95, 0.01))], "Wood", False, True)
p.build()

p = Prop("gangplank")
for x in (-0.42, 0, 0.42):
    p.box([x, -0.03, 0], [0.4, 0.06, 10.6], "Planks", along=2)
for i in range(26):
    p.box([0, 0.015, -5.1 + i * 0.41], [1.2, 0.03, 0.06], "Wood", along=0)
p.build()


def railing(p, x0, z0, x1, z1, y, height=0.95):
    a, b = np.array([x0, y, z0]), np.array([x1, y, z1])
    steps = max(1, int(np.linalg.norm(b - a) / 1.5))
    axis = 0 if abs(x1 - x0) > abs(z1 - z0) else 2
    size = [0.055, 0.06, 0.055]
    size[axis] = float(np.linalg.norm(b - a))
    for h in (0.5, 1.0):
        p.box((a + b) / 2 + [0, height * h, 0], size, "White", along=axis)
    for i in range(steps + 1):
        q = a + (b - a) * i / steps
        p.box(q + [0, height / 2, 0], [0.07, height, 0.07], "White", along=1)


def deckhouse(p, hx, z0, z1, y0, y1, doors, windows):
    """Aufbau mit weißen Brettern. doors und windows: z-Mitten an beiden Seiten."""
    p.box([0, (y0 + y1) / 2, (z0 + z1) / 2], [hx * 2, y1 - y0, z1 - z0], "White", along=2, faces="xX")
    p.box([0, (y0 + y1) / 2, (z0 + z1) / 2], [hx * 2, y1 - y0, z1 - z0], "White", along=0, faces="zZ")
    for sign in (-1, 1):
        for z in doors:
            p.box([sign * (hx + 0.02), y0 + 0.98, z], [0.06, 1.96, 0.85], "Paint", along=1)
        for z in windows:
            p.box([sign * (hx + 0.015), y0 + 1.5, z], [0.05, 0.74, 0.66], "Paint", along=1)
            p.box([sign * (hx + 0.03), y0 + 1.5, z], [0.05, 0.6, 0.52], "Glass", along=1)


p = Prop("steamer")
DECK, UPPER, ROOF = 0.95, 3.55, 6.0
# Rumpf: flach, vorn rund zulaufend
outline = [(-13.2, 3.4), (-8, 3.6), (0, 3.6), (8, 3.55), (12, 3.0), (14.5, 2.0), (16.2, 0.8), (16.9, 0.05)]
for sign in (-1, 1):
    p.sheet([[[sign * w * k, y, z] for z, w in outline] for y, k in ((-0.8, 0.86), (0.0, 0.97), (DECK - 0.1, 1.0), (DECK + 0.05, 1.03))], "White", False, True)
    p.sheet([[[sign * w * 1.035, y, z] for z, w in outline] for y in (DECK - 0.22, DECK + 0.02)], "Paint", False, True)
p.sheet([[[-3.4 * 0.95, y, -13.2], [3.4 * 0.95, y, -13.2]] for y in (-0.8, DECK)], "White", False, True)
for (za, wa), (zb, wb) in zip(outline[:-1], outline[1:]):
    p.sheet([[[-wa, DECK, za], [wa, DECK, za]], [[-wb, DECK, zb], [wb, DECK, zb]]][::-1], "Grey", False, True)
deckhouse(p, 2.55, -11.5, 7.5, DECK, UPPER - 0.1, (-8.5, 4.5), (-5.5, -3.0, -0.5, 2.0))
p.box([0, DECK + 1.0, 7.53], [1.5, 2.0, 0.08], "Dark", along=1)
p.box([0, DECK + 0.55, 7.0 + 0.62], [1.2, 1.0, 0.06], "Metal")
# Oberdeck auf Stützen, darauf Kabinen und Ruderhaus
p.box([0, UPPER - 0.06, -1.0], [7.5, 0.12, 24.0], "Grey", along=2)
p.box([0, UPPER - 0.13, -1.0], [7.56, 0.16, 24.06], "White", along=2, faces="xXzZ")
for z in (-12.6, -8.6, -4.6, -0.6, 3.4, 7.4, 10.6):
    for x in (-3.55, 3.55):
        if z == 10.6:
            x *= 0.93
        p.box([x, (DECK + UPPER) / 2, z], [0.11, UPPER - DECK, 0.11], "White", along=1)
deckhouse(p, 1.95, -10.0, 5.0, UPPER, ROOF - 0.08, (-8.9, -5.3, -1.7, 1.9), (-7.1, -3.5, 0.1, 3.7))
p.box([0, ROOF - 0.04, -2.5], [4.9, 0.09, 16.0], "Grey", along=2)
p.sheet([[[x / 4 * 2.5, ROOF + 0.02 + (0.10 if abs(x) < 4 and t not in (0, 8) else 0.0) + 0.02 * math.sin(x * 2.1 + t), -10.55 + t * 1.95] for x in range(-4, 5)] for t in range(8)], "Snow")
for z0, z1 in ((-12.95, 10.9),):
    for x in (-3.68, 3.68):
        railing(p, x, z0, x, z1, UPPER)
railing(p, -3.68, -12.95, 3.68, -12.95, UPPER)
railing(p, -3.68, 10.9, -0.75, 10.9, UPPER)
railing(p, 0.75, 10.9, 3.68, 10.9, UPPER)
# Ruderhaus
p.box([0, ROOF + 0.5, 3.4], [2.5, 1.0, 2.3], "White", along=0, faces="xXzZ")
for x in (-1.2, 1.2):
    for z in (2.3, 4.5):
        p.box([x, ROOF + 1.5, z], [0.12, 1.1, 0.12], "White", along=1)
p.box([0, ROOF + 1.5, 4.5], [2.3, 0.95, 0.03], "Glass")
p.box([0, ROOF + 1.5, 2.3], [2.3, 0.95, 0.03], "Glass")
for x in (-1.2, 1.2):
    p.box([x, ROOF + 1.5, 3.4], [0.03, 0.95, 2.1], "Glass")
p.box([0, ROOF + 2.1, 3.4], [3.0, 0.1, 2.8], "White", along=0)
p.sheet([[[x / 3 * 1.48, ROOF + 2.16 + (0.11 if abs(x) < 3 and t in (1, 2) else 0.0), 2.05 + t * 0.9] for x in range(-3, 4)] for t in range(4)], "Snow")
# Treppe vom Vorschiff aufs Oberdeck
for i in range(11):
    k = (i + 1) / 12
    p.box([0, DECK + (UPPER - DECK) * k, 14.4 - 3.4 * k], [1.3, 0.05, 0.32], "Wood", along=0)
for x in (-0.68, 0.68):
    a, b = np.array([x, DECK, 14.4]), np.array([x, UPPER, 11.0])
    p.log(a, b, 0.05, "Trim", 4)
    p.log(a + [0, 0.9, 0], b + [0, 0.9, 0], 0.03, "Trim", 5)
    p.log(a, a + [0, 0.9, 0], 0.035, "Trim", 5)
# Schornstein, Masten, Schaufelrad
for x in (-1.25, 1.25):
    p.log([x, UPPER, 7.2], [x, 10.6, 7.2], 0.24, "Char", 12, "Char")
    p.log([x, 10.3, 7.2], [x, 10.7, 7.2], 0.31, "Char", 12, "Char")
p.log([-1.25, 9.4, 7.2], [1.25, 9.4, 7.2], 0.04, "Metal", 6)
p.log([0, DECK, 15.0], [0, 6.4, 15.0], 0.08, "Wood", 7, end_radius=0.05)
for x in (-2.6, 2.6):
    p.box([x, 0.95, -14.7], [0.24, 0.3, 4.4], "Trim", along=2)
p.log([-2.6, 1.15, -15.4], [2.6, 1.15, -15.4], 0.11, "Metal", 8)
for i in range(12):
    a = i * math.tau / 12
    way = np.array([0, math.cos(a), math.sin(a)])
    for x in (-2.3, 0, 2.3):
        p.log(np.array([x, 1.15, -15.4]), np.array([x, 1.15, -15.4]) + way * 1.95, 0.045, "Paint", 5)
    p.box(np.array([0, 1.15, -15.4]) + way * 1.78, [4.9, 0.42, 0.06], "Paint", rot("x", a), along=0)
for x in (-2.3, 2.3):
    ring = [[x, 1.15 + 1.6 * math.cos(k * math.tau / 24), -15.4 + 1.6 * math.sin(k * math.tau / 24)] for k in range(25)]
    curve(p, ring, [0.04] * 25, "Paint", 5)
# Glocke am Oberdeck
p.box([0, UPPER + 1.15, 10.2], [0.5, 0.06, 0.06], "Wood", along=0)
for x in (-0.25, 0.25):
    p.box([x, UPPER + 0.57, 10.2], [0.06, 1.14, 0.06], "Wood", along=1)
p.log([0, UPPER + 0.82, 10.2], [0, UPPER + 1.08, 10.2], 0.15, "Nugget", 12, "Nugget", 0.07)
p.build()
