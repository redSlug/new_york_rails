#!/bin/sh
# Exports the Web build to web/ and gives it the short home-screen name "NY Rails".
# Godot's exporter has no option for that, so patch the generated files afterwards.
set -e
cd "$(dirname "$0")/.."
NAME="NY Rails"
mkdir -p web
godot --headless --path . --export-release Web web/index.html
python3 - "$NAME" <<'PY'
import json, sys
name = sys.argv[1]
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
with open("web/index.html", "w") as f:
    f.write(html)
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
with open("web/index.service.worker.js", "w") as f:
    f.write(sw)
PY
touch web/.nojekyll
