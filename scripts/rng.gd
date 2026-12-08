extends RefCounted
## Deterministic xorshift32 generator. Identical output on every device, which is
## what lets every player get the same daily puzzle with no server.

var s: int

func _init(seed_value: int = 1) -> void:
	s = (seed_value ^ 0x9E3779B9) & 0xFFFFFFFF
	if s == 0:
		s = 0x1234567
	for i in 4:
		next()

func next() -> int:
	s ^= (s << 13) & 0xFFFFFFFF
	s ^= s >> 17
	s ^= (s << 5) & 0xFFFFFFFF
	s &= 0xFFFFFFFF
	return s

func below(n: int) -> int:
	return next() % n

func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := below(i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## FNV-1a 32-bit hash of a string (used to turn "YYYYMMDD" into a seed).
static func hash_str(text: String) -> int:
	var h := 0x811C9DC5
	for b in text.to_utf8_buffer():
		h ^= b
		h = (h * 0x01000193) & 0xFFFFFFFF
	return h
