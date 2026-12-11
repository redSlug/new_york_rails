# Board playtesting

Run the rules suite first. It checks map connectivity and track clearance, ticket supply for full games, board-specific saves and scores, and six-train claims on Brooklyn.

```sh
godot --headless --import
godot --headless --script tests/run_tests.gd
```

Run the evaluator from the repository root. It uses the production rules and bots. Output is one JSON record per board or test group. It uses the same numbered seeds for each board so results can be compared.

```sh
godot --headless --script tools/evaluate_boards.gd
godot --headless --script tools/evaluate_boards.gd -- --board=brooklyn --seeds=60
godot --headless --script tools/evaluate_boards.gd -- --opening=random --seeds=30
```

The default is 30 games per board, per player count (two through five), per opening type. In random games, all seats follow the normal bot choices. In assisted games, seat zero keeps the recommended starting pair and then plays as a bot. Use the assisted results to check the feature and compare the variety of suggested pairs. Seat-zero scores from assisted games are unsuitable as a seat-balance comparison.

## What to review

- **Openings.** The evaluator counts possible three-ticket deals with at least two shared train spaces on a cheapest pair of paths. It also counts how often assisted play repeats its most common recommended pair. Compare the geographic spread of viable openings and check that five players can each receive three tickets with enough left for later draws.
- **Blocking and detours.** The one-track test reports how many eligible tickets become impossible when one track is claimed on an otherwise empty board. In full games, it reports held tickets with no remaining path through owned and unclaimed track. Play the worst chokepoints by hand to see whether nearby alternatives still offer reasonable plans.
- **Pace and contention.** Compare median and 90th-percentile table turns, tickets completed, track claimed, passes, and games hitting the turn cap at each player count. Different layouts can favor a shorter or more contested game. Investigate repeated cap finishes, a single track stranding at least 20% of eligible tickets, or five-player games averaging under 50% of held tickets completed or over one third blocked.
- **Human checks.** Try two-player and five-player games on each candidate. Check that players can find both ends of a ticket on a phone, keep track of long claims, and adapt after an opponent blocks their first plan. The simulations measure bot behavior. The human tests determine whether the decisions feel worthwhile.

## Brooklyn release check

Brooklyn has 35 stops, 81 tracks, and 60 eligible tickets. Its six-train routes are Navy Yard–Greenpoint and Cypress Hills–East New York. Blocking either one on an empty board leaves a path for every eligible ticket.

The release check ran 744 distinct configurations across the four boards and two to five players. It used 30 seeds per player count for each board's random openings, 30 for Brooklyn's assisted openings, and 12 for the other boards' assisted openings. No game hit the turn cap.

| Board | Median turns at five players | Held tickets completed | Held tickets blocked |
| --- | ---: | ---: | ---: |
| NYC | 130 | 60.9% | 25.7% |
| Manhattan | 104.5 | 53.3% | 29.9% |
| NY State | 119 | 65.1% | 15.4% |
| Brooklyn | 148 | 78.9% | 6.3% |

These are random-opening bot results. Brooklyn games ran longer and provided more viable detours in this sample.
