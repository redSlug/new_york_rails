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

	function makePeer(id) {
		var options = Object.assign({}, window.nyrPeerServer || {}, { config: { iceServers: iceServers() } }); // nyrPeerServer: a test hook for a local PeerJS server
		var p = id ? new Peer(id, options) : new Peer(options);
		p.on('disconnected', function () {
			// lost the introduction server only; an open game link keeps working, and this lets a friend still find us
			if (p === peer && !p.destroyed) {
				p.reconnect();
			}
		});
		return p;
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
						emit('opened', code);
					}
				});
				p.on('connection', function (c) {
					if (p !== peer || conn) {
						c.close(); // one friend per game
						return;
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
			peer = p;
			p.on('open', function () {
				if (p === peer) {
					wire(p.connect(PREFIX + code, { reliable: true }));
				}
			});
			p.on('error', function (e) {
				if (p === peer) {
					peerError(e);
				}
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
	};
})();
