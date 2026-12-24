# The champion standard

The Oathwarden sets the bar. No champion ships below it. Colors, light, references
and how each champion should feel to play are in `STYLE.md`.

Look at every change in this order. If a champion fails the first view, the
others do not matter yet.

1. **Play size.** `tools/play_shots.gd`, or the small figure on the right of the
   turntable. The champion is about 175 pixels tall with their back to you.
2. **Turntable.** `godot --path . -s tools/turntable.gd -- <name> <file.jpg>`
   gives front, three quarters, side and back in one picture.
3. **Menu close up.** The only place a face or a buckle is seen.

## What a champion must have

| # | Rule | How the Oathwarden does it |
|---|------|------|
| 1 | One outline nobody else has, readable as a black shape | A slab of iron as long as he is tall, wide shoulders, a mane and a torn cloak |
| 2 | A back designed first: team color, a border, and the PactFall mark | A bordered cape with a large gold mark and a fur collar (`f.emblem()`) |
| 3 | At least five materials, with light and dark next to each other | Soot black iron, bright cutting edge, mail, bronze, brocade, fur, leather |
| 4 | Layers that overlap the way they would be worn | Mail, then plate, then faulds and tassets, then cloth, then fur |
| 5 | No open tubes, no floating parts, no gap at a bent joint | Mail under every joint, closed domes at shoulder, elbow and knee |
| 6 | Shaped forms, not cylinders | Narrow waist, keel and flutes on the chest, a real calf on the greave |
| 7 | An edge on everything: a rolled rim, a seam or a border | Gold rims from `f.plate(rim=...)` |
| 8 | Something that moves by itself | Cape, two tabards |
| 9 | Team color in at least three places, front and back. Never the other team's color | Mane, tabard, cape, keyhole |
| 10 | A face rule: hidden face with lit eyes under a helm or hood, a real face on a bare head | Visor with two lit slits |
| 11 | Its own baked textures: soft shadow where things meet, edges worn bright, dirt in the corners | `finish()` in forge.py calls bake.py and writes `<name>_mask.png` and `<name>_nrm.png` |
| 12 | Ornament on every border: embroidery on cloth, engraving on metal, and the emblem on the back | `etch=` and `band=` on sheet, plate and shell; `f.emblem()` |
| 13 | Hair, fur and feathers are strands, never a slab | 330 plume strands, 620 fur strands |
| 14 | Nothing pokes through in the fighting stance, seen from behind | `slim_legs()` thins legs under a robe. Never delete them: the robe lifts at a run |
| 15 | Under 130,000 triangles before level of detail | 119,000. The other five are 32,000 to 65,000 |

## How a champion moves

- Gather, hang, snap, run past the target, settle. The body leads and the weapon arrives late.
- Heavy weapons are slow to start and hard to stop. Light ones hop, spin and flip.
- Each champion has a stance, a way to carry the weapon at a run, and a chain of basic attacks.
- Nothing may play like another game's hero. The Oathwarden is a gaoler with the last plank
  of a door for a sword: no crown, no shining plate, no stance swapping, no blade storm, no uppercut.

## Where the roster stands

All six are on baked textures with ornament, wear and an emblem on the back.

| Champion | What would lift it further |
|---|---|
| Oathwarden | He is the bar now: doors with straps and locks, jointed fingers, a third swing you can see land. Next: heavier folds in the cape |
| Ruinscribe | Strand hair, a patterned bodice |
| Thornwright | Carving on the bow, boots of our own instead of the outfit's |
| Lanternkeeper | Hands and a finer beard |
| Ashrunner | More shape in the hood from the side |
| Chainbound | Strand hair, a pattern on the trousers |

This is a judgement made from the pictures above, not a measured score. Update
the table when a champion changes.
