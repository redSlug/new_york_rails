class_name NetCodec
extends RefCounted
## Messages between the two browsers in an online game, as text. Godot's binary Variant encoding keeps
## int dictionary keys and ints as they are (JSON would turn them into strings and floats), and decoding
## never builds objects, so a message can only ever be plain data.

const PROTOCOL := 1  # bump when the messages change, so an old build and a new one say so instead of misbehaving
const MAX_TEXT := 4_000_000


static func encode(msg: Dictionary) -> String:
	return Marshalls.variant_to_base64(msg, false)


## The message, or {} if the text isn't one.
static func decode(text: String) -> Dictionary:
	if text.is_empty() or text.length() > MAX_TEXT:
		return {}
	var raw := Marshalls.base64_to_raw(text)
	if raw.is_empty():
		return {}
	var v = bytes_to_var(raw)  # bytes_to_var never decodes objects
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	return v


## A game sent by the other player, or null if it isn't one we can play on with.
static func game_from(msg: Dictionary) -> GameState:
	var d = msg.get("game")
	if typeof(d) != TYPE_DICTIONARY:
		return null
	for key in ["players", "claimed", "train_deck", "discard", "face_up", "ticket_deck", "pending_tickets"]:
		if not d.has(key) or typeof(d[key]) != (TYPE_DICTIONARY if key == "claimed" else TYPE_ARRAY):
			return null
	for key in ["current", "min_keep", "draws_this_turn", "end_remaining", "turn_count"]:
		if typeof(d.get(key)) != TYPE_INT:
			return null
	if typeof(d.get("phase")) != TYPE_STRING or not ["setup", "play", "over"].has(d.phase):
		return null
	for p in d.players:
		if typeof(p) != TYPE_DICTIONARY or typeof(p.get("name")) != TYPE_STRING or typeof(p.get("hand")) != TYPE_DICTIONARY \
				or typeof(p.get("tickets")) != TYPE_ARRAY or typeof(p.get("trains")) != TYPE_INT:
			return null
	var g := GameState.from_dict(d)
	if g == null or g.current < 0 or g.current >= g.players.size():
		return null
	return g
