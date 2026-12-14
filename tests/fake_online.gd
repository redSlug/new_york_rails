extends Online
## Stands in for the browser side of Online in tests: two of these hand messages straight to each other.

var other: Node = null  # the friend's FakeOnline, once joined
var hosts := {}  # shared by every FakeOnline in a test: code -> the hosting FakeOnline
var code := ""


func host() -> void:
	code = "TEST%d" % hosts.size()
	hosts[code] = self
	opened.emit.call_deferred(code)


func join(room: String) -> void:
	var h = hosts.get(room)
	if h == null:
		failed.emit.call_deferred(Online._explain("peer-unavailable"))
		return
	other = h
	h.other = self
	h.connected.emit.call_deferred()
	connected.emit.call_deferred()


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
