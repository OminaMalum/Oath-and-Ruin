# The champion standard

The Oathwarden sets the bar. No champion ships below it.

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
| 1 | One outline nobody else has, readable as a black shape | Tall plume, wide domed shoulders, shield and long cape |
| 2 | A back designed first: team color, a border, and the PactFall mark | A bordered cape with a large gold mark and a fur collar (`mark()` in figures.py) |
| 3 | At least five materials, with light and dark next to each other | Bright steel, dark steel, mail, gold, brocade, fur, leather |
| 4 | Layers that overlap the way they would be worn | Mail, then plate, then faulds and tassets, then cloth, then fur |
| 5 | No open tubes, no floating parts, no gap at a bent joint | Mail under every joint, closed domes at shoulder, elbow and knee |
| 6 | Shaped forms, not cylinders | Narrow waist, keel and flutes on the chest, a real calf on the greave |
| 7 | An edge on everything: a rolled rim, a seam or a border | Gold rims from `f.plate(rim=...)` |
| 8 | Something that moves by itself | Cape, two tabards |
| 9 | Team color in at least three places, front and back. Never the other team's color | Plume, tabard, shield, cape |
| 10 | A face rule: hidden face with lit eyes under a helm or hood, a real face on a bare head | Visor with two lit slits |
| 11 | Under 80,000 triangles before level of detail | 72,000 |

## Where the roster stands

| Champion | Meets the bar | Still to do |
|---|---|---|
| Oathwarden | Yes, sets it | Shield straps on the inside |
| Ruinscribe | 1, 2, 4, 5, 7 to 11 | Material contrast (3): the coat is one violet field. Shaped sleeves (6) |
| Thornwright | 1 to 5, 7 to 11 | The quiver hides half the back (2); trousers are plain (6) |
| Lanternkeeper | 1, 2, 4, 5, 7 to 11 | Robe is plain and pale (3); beard and hands need shape (6) |
| Ashrunner | 1, 2, 4, 5, 7 to 11 | Richer jerkin (3), shaped cowl (6) |
| Chainbound | 1 to 5, 7 to 11 | Bare arm and hair need shape (6) |

This is a judgement made from the pictures above, not a measured score. Update
the table when a champion changes.
