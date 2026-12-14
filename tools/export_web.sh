#!/bin/sh
# Exports the Web build to web/ and gives it the short home-screen name "NY Rails".
# Godot's exporter has no option for that, so patch the generated files afterwards.
set -e
cd "$(dirname "$0")/.."
NAME="NY Rails"
mkdir -p web
godot --headless --path . --export-release Web web/index.html
ENGINE_VERSION="$(godot --version | cut -d. -f1-3)" python3 - "$NAME" <<'PY'
import json, os, re, sys
name = sys.argv[1]
engine_version = os.environ["ENGINE_VERSION"]
# Android: the manifest's short_name is the label under the icon
with open("web/index.manifest.json") as f:
    manifest = json.load(f)
manifest["short_name"] = name
with open("web/index.manifest.json", "w") as f:
    json.dump(manifest, f, separators=(",", ":"))
# iOS: the label comes from this meta tag (otherwise the page title, "New York Rails")
with open("web/index.html") as f:
    html = f.read()
html = html.replace('initial-scale=1.0"', 'initial-scale=1.0, viewport-fit=cover"', 1)  # draw edge to edge; the game keeps clear of the notch itself
tags = '<meta name="apple-mobile-web-app-title" content="%s">\n\t\t<meta name="application-name" content="%s">\n\t\t<meta name="apple-mobile-web-app-capable" content="yes">\n\t\t' % (name, name)
marker = "<title>"
assert marker in html
html = html.replace(marker, tags + marker, 1)
# Online play (tools/web/net.js) runs as plain page scripts next to the engine. The TURN relay login comes from the
# environment (GitHub secrets in the deploy workflow), the way the Tiles app does it; without it, play still works on
# most networks, just with no relay to fall back on.
assert "</head>" in html
# ?v=build: the service worker leaves these two to the browser's own cache, so name the build to get the matching copy
build = re.search(r'const BUILD := "(.*)"', open("core/version.gd").read()).group(1)
html = html.replace("</head>", '\t<script src="peerjs.min.js?v=%s"></script>\n\t\t<script src="net.js?v=%s"></script>\n\t</head>' % (build, build), 1)
with open("web/index.html", "w") as f:
    f.write(html)
import shutil
shutil.copy("tools/web/peerjs.min.js", "web/peerjs.min.js")
with open("tools/web/net.js") as f:
    net = f.read()
for key in ["TURN_USERNAME", "TURN_CREDENTIAL"]:
    value = os.environ.get(key, "")
    assert "'" not in value and "\\" not in value and "\n" not in value, key + " has a character that can't go in the script"
    net = net.replace("'__%s__'" % key, "'%s'" % value, 1)
with open("web/net.js", "w") as f:
    f.write(net)
# Godot's service worker serves its cached game files first, so an installed app keeps running an old
# build until every window is closed. Make it ask the network first (revalidating, so an unchanged
# file costs only a 304) and use the cache only when offline; and let a new worker take over at once.
with open("web/index.service.worker.js") as f:
    sw = f.read()
def patch(old, new):
    global sw
    assert old in sw, old
    sw = sw.replace(old, new, 1)
patch("let response = await event.preloadResponse;", "let response = null;  // patched: no navigation preload, it can come from the HTTP cache")
patch("response = await self.fetch(event.request);", "response = await self.fetch(event.request, {cache: 'no-cache'});  // patched: always revalidate")
patch("let cached = await cache.match(event.request);", "try {\n\t\t\t\t\treturn await fetchAndCache(event, cache, isCacheable);  // patched: network first\n\t\t\t\t} catch (e) { /* offline: fall back to the cache below */ }\n\t\t\t\tlet cached = await cache.match(event.request);")
patch("event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));", "self.skipWaiting();  // patched: a new version takes over without waiting for old windows to close\n\tevent.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));")
patch("event.waitUntil(caches.keys().then(", "event.waitUntil(self.clients.claim());  // patched\n\tevent.waitUntil(caches.keys().then(")
# The engine (index.wasm, ~10 MB over the wire) only changes with the Godot version, but the host re-stamps every
# file on each deploy, so without this the phone downloads it again after every deploy. Keep it in a cache of its own,
# named after the Godot version, that survives the per-deploy cache rotation.
patch("const isCacheable = ", """if (local === 'index.wasm') {  // patched: the engine is cached until the Godot version changes
			event.respondWith((async () => {
				const engine = await caches.open('engine-' + ENGINE_VERSION);
				const hit = await engine.match(event.request);
				if (hit) {
					return hit;
				}
				const response = await fetch(event.request);
				if (response.ok) {
					await engine.put(event.request, response.clone());
				}
				return response;
			})());
			return;
		}
		const isCacheable = """)
patch("FULL_CACHE.map((name) => cache.match(name))", "FULL_CACHE.filter((name) => name !== 'index.wasm').map((name) => cache.match(name))")  # the engine lives in its own cache now
patch("const CACHE_PREFIX =", "const ENGINE_VERSION = '%s';  // patched\nconst CACHE_PREFIX =" % engine_version)
with open("web/index.service.worker.js", "w") as f:
    f.write(sw)
PY
# version.json: the build that was just exported, which a running copy of the game checks to notice a newer
# deploy (scenes/update_check.gd). The service worker never caches it.
BUILD="$(sed -n 's/^const BUILD := "\(.*\)"/\1/p' core/version.gd)"
printf '{"build":"%s"}\n' "$BUILD" > web/version.json
touch web/.nojekyll
