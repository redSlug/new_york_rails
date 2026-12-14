extends Online
## Stands in for the browser side of Online in tests: two of these hand messages straight to each other.

var other: Node = null  # the friend's FakeOnline, once joined
var hosts := {}  # shared by every FakeOnline in a test: code -> the hosting FakeOnline
var code := ""


func host() -> void:
	code = "TEST%d" % hosts.size()
	hosts[code] = self
	opened.emit.call_deferred(code)


var clipboard := ""  # what paste() hands back
var away := false  # a host whose phone has the game in the background: friends wait until it's back
var _knocking: Node = null


func join(room: String) -> void:
	room = room.strip_edges().to_upper()
	var h = hosts.get(room)
	if h != null and h.away:
		h._knocking = self
		waiting.emit.call_deferred()
		return
	if h == null:
		failed.emit.call_deferred(Online._explain("peer-unavailable"))
		return
	other = h
	h.other = self
	h.connected.emit.call_deferred()
	connected.emit.call_deferred()


## The host's game comes back to the front: a friend who was waiting gets in.
func come_back() -> void:
	away = false
	if _knocking != null:
		var f = _knocking
		_knocking = null
		f.join(code)


func copy_code(_code: String) -> void:
	shared.emit.call_deferred("code-copied")


func paste() -> void:
	pasted.emit.call_deferred(clipboard)


func leave() -> void:
	if other != null:
		var o = other
		other = null
		o.other = null
		o.closed.emit.call_deferred()


func send(msg: Dictionary) -> bool:
	if other == null:
		return false
	other.received.emit.call_deferred(NetCodec.decode(NetCodec.encode(msg)))  # through the real text form
	return true


func link(room: String) -> String:
	return "https://example.test/?room=" + room


func _process(_delta: float) -> void:
	pass
