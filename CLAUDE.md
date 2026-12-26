# New York Rails

A train-route-building board game set in New York City neighborhoods. You play against 1–4 bots. Built with Godot 4 (4.7.2). Runs on desktop and as a web app / PWA on phones.

## Commits

- After every commit, state the commit hash (short form, with the subject) in your reply, so it can be checked against the version running in the app.

## Run and test

- Run: `./play.sh` (or `godot --path .`). The game starts fullscreen on desktop (F11 toggles). In the Godot editor, turn off "Embed Game on Next Play" so F5 opens a real window.
- Tests: `godot --headless --path . --script tests/run_tests.gd`, and `godot --headless --path . --script tests/test_online.gd` for online play (two game screens linked by a stand-in for the browser connection), and `godot --headless --path . --script tests/test_phone.gd` for the phone layout (ticket picker in the bar, Build before claiming, ticket focus, double-tap zoom, names beside their stops). Run `godot --headless --path . --import` once after adding new `class_name` scripts. They cover the rules engine, check the map for crossing or overlapping routes, and simulate 30 full five-bot games.

## Layout

- `core/map_data.gd`: neighborhoods on a subway-map-style schematic grid, and tickets. Routes are generated so they never cross or overlap; tests enforce it.
- `core/subway_board.gd`: the NYC Subway board. Generated from the MTA's free GTFS schedule by `tools/subway/build_subway_board.py` (see its docstring); don't edit it by hand. Its routes follow real track through the stations between stops (`path`, `stops`), use six real line colors plus gray (`colors`), and only `major` stops are named until you zoom in. The setup screen picks the board from one "Board" dropdown; the original five-borough New York City board (`MapData.NYC`) is the default and comes first, so players who started on it keep it.
- `core/subway_mini_board.gd`: "NYC Subway Mini", a hand-written 29-stop phone version of the subway board on a diagram with straight track (some gray links aren't real lines). It follows the same no-crossing-overlap checks as the neighborhood boards.
- Boards too busy for a phone have `"phone_unfriendly": true` in `MapData.BOARDS`, and the Board dropdown adds "(not mobile friendly)" to their names. The ones without it have 29 stops.
- `core/game_state.gd`: the rules engine. No UI code.
- `core/bot.gd`: bot AI and the bot levels (easy, regular, medium, hard). Regular is the original bot and is what a player without a `level` key plays; the others are in `core/bot_levels.gd`. Each bot has its own level: tap its chip on the setup screen to step it up (Hard goes back to Easy). The levels are saved as `[player] bot_levels` (one per bot, in seat order); an older single `[player] bot_level` becomes the first bot's.
- `tools/compare_bot_levels.gd`: plays the levels against each other headless and prints win rates (`godot --headless --script tools/compare_bot_levels.gd -- --seeds=20`).
- `core/high_score.gd`: leaderboard and screen time, saved in `user://highscore.cfg` (`ConfigFile`): `[player]` name, `[stats]` total seconds plus a log of `[unix time, seconds]` per quarter hour of play (kept 30 days), `[board]` top 10 per number of bots. Play time is counted by `_tick_clock` in `main.gd` only while a game is on screen (not with the phone locked or the app in the background), and is logged every 15 seconds, so it lands on the day it was played and unfinished and online games count too.
- `core/play_nudges.gd`: break nudges by today's play time: quiet notes at 20, 40 and 55 minutes, then a break screen at 60, 75 and 90 minutes and every 15 minutes after, whose "Keep playing" waits a little longer each time (up to 20 seconds). The latest nudge shown today is saved in `[nudges]` of `user://highscore.cfg`, so a reload doesn't repeat it.
- `core/nyc_facts.gd`: the 48 New York facts on the game-over screen (a subway-sign card: headline, detail, a "Next stop" thing to go do that works from anywhere, and a Wikipedia link). Each was checked against its Wikipedia page; keep it that way when adding one. `NycFacts.pick()` never repeats the last one (saved as `[facts] last` in `user://highscore.cfg`), and `main.gd` keeps the pick in `game_over_fact` so a resize shows the same fact. The back of the card has "View route map" (the finished board alone, with ✕ to return) beside "View score details" (the per-player score breakdown, no map, printed on the same card back by `scenes/match_review.gd`).
- `core/saved_game.gd`: the game in progress, in `user://savegame.dat`, so it survives the phone dropping the page. It also keeps the two ends of each claimed route, so a save from an older build still loads after a map changes.
- `core/save_migration.gd`: matches an older save up with today's maps. When you add, move or rename a neighborhood on an existing board, add old names to `RENAMED_CITIES`; saves from before version 2 also need the board's old city table there (see `BROOKLYN_CITIES_V1`), because they only kept route numbers.
- `scenes/main.gd`, `scenes/map_view.gd`: the UI. The new-game screen (`_build_setup`) has a light and a dark look (`LOOKS`, saved as `[settings] look`), drawn over `scenes/setup_backdrop.gd`, with the logo drawn by `scenes/rails_logo.gd` (no box around it). Tap a bot chip there to change that bot's level. "Best pair" deals a good opening pair; tapping it again deals another. The board always starts on New York City when the page opens; only the dropdown changes it (a resumed or joined game on another board doesn't).

