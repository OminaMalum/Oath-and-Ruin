# PactFall

A third person fantasy MOBA. Three champions a side, one lane, two flanks, and a
bound Colossus in the court. Break the enemy Oathstone. A match takes about
twelve minutes against bots.

Godot 4.7.2, typed GDScript. Open the folder in the editor and press play.

## Controls

| Key | What it does |
| --- | --- |
| W A S D, mouse | Move and aim |
| Left mouse | Basic attack |
| Q E F R | Abilities. Hold to aim, release to cast. Right mouse cancels |
| 1 2 3 | Swear a vow when one is offered |
| T | Return home |
| Tab | Scoreboard |
| Esc | Pause and settings |

## How the code is laid out

- `sim/` is the match as plain data. It steps 60 times a second, never touches a
  node, and tells the rest of the game what happened through one signal.
  People, bots and (later) network clients all drive it with the same `Command`.
  - `kits.gd` holds every champion, unit and vow. Tune numbers here.
  - `field.gd` holds the shape of the arena. The art is built from these numbers.
- `view/` draws it: `battle.gd` (camera, input, events), `stage.gd` (the arena),
  `figure.gd` and `posture.gd` (animation), `fx.gd`, `sounds.gd`.
- `ui/` is the interface. `look.gd` has the colours, fonts and drawing helpers.
- `main.gd` is the menu, settings, pause and results.
- `tools/` builds assets and checks the game. It is not exported.

## Checks

```
godot --headless --path . -s tools/tests.gd              # the rules
godot --headless --path . -s tools/soak.gd -- 8          # eight whole bot matches
godot --path . --fixed-fps 60 -s tools/input_check.gd    # menu, keys, pause, results
godot --path . -s tools/play_shots.gd -- out=DIR champ=thornwright until=heartseeker
```

Judge art from `play_shots.gd`, which is the player's own view, not from close ups.

## Rules we keep

No generative AI art. Everything outside our own work is in `docs/ASSET_MANIFEST.csv`
with its licence. Teams are teal and scarlet, and those two colours are kept for teams.
