// Checks tools/web/net.js over a real PeerJS connection, with no browser: two "browsers" (separate VM contexts)
// run the real peerjs.min.js and net.js against a local PeerJS server, with WebRTC from @roamhq/wrtc.
// Run from an empty folder (not the repo):
//   npm i --no-save peer@1 @roamhq/wrtc@0.8 express && node <repo>/tools/web/test/net_test.js <repo>/tools/web
const fs = require('fs'), vm = require('vm');
const { ExpressPeerServer } = require('peer');
const express = require('express');
const wrtc = require('@roamhq/wrtc');
const dir = process.argv[2];
const peerSrc = fs.readFileSync(dir + '/peerjs.min.js', 'utf8');
const netSrc = fs.readFileSync(dir + '/net.js', 'utf8');

// wrtc's event objects don't let the webrtc-adapter shim inside PeerJS redefine their fields, as a browser's do: hand it copies
class PC extends wrtc.RTCPeerConnection {
  addEventListener(type, fn, opts) {
    return super.addEventListener(type, ev => fn(Object.assign({}, ev, { type: ev.type, target: this, candidate: ev.candidate, channel: ev.channel })), opts);
  }
}
// A WebSocket that can't reach anything while its page is "offline": a phone page asleep in the background, or no signal
function flakySocket(ctx) {
  return class extends WebSocket {
    constructor(url, ...rest) { super(ctx.offline ? 'ws://127.0.0.1:9124/' : url, ...rest); (ctx._sockets = ctx._sockets || []).push(this); }
  };
}
// What a phone page can come back from the background with (iOS Safari above all): a server link that still looks open
// but is dead. Nothing it sends arrives, nothing reaches it, and it never says it closed.
function deadLink(ctx) {
  const ws = ctx._sockets[ctx._sockets.length - 1];
  ws.onmessage = null; ws.onclose = null; ws.onerror = null; ws.send = () => {};
}
// A friend's page that sends its knock and then goes away without a word (closed, reloaded, phone locked): its link never opens.
class StuckPC extends PC {
  setRemoteDescription() { return new Promise(() => {}); }
}
function browser(search, opts = {}) {
  const loc = { origin: 'https://redslug.github.io', pathname: '/new_york_rails_play/', search, hash: '' };
  const ctx = {
    console, setTimeout, clearTimeout, setInterval, clearInterval, fetch, WebSocket, URLSearchParams, URL,
    crypto: require('crypto').webcrypto, TextEncoder, TextDecoder, Blob, Uint8Array, ArrayBuffer, Promise,
    navigator: { userAgent: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36', mediaDevices: {} },
    location: loc,
    history: { replaceState: (a, b, url) => { loc.search = url.includes('?') ? url.slice(url.indexOf('?')) : ''; } },
    RTCPeerConnection: opts.stuck ? StuckPC : PC, RTCSessionDescription: wrtc.RTCSessionDescription, RTCIceCandidate: wrtc.RTCIceCandidate,
    MediaStream: wrtc.MediaStream,
    nyrPeerServer: { host: '127.0.0.1', port: 9123, path: '/', secure: false },
  };
  ctx.WebSocket = flakySocket(ctx);
  ctx.window = ctx; ctx.self = ctx; ctx.globalThis = ctx;
  vm.createContext(ctx);
  vm.runInContext(peerSrc, ctx);
  vm.runInContext(netSrc, ctx);
  return ctx;
}

const sleep = ms => new Promise(r => setTimeout(r, ms));
async function waitFor(ctx, type, ms = 15000) {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) {
    const evs = JSON.parse(ctx.nyrNet.poll());
    ctx._seen = (ctx._seen || []).concat(evs);
    const hit = ctx._seen.find(e => e.type === type);
    if (hit) { ctx._seen = ctx._seen.filter(e => e !== hit); return hit; }
    const err = ctx._seen.find(e => e.type === 'error');
    if (err && type !== 'error') throw new Error('error event: ' + err.data);
    await sleep(50);
  }
  throw new Error('timed out waiting for ' + type);
}
let fails = 0;
// PeerJS 1.5.4 can still be adding a candidate to a link that was just closed; in a browser that is a harmless console
// error, but it would stop node. Any other stray promise error is a failure.
process.on('unhandledRejection', e => {
  if (String(e && e.message).includes("reading 'emitError'")) return;
  console.log('FAIL unhandled', e); fails++;
});
const check = (c, m) => { console.log((c ? 'ok   ' : 'FAIL ') + m); if (!c) fails++; };

