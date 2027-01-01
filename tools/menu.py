"""Regenerate the menu sprites with cairocffi, CairoSVG and Noto Sans CJK SC."""
import math
import cairosvg
import cairocffi as cairo

ink = "405777"
white = "ffffff"


def start(width, height):
    global canvas, c
    canvas = cairo.ImageSurface(cairo.FORMAT_ARGB32, width*2, height*2)
    c = cairo.Context(canvas)
    c.scale(2, 2)
    c.translate(width/2, height/2)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)


def save(name):
    canvas.write_to_png("art/"+name+".png")


def rgb(h):
    return tuple(v/255 for v in bytes.fromhex(h))


def paint(h, alpha=1):
    c.set_source_rgba(*rgb(h), alpha)


def pill(x, y, w, h):
    r = h/2
    c.new_path()
    c.arc(x+w/2-r, y, r, -math.pi/2, math.pi/2)
    c.arc(x-w/2+r, y, r, math.pi/2, math.pi*1.5)
    c.close_path()


def raised(w, h):
    # Integrate soft shadows from opposite sides of the matte surface.
    for sign, color, strength in ((1, "526689", .48), (-1, white, 1.45)):
        for i in range(-25, 26):
            paint(color, strength * math.exp(-.5*(i/10)**2)/25)
            pill(sign*9, sign*10, w+2*i, h+2*i)
            c.fill()
    pill(0, 0, w, h)
    grad = cairo.LinearGradient(-h*.35, -h*.5, h*.35, h*.5)
    grad.add_color_stop_rgb(0, *rgb("eef2f8"))
    grad.add_color_stop_rgb(1, *rgb("dce3ee"))
    c.set_source(grad)
    c.fill()


def text(label, x, size, color):
    paint(color)
    c.select_font_face("Noto Sans CJK SC", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(size)
    left, top, w, h, *_ = c.text_extents(label)
    c.move_to(x-left-w/2, -top-h/2)
    c.show_text(label)


for online, name in ((True, "online"), (False, "offline")):
    start(492, 184)
    raised(402, 104)
    text("在线游戏" if online else "单机游戏", 32, 39, ink)
    paint("ff8045")
    c.translate(-88, 0)
    c.new_path()
    c.set_line_width(4)
    if online:
        c.arc(0, 0, 21, 0, math.tau)
        c.stroke()
        c.save()
        c.scale(.45, 1)
        c.arc(0, 0, 21, 0, math.tau)
        c.restore()
        c.stroke()
        c.move_to(-20, 0)
        c.line_to(20, 0)
        c.stroke()
    else:
        c.move_to(-16, -16)
        c.curve_to(-25, -14, -30, 27, -16, 16)
        c.line_to(-8, 8)
        c.line_to(8, 8)
        c.line_to(16, 16)
        c.curve_to(30, 27, 25, -14, 16, -16)
        c.close_path()
        c.stroke()
        c.move_to(-15, -3)
        c.line_to(-5, -3)
        c.move_to(-10, -8)
        c.line_to(-10, 2)
        c.stroke()
        for x, y in ((8, -1), (15, -6)):
            c.arc(x, y, 2.6, 0, math.tau)
            c.fill()
    save(name)

start(168, 168)
raised(94, 94)
save("button")

start(352, 168)
raised(278, 94)
paint("ff8045")
for x, y in [(1, 9), (-3, -8), (6, -2), (12, -12), (18, -2), (27, -8), (23, 9)]:
    c.line_to(x, y)
c.fill()
save("score")

start(48, 48)
paint("ff8045")
c.set_line_width(3)
for x, y in [(-20, -2), (0, -19), (20, -2), (15, -2), (15, 16),
             (6, 16), (6, 2), (-6, 2), (-6, 16), (-15, 16), (-15, -2)]:
    c.line_to(x, y)
c.close_path()
c.fill_preserve()
c.stroke()
save("home")

cairosvg.svg2png(url="tools/github.svg", write_to="art/github.png",
                 output_width=96, output_height=96)

for label, name in (("正在连接…", "joining"), ("连接失败，请重试", "unavailable")):
    start(310, 48)
    text(label, 0, 26, ink)
    save(name)

start(460, 128)
for offset, colors in ((3, (white, white)), (0, (ink, "e86e37"))):
    c.save()
    c.translate(0, offset)
    text("贪吃蛇", -111, 72, colors[0])
    text("大冒险", 111, 72, colors[1])
    c.restore()
save("wordmark")

# Same 68px canvas and contact point as fruitShade.
def fruit(name, light, dark, body):
    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="68" height="68">
    <defs><radialGradient id="skin" cx="32%" cy="22%" r="79%">
    <stop stop-color="#{light}"/><stop offset="1" stop-color="#{dark}"/>
    </radialGradient></defs>{body}</svg>"""
    cairosvg.svg2png(bytestring=svg.encode(), write_to="art/"+name+".png")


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

# Recessed nickname field with an orange pencil.
start(418, 92)
pill(0, 2, 402, 74)
paint(white, .88)
c.fill()
pill(0, 0, 402, 74)
shade = cairo.LinearGradient(0, -37, 0, 37)
for stop, color in [(0, "b9c6d9"), (.15, "d5deeb"), (.6, "e0e7f1"), (1, "e8edf5")]:
    shade.add_color_stop_rgb(stop, *rgb(color))
c.set_source(shade)
c.fill()
c.translate(162, 0)
c.rotate(math.pi/4)
paint("ff8045")
c.rectangle(-5, -16, 10, 5)
c.rectangle(-5, -9, 10, 19)
c.move_to(-5, 12)
c.line_to(0, 18)
c.line_to(5, 12)
c.fill()
save("nickname")
