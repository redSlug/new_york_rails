# New York Rails

A train-route-building board game set in New York City neighborhoods. You play against 1–4 bots. Built with Godot 4.

## Run

```
godot --path /Users/bd/Development/new_york_rails
```

or `./play.sh`. The game starts fullscreen (F11 toggles). If you press F5 in the Godot editor, turn off "Embed Game on Next Play" so it opens as a real window; the embedded view is small and ignores fullscreen.

## How to play

- Pick how many computer opponents (1–4) on the start screen. **Restart game** brings it back.
- Each player starts with more trains when fewer play (40 with 2 players down to 30 with 5), so the board fills up about the same.
- Map controls: mouse wheel, pinch, or the +/−/Fit buttons to zoom; drag to pan; click a route to claim it.
- You start with 3 destination tickets and must keep at least 2.
- On your turn, do one of:
  - **Draw cards:** two cards, from the face-up market or the deck. A face-up wild counts as your whole turn.
  - **Claim a route:** click it on the map. You need enough cards of its color (wilds substitute, and the game asks before spending any). On a gray route you pick which color to pay with.
  - **Draw tickets:** take 3, keep at least 1.
- The game ends once someone has 2 or fewer trains; everyone then gets one last turn.
- Scoring: route points, plus finished tickets, minus unfinished tickets, plus 10 for the longest path.

## Tests

```
godot --headless --path . --import          # once, after adding new class_name scripts
godot --headless --path . --script tests/run_tests.gd
```

Covers the rules engine, checks the map for crossing/overlapping routes, and simulates 30 full five-bot games.

## Layout

- `core/map_data.gd`: neighborhoods placed on a subway-map-style schematic grid, and tickets. Routes are generated so they never cross or overlap; tests enforce it. Edit the city list to change the map.
- `core/game_state.gd`: the rules engine. No UI code.
- `core/bot.gd`: bot AI.
- `scenes/main.gd`, `scenes/map_view.gd`: the UI.
- `tests/run_tests.gd`: headless tests.

## Not implemented yet

Double routes, undo, sound, and visual polish.

## To do

- Cache-busting web deploys: give each exported build new file names so browsers never show a stale copy (right now a hard refresh may be needed after an update).

## Nice to have

- Export and import the leaderboard, so scores can move between devices (the web version keeps them per browser).

## Phone / web

- Runs in a browser: `tools/export_web.sh` exports to `web/` (needs the 4.7.2 export templates) and sets the home-screen name to "NY Rails". Published at https://redslug.github.io/new_york_rails_play/ by a GitHub Action on every push to `main` (`.github/workflows/deploy-web.yml`; needs the `PLAY_DEPLOY_KEY` secret).
- Windows under 1000 px wide get the phone layout: map fills the screen, buttons down the right edge, pinch to zoom.
- On a phone, use the browser menu → "Add to Home screen" / "Install app", then open it from the icon: it runs fullscreen and landscape with no browser bar (it is a PWA). The web menu has a note suggesting this and no Full screen button (F11 still toggles on desktop).
