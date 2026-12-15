class_name ResourceDatabase
extends RefCounted
## Static resource lifecycle definitions shared by every gatherable node.
##
## Regeneration times live here so the four resource types do not hardcode
## timers in separate scripts. A placed ResourceNode can still override the
## value for a special case.

const REGENERATION_SECONDS := {
	&"wood": 180.0,
	&"stone": 240.0,
	&"berries": 120.0,
	&"mushrooms": 90.0,
}

const DEFAULT_REGENERATION_SECONDS := 120.0


static func has_regeneration(item_id: StringName) -> bool:
	return REGENERATION_SECONDS.has(item_id)


static func get_regeneration_seconds(
	item_id: StringName,
	fallback: float = DEFAULT_REGENERATION_SECONDS
) -> float:
	return maxf(0.0, float(REGENERATION_SECONDS.get(item_id, fallback)))
