class_name RngUtil
extends RefCounted
## Deterministic helpers on top of RandomNumberGenerator. Never use Array.shuffle()
## or randi() in game logic: everything must flow through a seeded RNG.


static func make(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


static func copy(r: RandomNumberGenerator) -> RandomNumberGenerator:
	var c := RandomNumberGenerator.new()
	c.seed = r.seed
	c.state = r.state
	return c


static func shuffle(arr: Array, r: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


static func pick(arr: Array, r: RandomNumberGenerator):
	if arr.is_empty():
		return null
	return arr[r.randi_range(0, arr.size() - 1)]


## Picks n distinct elements.
static func sample(arr: Array, n: int, r: RandomNumberGenerator) -> Array:
	var copy_arr := arr.duplicate()
	shuffle(copy_arr, r)
	return copy_arr.slice(0, min(n, copy_arr.size()))


## weights: Dictionary key -> float
static func weighted(weights: Dictionary, r: RandomNumberGenerator):
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := r.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return k
	return weights.keys().back()
