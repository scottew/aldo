"""Build the app icon from Aldo's portrait on the game's title screen and
write AppIcon.icns plus a preview PNG.

aldo-portrait.png is the portrait cut from the title screen exactly as the
game draws it in EGA 640x350, so its pixels are 1.37x taller than wide.

usage: python3 -I make_icon.py <portrait.png> <out_dir>
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
INSET = 96                      # macOS icon grid: body is 832px, centred
BODY = SIZE - 2 * INSET
RADIUS = 186
EGA_PIXEL_ASPECT = (4 / 3) / (640 / 350)   # width/height of one EGA pixel
PORTRAIT_WIDTH = 720            # rendered width of the portrait in the body


def body_background() -> Image.Image:
    """Black like the title screen, lifted slightly at the top for depth."""
    grad = Image.new("RGB", (1, BODY))
    for y in range(BODY):
        v = round(26 * (1 - y / (BODY - 1)))
        grad.putpixel((0, y), (v, v, v + 4))
    return grad.resize((BODY, BODY))


def render(portrait: Image.Image) -> Image.Image:
    body = body_background()

    w, h = portrait.size
    sx = PORTRAIT_WIDTH / w
    sy = sx / EGA_PIXEL_ASPECT
    art = portrait.convert("RGB").resize((round(w * sx), round(h * sy)), Image.NEAREST)
    # the portrait's black surround becomes transparent
    alpha = art.convert("L").point(lambda v: 255 if v > 0 else 0)
    body.paste(art, ((BODY - art.width) // 2, (BODY - art.height) // 2), alpha)

    mask = Image.new("L", (BODY, BODY), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, BODY - 1, BODY - 1), RADIUS, fill=255)

    icon = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shadow = Image.new("L", (SIZE, SIZE), 0)
    shadow.paste(mask, (INSET, INSET + 14))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18)).point(lambda v: v * 0.45)
    icon.paste((0, 0, 0, 255), (0, 0), shadow)
    icon.paste(body, (INSET, INSET), mask)

    # hairline rim so the black tile still reads on a dark Dock
    rim = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        (INSET, INSET, INSET + BODY - 1, INSET + BODY - 1), RADIUS,
        outline=(0, 170, 0, 110), width=5,
    )
    return Image.alpha_composite(icon, rim)


def main() -> None:
    portrait = Image.open(sys.argv[1])
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    icon = render(portrait)
    icon.save(out / "AppIcon.png")
    icon.save(out / "AppIcon.icns")


if __name__ == "__main__":
    main()