(async () => {
  const app = express();
  const srv = app.listen(9123, '127.0.0.1');
  const peerServer = ExpressPeerServer(srv, { path: '/' });
  const clients = {};
  peerServer.on('connection', c => { clients[c.getId()] = c; });
  app.use('/', peerServer);
  await sleep(500);
  const host = browser('');
  check(host.nyrNet.ready(), 'PeerJS loads in the page');
  check(host.nyrNet.hasTurn() === false, 'no TURN login in a build without the secrets');
  host.nyrNet.host();
  const opened = await waitFor(host, 'opened');
  const code = opened.data;
  check(/^[A-HJ-NP-Z2-9]{5}$/.test(code), 'room code is 5 easy-to-read characters: ' + code);
  const link = host.nyrNet.link(code);
  check(link === 'https://redslug.github.io/new_york_rails_play/?room=' + code, 'invite link: ' + link);

  // the friend opens the link
  const friend = browser('?room=' + code);
  const room = friend.nyrNet.takeRoom();
  check(room === code && friend.location.search === '', 'the link gives the room code once and leaves the address bar clean');
  check(friend.nyrNet.takeRoom() === '', 'a reload does not join again');

  // a wrong code first: the friend keeps knocking for a while (the host may be asleep in another app), then gives up
  friend.nyrJoinWaitMs = 8000; friend.nyrJoinRetryMs = 500; // the server itself waits 5 s before it says a room isn't there
  const t0 = Date.now();
  friend.nyrNet.join('ZZZZZ');
  await waitFor(friend, 'waiting');
  check(true, 'a room that is not there yet: the friend is told it is waiting');
  const bad = await waitFor(friend, 'error');
  check(bad.data === 'peer-unavailable' && Date.now() - t0 >= 7500, 'a dead room code reports peer-unavailable after the wait, not at once');

  friend.nyrNet.join(room.toLowerCase());
  await waitFor(friend, 'connected');
  await waitFor(host, 'connected');
  check(true, 'host and friend connect');
  const big = 'x'.repeat(60000); // bigger than one WebRTC message chunk, like a whole game state
  check(friend.nyrNet.send('hello'), 'friend sends');
  check((await waitFor(host, 'data')).data === 'hello', 'host receives');
  check(host.nyrNet.send(big), 'host sends a large state');
  check((await waitFor(friend, 'data')).data === big, 'friend receives the large state intact');

  // a third browser with the same link is turned away
  const third = browser('');
  third.nyrNet.join(code);
  await sleep(3000);
  check(host.nyrNet.send('still-us'), 'host keeps its friend');
  check((await waitFor(friend, 'data')).data === 'still-us', 'friend still connected after a third tried to join');

  friend.nyrNet.leave();
  await waitFor(host, 'closed');
  check(true, 'host is told when the friend leaves');
  check(host.nyrNet.send('x') === false, 'sending after the friend left reports failure');

  host.nyrNet.leave(); third.nyrNet.leave();

  // The bug from real play: the host sends the link, their phone puts the game to sleep in another app and it drops off
  // the server. The friend opens the link while the host is still away, and the host comes back a few seconds later.
  const host2 = browser('');
  host2.nyrNet.host();
  const code2 = (await waitFor(host2, 'opened')).data;
  host2.offline = true;
  clients['nyrails-' + code2].getSocket().close(); // the server loses the sleeping host
  await sleep(1500);
  const friend2 = browser('?room=' + code2);
  friend2.nyrJoinRetryMs = 700;
  friend2.nyrNet.join(friend2.nyrNet.takeRoom());
  await waitFor(friend2, 'waiting');
  check(true, 'friend opens the link while the host is away: waiting, not an error');
  await sleep(3000);
  host2.offline = false; // the host comes back to the game
  await waitFor(friend2, 'connected', 20000);
  await waitFor(host2, 'connected', 20000);
  check(true, 'the host comes back under the same code and the friend gets in');
  check(!host2._seen.some(e => e.type === 'opened'), 'the host is not given a new room code when it comes back');
  check(friend2.nyrNet.send('made-it') && (await waitFor(host2, 'data')).data === 'made-it', 'they can play');

  // the host's connection to the server drops mid-wait and comes straight back: a friend can still join
  const host3 = browser('');
  host3.nyrNet.host();
  const code3 = (await waitFor(host3, 'opened')).data;
  clients['nyrails-' + code3].getSocket().close();
  await sleep(2500);
  const friend3 = browser('');
  friend3.nyrNet.join(code3);
  await waitFor(friend3, 'connected');
  check(true, 'after a short drop the host is back on the server and the friend joins');
  for (const b of [host2, friend2, host3, friend3]) b.nyrNet.leave();

  // Real play, Dec 14: the host sends the link from another app and comes back to the game, but the phone hands the
  // page back a dead server link that still looks open. The server either keeps the host on its list (knocks vanish)
  // or drops it (the friend hears "not there"); either way the friend waited and never got in.
  const host4 = browser('');
  host4.nyrNet.host();
  const code4 = (await waitFor(host4, 'opened')).data;
  deadLink(host4); // the server still lists the host, but nothing reaches it
  const friend4 = browser('');
  friend4.nyrKnockAnswerMs = 2500;
  friend4.nyrNet.join(code4);
  await sleep(3000);
  check(!friend4._seen && JSON.parse(friend4.nyrNet.poll()).every(e => e.type !== 'connected'), 'a knock into a dead host link gets no answer');
  host4.nyrNet.wake && host4.nyrNet.wake(true); // the host's game comes back on screen
  await waitFor(friend4, 'connected', 15000);
  await waitFor(host4, 'connected', 15000);
  check(true, 'dead link the server still lists: the host makes a fresh one on coming back, and the friend gets in');
  check(!host4._seen.some(e => e.type === 'opened'), 'same room code after the fresh link');

  const host5 = browser('');
  host5.nyrNet.host();
  const code5 = (await waitFor(host5, 'opened')).data;
  deadLink(host5);
  clients['nyrails-' + code5].getSocket().close(); // the server gives up on the silent host; the host's page never hears
  await sleep(500);
  const friend5 = browser('');
  friend5.nyrJoinRetryMs = 700;
  friend5.nyrNet.join(code5);
  await waitFor(friend5, 'waiting');
  await sleep(2000);
  host5.nyrNet.wake && host5.nyrNet.wake(true);
  await waitFor(friend5, 'connected', 15000);
  await waitFor(host5, 'connected', 15000);
  check(true, 'dead link the server dropped: the friend waits, the host comes back, the friend gets in');

  // a friend's first try reached the host and then went nowhere: a newer knock (the friend again, or a reload) gets in
  const host6 = browser('');
  host6.nyrNet.host();
  const code6 = (await waitFor(host6, 'opened')).data;
  const gone = browser('', { stuck: true });
  gone.nyrNet.join(code6);
  await sleep(2000);
  const friend6 = browser('');
  friend6.nyrNet.join(code6);
  await waitFor(friend6, 'connected', 12000);
  await waitFor(host6, 'connected', 12000);
  check(true, 'an earlier knock that never opened does not lock the friend out');
  check(friend6.nyrNet.send('in') && (await waitFor(host6, 'data')).data === 'in', 'they can play');
  for (const b of [host4, friend4, host5, friend5, host6, gone, friend6]) b.nyrNet.leave();
  console.log('net.js tests done, failures:', fails);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message); process.exit(1); });
