"""Regenerate the menu sprites with cairocffi and Noto Sans CJK SC."""
import math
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


def raised(w, h, orange=False):
    for direction, color in ((-1, white), (1, "586c90")):
        for i in range(26):
            paint(color, (.058 if direction < 0 else .028)*(1-i/26))
            pill(direction*9, direction*11, w+2*i, h+2*i)
            c.fill()
    pill(0, 0, w, h)
    grad = cairo.LinearGradient(-18, -h/2, 18, h/2)
    colors = ["ffba78", "ff9257", "ff7949", "ef653d"] if orange else ["ffffff", "f5f8fd", "e7eef8", "d4dfed"]
    for stop, color in zip((0, .3, .9, 1), colors):
        grad.add_color_stop_rgb(stop, *rgb(color))
    c.set_source(grad)
    c.fill_preserve()
    paint(white, .48)
    c.set_line_width(2)
    c.stroke()


def text(label, x, size, color):
    paint(color)
    c.select_font_face("Noto Sans CJK SC", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(size)
    left, top, w, h, *_ = c.text_extents(label)
    c.move_to(x-left-w/2, -top-h/2)
    c.show_text(label)


for online, name in ((True, "online"), (False, "offline")):
    start(492, 184)
    raised(402, 104, online)
    color = white if online else ink
    text("在线游戏" if online else "单机游戏", 32, 39, color)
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

start(160, 160)
raised(84, 84)
paint(ink)
c.set_line_width(5)
for x,y in [(-20,-2),(0,-19),(20,-2),(16,-5),(16,15),(6,15),(6,2),(-6,2),(-6,15),(-16,15),(-16,-5)]:
    c.line_to(x,y)
c.stroke()
save("home")

for label, name in (("正在连接…", "joining"), ("连接失败，请重试", "unavailable")):
    start(310, 48)
    text(label, 0, 26, ink)
    save(name)

# Rounded monoline wordmark.
start(460, 128)
for offset, color in ((3, white), (0, ink)):
    c.save()
    c.translate(-196, offset+3)
    paint(color)
    c.set_line_width(15)
    c.move_to(-4, 39)
    c.line_to(-4, -41)
    c.line_to(28, -41)
    c.curve_to(56, -41, 56, 9, 28, 9)
    c.line_to(-4, 9)
    c.stroke()
    for x in (95, 362):
        c.move_to(x+21, 32)
        c.curve_to(x-7, 53, x-38, 28, x-24, -4)
        c.curve_to(x-13, -29, x+26, -23, x+26, 9)
        c.line_to(x-24, 9)
        c.stroke()
    for x in (168, 247):
        c.move_to(x-28, -45)
        c.line_to(x-28, 11)
        c.stroke()
        c.arc(x, 11, 28, 0, math.tau)
        c.stroke()
    c.move_to(299,-45)
    c.line_to(299,24)
    c.curve_to(299,35,303,39,311,39)
    c.stroke()
    c.restore()
save("wordmark")
