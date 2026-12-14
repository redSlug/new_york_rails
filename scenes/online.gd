class_name Online
extends Node
## Online play with a friend in the web build. The browser side is tools/web/net.js (PeerJS over WebRTC):
## this node starts hosting or joining through it and polls it for what happened. Messages are
## Dictionaries, sent as text made by NetCodec.

signal opened(code: String)  # hosting: the room code is ready to share
signal connected  # the two browsers are linked
signal received(msg: Dictionary)
signal closed  # the link to the friend is gone
signal failed(reason: String)  # in words for the player
signal shared(how: String)  # "shared", "copied", "failed", "code-copied" or "code-failed"
signal waiting  # joining: the friend's game isn't on the server right now; still trying
signal pasted(text: String)  # what paste() read from the clipboard ("" if the browser said no)

const POLL_SECONDS := 0.05

var _since_poll := 0.0


static func available() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(window.nyrNet && window.nyrNet.ready())"))


func host() -> void:
	JavaScriptBridge.eval("nyrNet.host()")


func join(code: String) -> void:
	JavaScriptBridge.eval("nyrNet.join(%s)" % JSON.stringify(code))


func leave() -> void:
	if available():
		JavaScriptBridge.eval("nyrNet.leave()")


func send(msg: Dictionary) -> bool:
	return bool(JavaScriptBridge.eval("nyrNet.send(%s)" % JSON.stringify(NetCodec.encode(msg))))


func link(code: String) -> String:
	return str(JavaScriptBridge.eval("nyrNet.link(%s)" % JSON.stringify(code)))


func share(code: String) -> void:
	JavaScriptBridge.eval("nyrNet.share(%s)" % JSON.stringify(code))


func copy(code: String) -> void:
	JavaScriptBridge.eval("nyrNet.copy(%s)" % JSON.stringify(code))


func copy_code(code: String) -> void:
	JavaScriptBridge.eval("nyrNet.copyCode(%s)" % JSON.stringify(code))


func paste() -> void:
	JavaScriptBridge.eval("nyrNet.paste()")


## A room code from whatever the friend typed or pasted: the code itself, any case, or a whole invite link.
static func room_from(text: String) -> String:
	var t := text.strip_edges()
	var at := t.find("room=")
	if at >= 0:
		t = t.substr(at + 5)
		for stop in ["&", "#"]:
			var cut := t.find(stop)
			if cut >= 0:
				t = t.substr(0, cut)
	var out := ""
	for ch in t.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out.substr(0, 12)


## The room code from an invite link (?room=CODE), once; "" if the page wasn't opened from one.
func take_invite() -> String:
	if not available():
		return ""
	return str(JavaScriptBridge.eval("nyrNet.takeRoom()"))


func _process(delta: float) -> void:
	if not OS.has_feature("web"):
		return
	_since_poll += delta
	if _since_poll < POLL_SECONDS:
		return
	_since_poll = 0.0
	var raw = JavaScriptBridge.eval("window.nyrNet ? nyrNet.poll() : '[]'")
	if typeof(raw) != TYPE_STRING or raw == "[]":
		return
	var events = JSON.parse_string(raw)
	if typeof(events) != TYPE_ARRAY:
		return
	for e in events:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var data := str(e.get("data", ""))
		match str(e.get("type", "")):
			"opened":
				opened.emit(data)
			"connected":
				connected.emit()
			"data":
				var msg := NetCodec.decode(data)
				if not msg.is_empty():
					received.emit(msg)
			"closed":
				closed.emit()
			"shared":
				shared.emit(data)
			"waiting":
				waiting.emit()
			"pasted":
				pasted.emit(data)
			"error":
				failed.emit(_explain(data))


static func _explain(kind: String) -> String:
	match kind:
		"peer-unavailable":
			return "That game isn't open any more. Ask your friend for a new link."
		"network", "server-error", "socket-error", "socket-closed":
			return "Couldn't reach the game server. Check your connection and try again."
		"browser-incompatible", "webrtc":
			return "This browser can't play online."
	return "Something went wrong with the connection (%s)." % kind
