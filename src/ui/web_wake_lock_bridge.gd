class_name WebWakeLockBridge
extends ScreenWakeLock.Bridge
## The real door of [ScreenWakeLock] to the browser (story 022): navigator.wakeLock, through
## [JavaScriptBridge], on the web export only. Everywhere else, and in a browser without the
## feature, [method is_supported] is false and nothing is ever called, so the console stays clean.
## The browser only grants the lock on a secure page (HTTPS, or localhost) that is visible.
## Single-thread only.
##
## Usage:
## [codeblock]
## var lock: ScreenWakeLock = ScreenWakeLock.new(WebWakeLockBridge.new())
## [/codeblock]

## A small helper installed once in the page: it keeps the sentinel the browser hands out, which
## GDScript could not hold across the promise. Only the latest request counts: a release, or a
## newer request, makes an answer still on its way void (its lock is given back at once, and none
## of its callbacks is called), so that no lock is ever held without an owner and an old sentinel
## never reports the end of a newer one.
const HELPER_SCRIPT: String = """
window.catitansWakeLock = window.catitansWakeLock || {
	sentinel: null,
	latest: 0,
	request: function (granted, refused, released) {
		var lock = window.catitansWakeLock;
		var id = ++lock.latest;
		navigator.wakeLock.request('screen').then(function (sentinel) {
			if (id !== lock.latest) {
				sentinel.release();
				return;
			}
			if (lock.sentinel) {
				lock.sentinel.release();
			}
			lock.sentinel = sentinel;
			sentinel.addEventListener('release', function () {
				if (lock.sentinel === sentinel) {
					lock.sentinel = null;
					released();
				}
			});
			granted();
		}).catch(function (error) {
			if (id === lock.latest) {
				refused(String(error));
			}
		});
	},
	release: function () {
		var lock = window.catitansWakeLock;
		lock.latest++;
		var sentinel = lock.sentinel;
		lock.sentinel = null;
		if (sentinel) {
			sentinel.release();
		}
	}
};
"""

var _supported: bool = false
var _helper: JavaScriptObject
# The callbacks must outlive the call: the browser answers later.
var _granted_callback: JavaScriptObject
var _refused_callback: JavaScriptObject
var _released_callback: JavaScriptObject
var _granted: Callable
var _refused: Callable
var _released: Callable


func _init() -> void:
	if not OS.has_feature("web"):
		return
	# A String, because a JavaScript boolean does not come back equal to true here (see main_screen).
	_supported = JavaScriptBridge.eval("('wakeLock' in navigator) ? 'yes' : ''", true) == "yes"
	if not _supported:
		return
	JavaScriptBridge.eval(HELPER_SCRIPT, true)
	_helper = JavaScriptBridge.get_interface("catitansWakeLock")
	_granted_callback = JavaScriptBridge.create_callback(func(_args: Array) -> void: _granted.call())
	_refused_callback = JavaScriptBridge.create_callback(func(_args: Array) -> void: _refused.call())
	_released_callback = JavaScriptBridge.create_callback(func(_args: Array) -> void: _released.call())


## True on the web export, in a browser that has navigator.wakeLock.
func is_supported() -> bool:
	return _supported and _helper != null


## Asks the browser; the answer of a request that was released or replaced meanwhile is dropped.
func request(granted: Callable, refused: Callable, released: Callable) -> void:
	if not is_supported():
		return
	_granted = granted
	_refused = refused
	_released = released
	_helper.request(_granted_callback, _refused_callback, _released_callback)


## Gives the lock back and cancels a request still on its way.
func release() -> void:
	if is_supported():
		_helper.release()