## Phone / web

- `tools/export_web.sh` exports to `web/` (needs the 4.7.2 export templates) and sets the home-screen name to "NY Rails". A GitHub Action (`.github/workflows/deploy-web.yml`, needs the `PLAY_DEPLOY_KEY` secret) publishes it to https://redslug.github.io/new_york_rails_play/ on every push to `main`.
- Windows under 1000 px wide get the phone layout: map fills the screen, buttons down the right edge, pinch to zoom.
- In a game on a phone, "Map only" is the last button in the right-hand column, at the bottom of the screen with a gap above it, so it isn't mistaken for the bot-moves button. That button shows the last bot move, with a colored square per card drawn (gray with ? for a blind draw); the list of bot moves stays closed until it is tapped and starts closed every game. Tapping your own player shows your last few turns (`my_log`, kept apart from `bot_log`, which the host sends in online play).
- It is meant to be installed from the browser's "Add to Home screen" so it runs fullscreen and landscape. The web menu says so and has no Full screen button.
- The web version keeps scores and screen time per browser.
- Online play with a friend (web only): "Invite a friend" on the new-game screen gives a link (`?room=CODE`); opening it joins the game straight away. `tools/web/net.js` does the connection with PeerJS (vendored `tools/web/peerjs.min.js`, 1.5.4, MIT): PeerJS's free public server introduces the two browsers, then they talk directly over WebRTC. `scenes/online.gd` is the Godot side, `core/net_codec.gd` the message format. The host's browser plays any bots; after every move the mover sends the whole game (`GameState.to_dict`), so there's no move-by-move protocol to keep in step. Online games aren't saved or put on the leaderboard. A phone page that comes back from another app may hold a dead link to the PeerJS server that still looks open, so `net.js` makes a fresh one (same room code) whenever the page was hidden 2 s or more or the network changed; a friend re-knocks if a knock gets no answer in 10 s and waits up to 3 minutes; the host lets a newer knock replace one that never opened. If the host's game answers but the link doesn't open within 10 s (or fails), the friend starts a fresh link, up to 3 tries, then says the two devices couldn't connect instead of staying on "Joining"; the friend's dialog also says when the host's game hasn't answered yet. PeerJS's own free TURN relay (turn.peerjs.com) is listed in `net.js` next to STUN, because giving PeerJS an ICE list replaces its built-in one. On phones and tablets, "Join with a code" types into a plain web text box pinned to the top of the visible screen (`nyrNet.askCode`), because in landscape the keyboard covers a box drawn by the game. Test with `tools/web/test/net_test.js` (see its header).
- TURN relay for players on strict networks: Metered (metered.ca, free plan), the same as the Tiles app. The deploy workflow passes the `TURN_SERVER_USERNAME` and `TURN_SERVER_CREDENTIAL` repo secrets to `tools/export_web.sh`, which writes them into `web/net.js`. Without them online play still works on most networks.
- Updates reach installed copies by themselves. The service worker asks the network first, so a fresh launch always gets the newest deploy. For a copy the phone keeps open in memory, `scenes/update_check.gd` compares `version.json` (written by `tools/export_web.sh`) with `Version.BUILD`: between games it reloads into the new build when the app is opened or brought back, and otherwise the new-game and game-over screens show a "New version ready" button. It never reloads mid-game.

## Not implemented yet

Double routes, undo, sound, and visual polish.

## Nice to have

- Export and import the leaderboard, so scores can move between devices.
