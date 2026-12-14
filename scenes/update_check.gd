class_name UpdateCheck
extends Node
## Web only: notices when a newer build has been deployed while the game is open, so a phone that keeps
## the installed app in memory for days still moves to the new version. The deploy writes version.json
## next to the game; this compares its build with Version.BUILD when the app opens, each time it comes
## back to the screen, and every 10 minutes. Nothing happens on desktop or in a dev build.

## A newer build is out. came_back: the app has just been opened or brought back to the screen,
## which is a good moment to reload if no game is going on.
signal update_found(came_back: bool)

const POLL_SECONDS := 2.0
const CAME_BACK_SECONDS := 20.0  # how long after opening or returning a found update still counts as "just came back"

var latest := ""
var _resumes := -1
var _came_back_msec := 0
var _announced := ""


func _ready() -> void:
	if not OS.has_feature("web") or Version.BUILD == "dev":
		return
	JavaScriptBridge.eval("""(function () {
		if (window.nyrUpdate) { return; }
		var s = window.nyrUpdate = {latest: '', resumes: 0};
		function check() {
			fetch('version.json?t=' + Date.now(), {cache: 'no-store'})
				.then(function (r) { return r.ok ? r.json() : null; })
				.then(function (j) { if (j && j.build) { s.latest = String(j.build); } })
				.catch(function () {});
		}
		document.addEventListener('visibilitychange', function () {
			if (document.visibilityState === 'visible') { s.resumes++; check(); }
		});
		window.addEventListener('pageshow', function (e) { if (e.persisted) { s.resumes++; check(); } });
		setInterval(check, 10 * 60 * 1000);
		check();
	})()""")
	_came_back_msec = Time.get_ticks_msec()  # opening the app counts as coming back
	var timer := Timer.new()
	timer.wait_time = POLL_SECONDS
	timer.timeout.connect(_poll)
	add_child(timer)
	timer.start()


## Whether a newer build is out and we haven't already reloaded for it once.
func is_ready() -> bool:
	return latest != "" and latest != Version.BUILD and not _tried(latest)


## Reloads into the newer build. Remembers the build it reloaded for, so that if the reload somehow
## still comes back as the old build, the game doesn't keep reloading or offering it.
func mark_tried() -> void:
	if latest != "":
		JavaScriptBridge.eval("try { localStorage.setItem('nyr-updated-to', %s); } catch (e) {}" % JSON.stringify(latest))


func _tried(build: String) -> bool:
	return str(JavaScriptBridge.eval("(function () { try { return localStorage.getItem('nyr-updated-to') || ''; } catch (e) { return ''; } })()")) == build


func _poll() -> void:
	var resumes := int(JavaScriptBridge.eval("window.nyrUpdate ? window.nyrUpdate.resumes : 0"))
	if resumes != _resumes:
		if _resumes >= 0:
			_came_back_msec = Time.get_ticks_msec()
			_announced = ""  # tell again, now that it's a good moment
		_resumes = resumes
	latest = str(JavaScriptBridge.eval("window.nyrUpdate ? window.nyrUpdate.latest : ''"))
	if is_ready() and _announced != latest:
		_announced = latest
		update_found.emit(Time.get_ticks_msec() - _came_back_msec < CAME_BACK_SECONDS * 1000)
