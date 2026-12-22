"""Draws every icon in the game as an SVG: python3 tools/art/icons.py
Hand written shapes on a 96 px square, one ivory tone, so they tint cleanly."""
import math, os

OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/icons")
I = "#f4ead2"


def p(d, w=0, fill=True, o=1.0):
    return f'<path d="{d}" fill="{I if fill else "none"}" stroke="{I if w else "none"}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}"/>'


def c(x, y, r, w=0, o=1.0):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{"none" if w else I}" stroke="{I if w else "none"}" stroke-width="{w}" opacity="{o}"/>'


def g(inner, t):
    return f'<g transform="{t}">{inner}</g>'


def ray(n, r0, r1, w, off=0.0, x=48, y=48):
    s = ""
    for i in range(n):
        a = math.tau * i / n + off
        s += p(f"M{x+r0*math.cos(a):.1f} {y+r0*math.sin(a):.1f}L{x+r1*math.cos(a):.1f} {y+r1*math.sin(a):.1f}", w, False)
    return s


def star(n, r0, r1, x=48, y=48, off=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        a = off + math.pi * i / n
        r = r1 if i % 2 == 0 else r0
        pts.append(f"{x+r*math.cos(a):.1f} {y+r*math.sin(a):.1f}")
    return p("M" + "L".join(pts) + "Z")


SHIELD = "M48 12L78 22V46C78 66 64 78 48 86C32 78 18 66 18 46V22Z"
ARROW = p("M22 74L66 30", 6, False) + p("M80 16L54 24L72 42Z") + p("M22 74L16 60M22 74L36 80M30 66L24 52M30 66L44 72", 5, False)
FLAME = "M48 10C54 26 74 36 74 58C74 74 62 86 48 86C34 86 22 74 22 58C22 46 30 40 34 30C38 38 42 40 44 42C48 32 46 20 48 10Z"

ICONS = {
    # Oathwarden
    "mace": g(p("M44 46H52V90H44Z") + c(48, 28, 13) + "".join(g(p("M44 16L48 4L52 16Z"), f"rotate({a} 48 28)") for a in range(0, 360, 60)), "rotate(38 48 48)"),
    "shield_rush": g(p(SHIELD), "translate(26 8) scale(.78)") + p("M8 30H26M4 48H24M10 66H28", 6, False),
    "warding_stand": p(SHIELD, 6, False) + p("M48 28L62 34V47C62 57 56 64 48 68C40 64 34 57 34 47V34Z"),
    "judgement": p("M20 14C58 16 82 42 84 78C70 56 48 38 20 14Z") + p("M14 34C40 40 58 58 62 86C50 66 34 50 14 34Z", 0, True, .7) + p("M70 86H90", 5, False),
    "unbroken_oath": star(8, 14, 30, 48, 40) + p("M12 80C24 70 72 70 84 80", 6, False) + p("M24 90C34 84 62 84 72 90", 5, False),
    # Ruinscribe
    "arcane_bolt": c(62, 34, 16) + p("M50 46L14 82L42 38Z", 0, True, .75) + p("M58 50L34 84L66 48Z", 0, True, .55),
    "binding_glyph": c(48, 48, 36, 5) + p("M48 18L70 48L48 78L26 48Z", 5, False) + p("M48 32V64M37 48H59", 5, False) + ray(4, 36, 45, 6, .785),
    "unmaking_lance": p("M6 90L58 26L70 38Z") + p("M88 8L56 22L74 40Z") + p("M22 40C34 52 44 62 56 74", 5, False, .8) + p("M34 26C46 38 58 50 70 62", 5, False, .8),
    "fold_step": p("M30 12L46 26V84L30 70Z", 0, True, .5) + p("M66 12L50 26V84L66 70Z") + p("M8 48H22M14 40L22 48L14 56M74 48H90M82 40L90 48L82 56", 5, False),
    "unmaking_word": c(48, 48, 38, 4) + star(4, 9, 32) + c(48, 48, 22, 4) + ray(8, 38, 45, 5),
    # Thornwright
    "longbow": ARROW,
    "heartseeker": p("M48 84C20 62 12 48 12 34C12 20 22 14 32 14C40 14 46 20 48 26C50 20 56 14 64 14C74 14 84 20 84 34C84 48 76 62 48 84Z", 6, False) + g(ARROW, "translate(20 20) scale(.62)"),
    "bramble": p("M10 78C24 40 40 84 52 48C58 28 72 26 86 34", 7, False) + p("M24 54L20 38L34 52ZM40 62L50 72L38 74ZM50 46L40 34L56 38ZM66 30L64 14L76 28ZM76 32L86 46L72 40Z"),
    "hunters_roll": p("M74 48A26 26 0 1 1 56 23", 8, False) + p("M50 8L74 22L52 38Z") + c(48, 48, 8),
    "thornstorm": "".join(g(p("M46 8H50V44H46ZM40 40H56L48 60Z"), f"translate({x} {y})") for x, y in [(-28, 0), (0, 10), (28, -2)]) + p("M12 84C30 74 66 74 84 84", 6, False),
    # Lanternkeeper
    "wick_spark": g(p(FLAME), "translate(20 6) scale(.62)") + p("M18 84L34 62M44 90L48 68M72 84L62 64", 6, False),
    "searing_light": c(56, 40, 20) + ray(8, 26, 36, 6, .39, 56, 40) + p("M40 56L10 88L32 46Z", 0, True, .6),
    "lantern_light": p("M36 20H60L66 34H30Z") + p("M34 38V64M62 38V64M30 70H66", 6, False) + g(p(FLAME), "translate(29 34) scale(.38)") + p("M48 8V18M12 84C28 74 68 74 84 84", 5, False),
    "lead_home": p("M48 12L80 40H70V62H26V40H16Z", 6, False) + g(p(FLAME), "translate(31 28) scale(.36)") + p("M14 78H50M26 90H70M62 78H82", 6, False),
    "returning_flame": g(p(FLAME), "translate(19 10) scale(.6)") + p("M20 34A34 34 0 1 0 76 34", 6, False) + p("M8 42L22 22L32 42Z") + p("M88 42L74 22L64 42Z"),
    # Ashrunner
    "twin_knives": g(p("M44 8L54 24V60H42V20Z") + p("M36 64H60M48 64V84", 7, False), "rotate(40 48 48)") + g(p("M52 8L42 24V60H54V20Z") + p("M36 64H60M48 64V84", 7, False), "rotate(-40 48 48)"),
    "ember_knife": g(p("M44 6L56 26V56H40V22Z") + p("M34 60H62M48 60V80", 7, False), "rotate(45 48 48)") + g(p(FLAME), "translate(0 44) scale(.46)"),
    "cinder_dash": p("M8 32H44M4 48H36M12 64H44", 6, False) + p("M48 20L90 48L48 76L60 48Z"),
    "ash_veil": p("M12 62C12 48 26 44 32 48C34 32 60 30 64 46C78 42 88 54 82 66C78 76 20 76 12 62Z", 6, False) + c(30, 24, 5) + c(50, 16, 6) + c(68, 26, 4) + p("M24 86H72", 5, False),
    "last_debt": p("M48 8C68 8 80 22 80 40C80 52 74 58 70 62V76H26V62C22 58 16 52 16 40C16 22 28 8 48 8Z", 6, False) + c(35, 42, 7) + c(61, 42, 7) + p("M40 76V88M56 76V88", 6, False),
    # Chainbound
    "pactlash": p("M14 84C10 52 34 40 48 48C62 56 80 48 78 24", 8, False) + p("M62 30L80 8L90 34L78 28Z") + c(14, 84, 7),
    "debt_collector": p("M48 6V34", 8, False) + c(48, 12, 8, 6) + p("M48 34V58C48 72 58 82 70 78C80 74 82 62 76 52", 9, False) + p("M64 56L78 38L88 60Z"),
    "chain_traverse": g(p("M-13 0A13 8 0 1 0 13 0A13 8 0 1 0 -13 0", 5, False), "translate(20 74) rotate(-40)") + g(p("M-13 0A13 8 0 1 0 13 0A13 8 0 1 0 -13 0", 5, False), "translate(38 58) rotate(-40)") + p("M50 48L70 30", 7, False) + p("M88 12L58 20L80 42Z"),
    "break_the_seal": p("M22 26A34 34 0 1 0 74 26", 7, False) + p("M40 6L56 6L50 22L60 22L42 46L46 30L36 30Z") + p("M48 58V78M36 70L48 80L60 70", 6, False),
    "covenant_severed": c(48, 48, 9) + "".join(g(p("M0 -42V-24", 7, False) + p("M-8 -26L0 -14L8 -26Z"), f"translate(48 48) rotate({a})") for a in range(0, 360, 60)),
    # Vows
    "ruin": p("M52 6L24 52H44L36 90L74 40H52Z"),
    "iron": p("M8 30H30V24H86V38C70 38 62 46 60 58L70 70V80H26V70L36 58C34 48 22 44 8 30Z"),
    "wind": p("M10 36H58C72 36 72 16 58 16C50 16 48 24 52 28M10 52H74C90 52 90 74 74 74C66 74 62 66 68 62M10 68H48C60 68 60 86 48 86", 6, False),
    "hours": p("M26 10H70M26 86H70M32 12C32 34 44 42 48 48C52 42 64 34 64 12M32 84C32 62 44 54 48 48C52 54 64 62 64 84", 6, False) + p("M38 82C40 70 46 66 48 62C50 66 56 70 58 82Z"),
    "embers": p(FLAME, 6, False) + g(p(FLAME), "translate(26 42) scale(.46)"),
    "blood": p("M48 8C58 30 76 42 76 62C76 78 64 88 48 88C32 88 20 78 20 62C20 42 38 30 48 8Z") ,
    "hunt": c(48, 48, 30, 5) + ray(4, 22, 44, 5) + c(48, 48, 7),
    "siege": p("M20 88V40H12V22H26V30H38V22H58V30H70V22H84V40H76V88H58V66C58 54 38 54 38 66V88Z"),
    "echo": c(48, 48, 9) + p("M30 30A26 26 0 0 0 30 66M66 30A26 26 0 0 1 66 66", 6, False) + p("M18 18A42 42 0 0 0 18 78M78 18A42 42 0 0 1 78 78", 6, False, .65),
    "thorns": star(8, 18, 42) ,
    "defiance": p("M34 88V56L22 46V28H32V40H36V18H46V38H50V18H60V38H64V26H74V54L62 66V88Z"),
}
# A hole makes the thorns vow read as a ring, not a sun.
ICONS["thorns"] = f'<mask id="m"><rect width="96" height="96" fill="#fff"/><circle cx="48" cy="48" r="10" fill="#000"/></mask><g mask="url(#m)">{ICONS["thorns"]}</g>'

os.makedirs(OUT, exist_ok=True)
for name, inner in ICONS.items():
    with open(f"{OUT}/{name}.svg", "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 96 96">{inner}</svg>\n')

ring = lambda r, w, a: p(f"M{64+r*math.cos(a[0]):.1f} {64+r*math.sin(a[0]):.1f}A{r} {r} 0 1 1 {64+r*math.cos(a[1]):.1f} {64+r*math.sin(a[1]):.1f}", w, False)
seal = (ring(44, 6, (-.75, -1.2)) + ring(35, 2.4, (-.8, -1.15))).replace(I, "#c79f5c")
blade = '<path d="M64 26L78 62H70L64 44L58 62H50ZM64 102L50 66H58L64 84L70 66H78Z" fill="#f4ead2"/>'
with open(f"{OUT}/../icon.svg", "w") as f:
    f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128"><defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="#1d3b40"/><stop offset="1" stop-color="#0b1416"/></linearGradient></defs><rect width="128" height="128" rx="24" fill="url(#g)"/>{seal}{blade}</svg>\n')
