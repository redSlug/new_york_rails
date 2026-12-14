// Online play for the web build: two browsers talk directly over WebRTC, set up by PeerJS
// (https://peerjs.com). PeerJS's free public server only introduces the two players; the game
// itself goes browser to browser. When a direct link can't be made (strict home or phone
// networks), the TURN relay at Metered carries it, if tools/export_web.sh was given its login.
// The game (scenes/online.gd) calls window.nyrNet and polls it for events.
(function () {
	'use strict';
	var TURN_USERNAME = '__TURN_USERNAME__';
	var TURN_CREDENTIAL = '__TURN_CREDENTIAL__';
	var PREFIX = 'nyrails-';
	var LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no I, O, 0 or 1: easy to read out

	var events = [];
	var peer = null;
	var conn = null;

	function emit(type, data) {
		events.push({ type: type, data: data === undefined ? '' : String(data) });
	}

	function hasTurn() {
		return TURN_USERNAME !== '' && TURN_USERNAME.indexOf('__') !== 0 && TURN_CREDENTIAL.indexOf('__') !== 0;
	}

	function iceServers() {
		var servers = [{ urls: 'stun:stun.l.google.com:19302' }, { urls: 'stun:stun.relay.metered.ca:80' }];
		if (hasTurn()) {
			['turn:global.relay.metered.ca:80', 'turn:global.relay.metered.ca:80?transport=tcp',
				'turn:global.relay.metered.ca:443', 'turns:global.relay.metered.ca:443?transport=tcp'].forEach(function (url) {
				servers.push({ urls: url, username: TURN_USERNAME, credential: TURN_CREDENTIAL });
			});
		}
		return servers;
	}

	function newCode() {
		var out = '';
		var bytes = new Uint8Array(5);
		crypto.getRandomValues(bytes);
		for (var i = 0; i < bytes.length; i++) {
			out += LETTERS[bytes[i] % LETTERS.length];
		}
		return out;
	}

	// How long a friend keeps knocking when the host's game can't be found: a phone that switched to Messages to send
	// the link, or a tab in the background, drops off the introduction server for a while and comes back.
	var JOIN_WAIT_MS = 180000;
	var JOIN_RETRY_MS = 2500;
	// A knock that gets no answer at all (no game, no "not there"): its message was lost on the way, often into the dead
	// server link of a page that just woke up. Knock again.
	var KNOCK_ANSWER_MS = 10000;
	// A page hidden at least this long may come back with a server link that looks open but is dead (phones, iOS Safari
	// above all, don't always say so): start a fresh one.
	var HIDDEN_MS = 2000;

	function makePeer(id) {
		var options = Object.assign({}, window.nyrPeerServer || {}, { config: { iceServers: iceServers() } }); // nyrPeerServer: a test hook for a local PeerJS server
		var p = id ? new Peer(id, options) : new Peer(options);
		p.on('disconnected', function () {
			// lost the introduction server only; an open game link keeps working, and this lets a friend still find us
			comeBack(p, false);
		});
		return p;
	}

	// Gets back on the introduction server under the same room code, retrying while the network is away.
	// now: try at once (the page just woke up); otherwise wait a little, longer each time, so a dead network isn't hammered.
	function comeBack(p, now) {
		if (p !== peer || p.destroyed) {
			return;
		}
		if (!now && p._nyrRetry) {
			return; // a try is already lined up
		}
		clearTimeout(p._nyrRetry);
		var wait = now ? 0 : Math.min(500 * Math.pow(2, p._nyrTries || 0), 5000);
		p._nyrRetry = setTimeout(function () {
			p._nyrRetry = null;
			if (p !== peer || p.destroyed || !p.disconnected) {
				return;
			}
			p._nyrTries = (p._nyrTries || 0) + 1;
			try {
				p.reconnect();
			} catch (e) {
				// the watchdog below tries again
			}
			// a try that hangs (a socket that never opens or fails) counts as failed: drop it and go round again
			clearTimeout(p._nyrWatch);
			p._nyrWatch = setTimeout(function () {
				if (p === peer && !p.destroyed && !p.open && !p.disconnected) {
					p.disconnect(); // fires 'disconnected', which lines up the next try
				}
			}, 8000);
		}, wait);
	}

	// A phone puts a page to sleep when it goes to another app; as soon as it is back, get back on the server.
	// fresh: the page was away long enough (or the network changed) that a server link which still looks open may be
	// dead, with the server no longer passing anything on. Drop it and make a new one under the same room code, unless
	// the game with the friend is already running (that goes browser to browser and doesn't need the server).
	function wake(fresh) {
		var p = peer;
		if (!p || p.destroyed || !p._nyrOpened) {
			return;
		}
		if (p.disconnected) {
			comeBack(p, true);
			return;
		}
		if (fresh && !(conn && conn.open)) {
			p.disconnect(); // fires 'disconnected', which lines up a try; the line below makes it happen now
			comeBack(p, true);
		}
	}
	var hiddenAt = 0;
	if (typeof document !== 'undefined' && document.addEventListener) {
		document.addEventListener('visibilitychange', function () {
			if (document.visibilityState === 'hidden') {
				hiddenAt = Date.now();
			} else {
				wake(hiddenAt > 0 && Date.now() - hiddenAt >= HIDDEN_MS);
				hiddenAt = 0;
			}
		});
	}
	if (typeof window !== 'undefined' && window.addEventListener) {
		window.addEventListener('pageshow', function (e) {
			wake(!!(e && e.persisted)); // restored from the back-forward cache: its sockets are gone
		});
		window.addEventListener('online', function () {
			wake(true); // a new network: the old server link is dead even if it doesn't know yet
		});
		window.addEventListener('focus', function () {
			wake(false);
		});
	}

	function wire(c) {
		conn = c;
		c.on('open', function () {
			if (conn === c) {
				emit('connected');
			}
		});
		c.on('data', function (d) {
			if (conn === c) {
				emit('data', d);
			}
		});
		c.on('close', function () {
			if (conn === c) {
				conn = null;
				emit('closed');
			}
		});
		c.on('error', function (e) {
			// a broken link is as good as a closed one: the game can't go on over it
			if (conn === c) {
				conn = null;
				c.close();
				emit('closed');
			}
		});
	}

	function peerError(e) {
		var type = (e && e.type) || String(e);
		if (type === 'webrtc') {
			// A WebRTC hitch on some connection (also a turned-away third player's). If ours never opened, joining failed;
			// if it is open, it either carries on or its own 'close' follows.
			if (conn && !conn.open) {
				var c = conn;
				conn = null;
				c.close();
				emit('closed');
			}
			return;
		}
		if (peer && peer._nyrOpened && !peer.destroyed && ['network', 'server-error', 'socket-error', 'socket-closed', 'disconnected'].indexOf(type) >= 0) {
			comeBack(peer, false); // the server went away for a moment: the room code stays ours, keep trying
			return;
		}
		emit('error', type);
	}

	function leave() {
		var c = conn;
		var p = peer;
		conn = null;
		peer = null;
		events = [];
		if (c) {
			c.close();
		}
		if (p) {
			clearTimeout(p._nyrRetry);
			clearTimeout(p._nyrWatch);
			clearTimeout(p._nyrKnock);
			p.destroy();
		}
	}

	window.nyrNet = {
		ready: function () {
			return typeof Peer !== 'undefined';
		},
		hasTurn: hasTurn,
		host: function () {
			leave();
			var tries = 0;
			(function attempt() {
				var code = newCode();
				var p = makePeer(PREFIX + code);
				peer = p;
				p.on('open', function () {
					if (p === peer) {
						p._nyrTries = 0;
						if (!p._nyrOpened) {
							p._nyrOpened = true;
							emit('opened', code); // a later 'open' is only a reconnect under the same code
						}
					}
				});
				p.on('connection', function (c) {
					if (p !== peer || (conn && conn.open)) {
						c.close(); // one friend per game
						return;
					}
					if (conn) {
						// an earlier knock that never got through (the friend's page went away, or knocked again): the
						// newest knock is the friend who is there now
						var old = conn;
						conn = null;
						old.close();
					}
					wire(c);
				});
				p.on('error', function (e) {
					if (p !== peer) {
						return;
					}
					if (e.type === 'unavailable-id' && tries++ < 5) {
						p.destroy();
						attempt();
						return;
					}
					peerError(e);
				});
			})();
		},
		join: function (code) {
			leave();
			code = String(code).trim().toUpperCase();
			var p = makePeer();
			var until = 0;
			var waiting = false;
			peer = p;
			function knock() {
				if (p !== peer) {
					return;
				}
				clearTimeout(p._nyrKnock);
				var old = conn;
				conn = null;
				if (old) {
					old.close();
				}
				var c = p.connect(PREFIX + code, { reliable: true });
				wire(c);
				// no answer at all: the knock was lost on the way (a dead server link on either side); knock again
				p._nyrKnock = setTimeout(function () {
					var answered = c.peerConnection && c.peerConnection.remoteDescription; // the host's game did answer: let the link finish
					if (p === peer && conn === c && !c.open && !answered && Date.now() < until && !p.disconnected) {
						knock();
					}
				}, window.nyrKnockAnswerMs || KNOCK_ANSWER_MS);
			}
			p.on('open', function () {
				if (p !== peer) {
					return;
				}
				p._nyrTries = 0;
				if (!p._nyrOpened) {
					p._nyrOpened = true;
					until = Date.now() + (window.nyrJoinWaitMs || JOIN_WAIT_MS);
					knock();
				} else if (!(conn && conn.open) && Date.now() < until) {
					knock(); // back on the server after a drop: a knock sent before it may have been lost
				}
			});
			p.on('error', function (e) {
				if (p !== peer) {
					return;
				}
				if (e && e.type === 'peer-unavailable' && Date.now() < until && !(conn && conn.open)) {
					// the friend's game isn't on the server right now: often their phone is still in another app
					if (!waiting) {
						waiting = true;
						emit('waiting');
					}
					clearTimeout(p._nyrKnock);
					p._nyrKnock = setTimeout(knock, window.nyrJoinRetryMs || JOIN_RETRY_MS);
					return;
				}
				peerError(e);
			});
		},
		send: function (text) {
			if (conn && conn.open) {
				conn.send(text);
				return true;
			}
			return false;
		},
		leave: leave,
		wake: wake, // what the page does when it comes back to the screen; also a test hook
		poll: function () {
			var out = events;
			events = [];
			return JSON.stringify(out);
		},
		// the invite link: this page with ?room=CODE
		link: function (code) {
			return location.origin + location.pathname + '?room=' + encodeURIComponent(code);
		},
		// reads ?room=CODE once and takes it out of the address bar, so a reload doesn't join again
		takeRoom: function () {
			var params = new URLSearchParams(location.search);
			var room = params.get('room') || '';
			if (room) {
				params.delete('room');
				var rest = params.toString();
				history.replaceState(null, '', location.pathname + (rest ? '?' + rest : '') + location.hash);
			}
			return room.replace(/[^A-Za-z0-9]/g, '').slice(0, 12);
		},
		// share sheet on phones, otherwise copy; returns 'shared', 'copied' or 'failed' through the event queue
		share: function (code) {
			var url = window.nyrNet.link(code);
			var text = 'Play New York Rails with me: ';
			if (navigator.share) {
				navigator.share({ title: 'New York Rails', text: text, url: url }).then(function () {
					emit('shared', 'shared');
				}, function () {
					window.nyrNet.copy(code);
				});
				return;
			}
			window.nyrNet.copy(code);
		},
		copy: function (code) {
			var url = window.nyrNet.link(code);
			if (navigator.clipboard && navigator.clipboard.writeText) {
				navigator.clipboard.writeText(url).then(function () {
					emit('shared', 'copied');
				}, function () {
					emit('shared', 'failed');
				});
			} else {
				emit('shared', 'failed');
			}
		},
		// the room code alone, for reading out or pasting into "Join with a code"
		copyCode: function (code) {
			if (navigator.clipboard && navigator.clipboard.writeText) {
				navigator.clipboard.writeText(String(code)).then(function () {
					emit('shared', 'code-copied');
				}, function () {
					emit('shared', 'code-failed');
				});
			} else {
				emit('shared', 'code-failed');
			}
		},
		// reads the clipboard for "Join with a code"; the browser may ask first. Answers through a 'pasted' event ('' if not allowed).
		paste: function () {
			if (navigator.clipboard && navigator.clipboard.readText) {
				navigator.clipboard.readText().then(function (text) {
					emit('pasted', text);
				}, function () {
					emit('pasted', '');
				});
			} else {
				emit('pasted', '');
			}
		},
	};
})();
