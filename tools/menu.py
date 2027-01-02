"""Emit SVG paths for menu glyphs and fruit. Cairo is a build-time dependency only."""
from pathlib import Path
import sys
import cairocffi as cairo

out = Path(sys.argv[1])
ctx = cairo.Context(cairo.RecordingSurface(cairo.CONTENT_COLOR_ALPHA, None))
ctx.scale(2, 2)
ctx.select_font_face("Noto Sans CJK SC", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)


def save(name, w, h, body):
    (out / (name + ".svg")).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*2}" height="{h*2}" '
        f'viewBox="{-w/2} {-h/2} {w} {h}" stroke-linejoin="round" stroke-linecap="round">{body}</svg>')


def text(label, x, size, color="405777", y=0):
    ctx.set_font_size(size)
    glyphs = ctx.get_scaled_font().text_to_glyphs(0, 0, label, with_clusters=False)
    if any(index == 0 for index, *_ in glyphs):
        raise RuntimeError(f"Missing glyph in {label!r}. Install Noto Sans CJK SC.")
    left, top, w, h, *_ = ctx.text_extents(label)
    ctx.new_path()
    ctx.move_to(x-left-w/2, y-top-h/2)
    ctx.text_path(label)
    d = "".join("MLCZ"[op] + " ".join(map(str, pts)) for op, pts in ctx.copy_path())
    return f'<path fill="#{color}" d="{d}"/>'


save("wordmark", 460, 128,
     text("贪吃蛇", -111, 72, "ffffff", 3) + text("大冒险", 111, 72, "ffffff", 3)
     + text("贪吃蛇", -111, 72) + text("大冒险", 111, 72, "e86e37"))
save("joining", 310, 48, text("正在连接…", 0, 26))
save("unavailable", 310, 48, text("连接失败，请重试", 0, 26))
save("online", 492, 184, text("在线游戏", 32, 39) + """
    <g transform="translate(-88 0)" stroke="#ff8045" stroke-width="4" fill="none">
      <circle r="21"/><ellipse rx="9.45" ry="21"/><path d="M-20 0H20"/>
    </g>""")
save("offline", 492, 184, text("单机游戏", 32, 39) + """
    <g transform="translate(-88 0)">
      <path stroke="#ff8045" stroke-width="4" fill="none"
        d="M-16 -16 C-25 -14 -30 27 -16 16 L-8 8 H8 L16 16 C30 27 25 -14 16 -16 Z
           M-15 -3 H-5 M-10 -8 V2"/>
      <circle cx="8" cy="-1" r="2.6" fill="#ff8045"/>
      <circle cx="15" cy="-6" r="2.6" fill="#ff8045"/>
    </g>""")
save("home", 48, 48, """<path fill="#ff8045" stroke="#ff8045" stroke-width="3"
    d="M-20 -2 L0 -19 L20 -2 H15 V16 H6 V2 H-6 V16 H-15 V-2 Z"/>""")
save("nickname", 418, 92, """
    <defs><linearGradient id="field" x2="0%" y2="100%">
      <stop stop-color="#b9c6d9"/><stop offset=".15" stop-color="#d5deeb"/>
      <stop offset=".6" stop-color="#e0e7f1"/><stop offset="1" stop-color="#e8edf5"/>
    </linearGradient></defs>
    <rect x="-201" y="-35" width="402" height="74" rx="37" fill="white" opacity=".88"/>
    <rect x="-201" y="-37" width="402" height="74" rx="37" fill="url(#field)"/>
    <path transform="translate(162 0) rotate(45)" fill="#ff8045"
        d="M-5 -16 H5 V-11 H-5Z M-5 -9 H5 V10 H-5Z M-5 12 L0 18 L5 12Z"/>""")
save("play", 40, 40, '<path d="M-4.5 -8.5 L8.5 0 L-4.5 8.5Z" fill="#fa784b"/>')
save("pause", 40, 40, '<path d="M-4 -5.5V6 M4 -5.5V6" stroke="#fa784b" stroke-width="4" fill="none"/>')
save("retry", 40, 40, """
    <path d="M4 -6.5 A7.5 7.5 0 1 1 -7 -3" stroke="#fa784b" stroke-width="2.4" fill="none"/>
    <path d="M-10 -7.5 L-2.5 -2 L-10 -.5Z" fill="#fa784b"/>""")
github = Path("tools/github.svg").read_text().replace('="24"', '="96"')
(out / "github.svg").write_text(github)

ctx.select_font_face("Noto Sans CJK SC", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_NORMAL)
for digit in "0123456789":
    save(digit, 34, 60, text(digit, 0, 52, "30405a", -1))


# Same 68px canvas and contact point as fruitShade.
def fruit(name, light, dark, body):
    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="68" height="68">
    <defs><radialGradient id="skin" cx="32%" cy="22%" r="79%">
    <stop stop-color="#{light}"/><stop offset="1" stop-color="#{dark}"/>
    </radialGradient></defs>{body}</svg>"""
    (out / (name + ".svg")).write_text(svg)


fruit("orange", "ffdc62", "f46b14", """
    <circle cx="34" cy="37" r="25" fill="url(#skin)"/>
    <path d="M34 15Q35 0 55 4Q51 19 34 15" fill="#299c65"/>
    <ellipse cx="22" cy="26" rx="6" ry="4" fill="#fff5bf"/>
""")
fruit("pear", "e2fa68", "62ad20", """
    <path d="M33 17Q32 7 41 4" fill="none" stroke="#845333" stroke-width="5"/>
    <path d="M32 14Q18 16 15 4Q31 1 32 14" fill="#178e61"/>
    <path d="M34 11C50 11 43 23 54 34C69 55 45 63 34 63S-1 55 14 34C25 23 18 11 34 11" fill="url(#skin)"/>
    <ellipse cx="23" cy="38" rx="5" ry="7" fill="#f8ffd2"/>
""")
fruit("grapes", "d4a1ff", "7433c4", """
    <path d="M32 19Q14 16 13 3Q32 1 32 19M32 19Q34 0 53 5Q50 20 32 19" fill="#279d6e"/>
""" + "".join(f'<circle cx="{x}" cy="{y}" r="12" fill="url(#skin)"/>'
              for x,y in [(34,52),(24,39),(44,39),(17,24),(51,24),(34,29)]))
fruit("berry", "ff887a", "dc1547", """
    <path d="M34 63C18 62 -15 6 34 13C83 6 50 62 34 63" fill="url(#skin)"/>
    <path d="M34 11Q20 2 13 9L24 16L15 23L30 20L35 28L40 19L55 23L45 14L53 6L38 10L33 1Z" fill="#239759"/>
    <g fill="#ffefaa">
""" + "".join(f'<ellipse cx="{x}" cy="{y}" rx="2.4" ry="3.5"/>'
              for x,y in [(20,31),(34,35),(48,31),(26,43),(42,43),(34,53)]) + "</g>")
