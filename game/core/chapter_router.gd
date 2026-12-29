extends RefCounted

# A session generation keeps a late input from an earlier visit out of
# the current kitchen even if the player resumed the very same attempt.
var generation := 0
var arrival: Array = []

func attach() -> void:
	generation += 1
	arrival.clear()

func token(state: Dictionary, route_id: int) -> Array:
	return [generation, state.chapter, state.attempt_id, state.revision, route_id]

func expect(state: Dictionary, route_id: int) -> void:
	arrival = token(state,route_id)

func consume(state: Dictionary, route_id: int) -> bool:
	if arrival!=token(state,route_id):
		return false
	arrival.clear()
	return true
