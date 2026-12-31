class_name CreekShape
extends RefCounted
## Form des Goldbach-Tals. Der Bach fließt nach +Z. Alle Angaben in Metern.

const PLAY_RADIUS := 236.0

var _low := FastNoiseLite.new()
var _mid := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _massif := FastNoiseLite.new()


func _init(noise_seed := 1897) -> void:
	_low.seed = noise_seed
	_low.frequency = 0.012
	_low.fractal_octaves = 2
	_mid.seed = noise_seed + 1
	_mid.frequency = 0.055
	_mid.fractal_octaves = 1
	_ridge.seed = noise_seed + 2
	_ridge.frequency = 0.0042
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_massif.seed = noise_seed + 3
	_massif.frequency = 0.0016
	_massif.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_massif.fractal_octaves = 3
	_massif.fractal_gain = 0.38


func creek_x(z: float) -> float:
	return 30.0 * sin(z * 0.0135) + 11.0 * sin(z * 0.034 + 1.3)


func water_height(z: float) -> float:
	return -0.018 * z


func height(x: float, z: float) -> float:
	var distance := absf(x - creek_x(z))
	var low := _low.get_noise_2d(x, z)
	var mid := _mid.get_noise_2d(x, z)
	var meadow := 1.35 + 0.9 * low + 0.28 * mid
	var bank := smoothstep(2.4, 11.5, distance + 1.2 * mid)
	var result := water_height(clampf(z, -700.0, 700.0)) + lerpf(-0.8 + 0.12 * mid, meadow, bank)
	var hill := smoothstep(32.0, 270.0, distance + 22.0 * low)
	if hill > 0.0:
		var ridge := _ridge.get_noise_2d(x, z)
		result += 78.0 * pow(hill, 1.35) * (0.85 + 0.25 * ridge) + 2.2 * mid * hill
		var far := smoothstep(230.0, 1500.0, distance)
		if far > 0.0:
			result += 470.0 * far * (0.62 + 0.38 * _massif.get_noise_2d(x, z))
	var ends := smoothstep(420.0, 1500.0, absf(z))
	if ends > 0.0:
		result += 330.0 * ends * (0.7 + 0.3 * _massif.get_noise_2d(x + 900.0, z))
	return result


## Bodenart: r = Kies, g = Fels, b = Erde, Rest = Gras.
func surface(x: float, z: float, normal: Vector3) -> Color:
	var distance := absf(x - creek_x(z))
	var mid := _mid.get_noise_2d(x * 1.7, z * 1.7)
	var rock := smoothstep(0.80, 0.64, normal.y + 0.06 * mid)
	var gravel := (1.0 - smoothstep(6.0, 10.5, distance + 3.0 * mid)) * (1.0 - rock)
	var earth := smoothstep(0.05, 0.45, mid + 0.35 * _low.get_noise_2d(z, x)) * 0.85
	earth = maxf(earth, smoothstep(0.93, 0.84, normal.y))
	return Color(gravel, rock, earth * (1.0 - gravel) * (1.0 - rock))


## Schneetiefe im Winter in Metern: Verwehungen, dünn an Hängen, frei am Wasser.
func snow_depth(x: float, z: float, normal: Vector3) -> float:
	var shore := smoothstep(3.6, 7.5, absf(x - creek_x(z)) + 1.5 * _mid.get_noise_2d(x, z))
	var drift := 0.23 * (1.0 + 0.75 * _low.get_noise_2d(x * 2.6, z * 2.6))
	return drift * shore * smoothstep(0.60, 0.78, normal.y)


## Dichte des Waldes von 0 (Wiese) bis 1.
func forest(x: float, z: float) -> float:
	var distance := absf(x - creek_x(z))
	if distance < 13.0:
		return 0.0
	var patches := smoothstep(-0.25, 0.35, _low.get_noise_2d(x * 1.3 + 500.0, z * 1.3))
	return patches * lerpf(0.22, 1.0, smoothstep(18.0, 75.0, distance))
