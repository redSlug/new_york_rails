#!/bin/sh
# Runs the game as its own fullscreen window (the editor's embedded game view ignores fullscreen).
exec godot --path "$(dirname "$0")"
