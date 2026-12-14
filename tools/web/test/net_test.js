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
    constructor(url, ...rest) { super(ctx.offline ? 'ws://127.0.0.1:9124/' : url, ...rest); }
  };
}
function browser(search) {
  const loc = { origin: 'https://redslug.github.io', pathname: '/new_york_rails_play/', search, hash: '' };
  const ctx = {
    console, setTimeout, clearTimeout, setInterval, clearInterval, fetch, WebSocket, URLSearchParams, URL,
    crypto: require('crypto').webcrypto, TextEncoder, TextDecoder, Blob, Uint8Array, ArrayBuffer, Promise,
    navigator: { userAgent: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36', mediaDevices: {} },
    location: loc,
    history: { replaceState: (a, b, url) => { loc.search = url.includes('?') ? url.slice(url.indexOf('?')) : ''; } },
    RTCPeerConnection: PC, RTCSessionDescription: wrtc.RTCSessionDescription, RTCIceCandidate: wrtc.RTCIceCandidate,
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
  console.log('net.js tests done, failures:', fails);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message); process.exit(1); });
