# The PactFall style

Read this before any change to how the game looks, sounds or feels. It is short
on purpose. How a champion is built is in `CHAMPION_STANDARD.md`.

## In one line

An old oath in a ruined hall, late in the year: warm stone, black iron, and
magic that looks like something written, lit or forged. Never neon.

## Colors

| Use | Color | Where it lives |
|---|---|---|
| The world | Warm grey stone, moss, amber leaves | `view/stage.gd` |
| Your side | Teal | `Look.OATH` |
| Their side | Orange red | `Look.RUIN` |
| The oath itself: titles, marks, rewards | Old gold | `Look.GOLD` |
| The wild and the neutral | Violet | `Look.WILD` |
| Words and panels | Ivory on ink | `Look.IVORY`, `Look.INK` |

Each champion adds one hue of their own, for their magic only (`HUE` in
`view/battle.gd`). Nothing else gets a new color. Red and blue never touch.

## Light

One low sun with long shadows, a soft sky fill, and fire. Day, dusk and night are
the same sun at a new angle (`HOURS` in `view/stage.gd`). Brightness means
"look here", so only magic, fire and hits may outshine the sunlit stone.

## Letters

Forum for titles, Atkinson Hyperlegible for everything you have to read. Big, few
words, full sentences.

## Not wanted

- A plain box, tube or flat plane that the player can recognise as one
- Effects that could belong to any game: round glowing balls, clean rings alone, lightning noodles
- A white screen, or anything bright right before the lens
- Weapons that float, skate or pass through a body
- A hit you cannot hear, see and feel in the same moment
- Art, music or voices from generative AI
- A dodge or guard that every champion shares
- Another game's hero

## What we take from each reference

Look and compare only. No picture, model, sound or move is ever copied.

| Reference | Taken | Left alone |
|---|---|---|
| Elden Ring, Sekiro | Weight: the long gather, the sudden blow, the stop when it lands | Their moves, bosses, look and interface |
| Berserk | How large the sword is next to the man | The man, the sword's shape, the gore |
| Baldur's Gate 3 | How rich cloth, metal and leather look up close | Its people and places |
| SMITE | How fast you can read a fight from behind the shoulder | Its gods. The Oathwarden must never recall King Arthur, there or in Predecessor |

## How each champion should feel to play

| Champion | You should feel | So never |
|---|---|---|
| Oathwarden | Like a door nobody gets through. Every swing is a decision, and the ground agrees with it | Quick, nimble or shining |
| Ruinscribe | Like the cleverest person in the room, two sentences ahead | Throwing balls of light |
| Thornwright | Light on your feet and patient, until the one arrow that counts | Rooted to the spot |
| Lanternkeeper | Warm and steady. People live because you stood there | A weak fighter waiting to heal |
| Ashrunner | Already behind them. Quick, rude and gone | Trading blows face to face |
| Chainbound | Like you decide where everyone stands | Hitting from afar without moving anyone |

## How a change is made

1. Film it first, at play size, in motion.
2. Name what is wrong in words of feel: "the doors look like cardboard", not "add detail".
3. Fix the single weakest thing. One change at a time.
4. Film the same moment again and put the two side by side. Keep it only if it is better.
5. Go to the next weakest thing.
