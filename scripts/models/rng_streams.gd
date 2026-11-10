class_name RngStreams
extends RefCounted
## The only source of randomness in the game. Every stream is rebuilt from
## (run seed, day, index, stream name), so nothing random is ever saved and a
## resumed day replays exactly (docs/ARCHITECTURE.md section 6).

const STREAM_CUSTOMER: String = "customer"
const STREAM_MARKET: String = "market"


static func for_customer(run_seed: int, day: int, index: int) -> RandomNumberGenerator:
	return _stream("%d/%d/%d/%s" % [run_seed, day, index, STREAM_CUSTOMER])


static func for_market(run_seed: int, day: int) -> RandomNumberGenerator:
	return _stream("%d/%d/%s" % [run_seed, day, STREAM_MARKET])


## A fresh seed for a new run. Fits in 32 bits so it survives a JSON save.
static func new_run_seed() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return int(rng.randi())


static func _stream(key: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key.hash()
	return rng
