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
PY
touch web/.nojekyll
