# PactFall

A third person fantasy MOBA. Three champions a side, one lane, two flanks, and a
bound Colossus in the court. Break the enemy Oathstone. A match takes about
twelve minutes against bots. Six champions: Oathwarden (frontline), Ruinscribe
(spellcaster), Thornwright (marksman), Lanternkeeper (support),
Ashrunner (duelist) and Chainbound (catcher). No champion appears on both sides.

Godot 4.7.2, typed GDScript. Open the folder in the editor and press play.

## Controls

| Key | Controller | What it does |
| --- | --- | --- |
| W A S D, mouse | Left stick, right stick | Move and aim |
| Left mouse | RT | Basic attack |
| Q E F R | LB RB A LT | Abilities. Hold to aim, release to cast. Right mouse (or B) cancels |
| 1 2 3 | Direction pad left, up, right | Swear a vow when one is offered |
| G | R3 | Call your allies to the spot, or the enemy, you aim at |
| V | L3 | Call your allies back |
| T | Direction pad down | Return home |
| Tab | View | Scoreboard |
| Esc | Menu | Pause and settings |

Every key can be changed in Settings.

## What happens in a match

- Out of a fight champions break into a run, fastest when leaving home.
- A kill or an assist halves the wait on your abilities and gives some health and speed.
- At levels 2, 5 and 9 you swear a vow: a power and its price. Level 2 offers three general
  vows, level 5 adds your champion's own two, each of which changes an ability, and level 9
  offers great vows, one of them your champion's alone.
- Killing champions or breaking a tower sends your soldiers down the lane faster for a while.
- An ember falls on one flank, then the other, about every two minutes. Hold its circle with no enemy in
  it and your whole team hits harder and gets abilities back sooner for 45 seconds.
- Towers are braced for the first three minutes and take little damage until then.
- After a fall you rise at your own outer tower while it stands and no enemy is near it. Every tower you lose shortens the wait.
- The Bound Colossus wakes in the court. Whoever breaks it sends it down the lane,
  and its health and goal stay on screen while it marches.

Settings has a field of view slider and one that makes everything on screen in a match
larger or smaller. It can also show the frame rate, and steps the graphics down by itself if the game runs slowly.
The results screen has a match story: the moments that turned the match, in order.
The pause screen lists your champion's abilities and the vows you swore.

"Practice" on the menu puts any champion at full strength in front of three targets.
"Watch a match" on the menu lets the bots play while the camera follows the fight.
1 to 6 or the arrow keys pick a champion, and Space hands the camera back.

## How the code is laid out

- `sim/` is the match as plain data. It steps 60 times a second, never touches a
  node, and tells the rest of the game what happened through one signal.
  People, bots and (later) network clients all drive it with the same `Command`.
  - `kits.gd` holds every champion, unit and vow. Tune numbers here.
  - `bot.gd` plays a champion through the same commands a person uses.
  - `field.gd` holds the shape of the arena. The art is built from these numbers.
- `view/` draws it: `battle.gd` (camera, input, events), `stage.gd` (the arena),
  `figure.gd` and `posture.gd` (animation), `watcher.gd` (watching the bots), `opening.gd` (the shots before a match),
  `fx.gd`, `sounds.gd`, `music.gd`, `collapse.gd` and `ring_fall.gd` (a tower and an Oathstone coming down).
- `ui/` is the interface. `look.gd` has the colours, fonts and drawing helpers.
- `main.gd` is the menu, settings, pause and results.
  Every champion's moves are posed by hand in `tools/moves.gd`, in time with the
  ability's windup, and baked by `tools/smith.gd`. If a windup changes, change the move.
- `tools/` builds assets and checks the game. It is not exported.

## Checks

```
godot --headless --path . -s tools/tests.gd              # the rules
godot --headless --path . -s tools/soak.gd -- 8          # eight whole bot matches
godot --path . --fixed-fps 60 -s tools/input_check.gd    # menu, keys, pause, results
godot --headless --path . --fixed-fps 30 -s tools/full_match.gd -- 1 lanternkeeper   # one match through the real game
godot --headless --path . -s tools/smith.gd -- ashrunner  # bake the moves again after editing moves.gd
godot --headless --path . -s tools/shades.gd               # light shadow bodies, again after any change to a figure
godot --path . -s tools/play_shots.gd -- out=DIR champ=thornwright until=heartseeker
```

Judge art from `play_shots.gd`, which is the player's own view, not from close ups.

## Rules we keep

No generative AI art. Everything outside our own work is in `docs/ASSET_MANIFEST.csv`
with its licence. Teams are teal and scarlet, and those two colours are kept for teams.
