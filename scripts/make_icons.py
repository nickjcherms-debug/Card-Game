"""Generates the app icon (original artwork) at all sizes needed for Android, iOS and web."""
from PIL import Image, ImageDraw, ImageFilter
import os, sys, math

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def heart(d, cx, cy, s, fill):
    # two circles + triangle
    r = s * 0.27
    d.ellipse([cx - s*0.5, cy - s*0.42, cx - s*0.5 + 2*r, cy - s*0.42 + 2*r], fill=fill)
    d.ellipse([cx + s*0.5 - 2*r, cy - s*0.42, cx + s*0.5, cy - s*0.42 + 2*r], fill=fill)
    d.polygon([(cx - s*0.49, cy - s*0.12), (cx + s*0.49, cy - s*0.12), (cx, cy + s*0.48)], fill=fill)

def spade(d, cx, cy, s, fill):
    r = s * 0.25
    d.polygon([(cx, cy - s*0.5), (cx - s*0.48, cy + s*0.08), (cx + s*0.48, cy + s*0.08)], fill=fill)
    d.ellipse([cx - s*0.5, cy - s*0.12, cx - s*0.5 + 2*r, cy - s*0.12 + 2*r], fill=fill)
    d.ellipse([cx + s*0.5 - 2*r, cy - s*0.12, cx + s*0.5, cy - s*0.12 + 2*r], fill=fill)
    d.polygon([(cx, cy + s*0.1), (cx - s*0.16, cy + s*0.5), (cx + s*0.16, cy + s*0.5)], fill=fill)

def card(size, angle, suit, letter):
    W, H = int(size*0.42), int(size*0.58)
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, W-1, H-1], radius=int(W*0.1), fill=(255, 255, 255, 255), outline=(30, 30, 30, 255), width=max(1, W//60))
    col = (211, 47, 47, 255) if suit == 'h' else (17, 17, 17, 255)
    (heart if suit == 'h' else spade)(d, W/2, H/2 + H*0.05, W*0.62, col)
    # corner letter as a simple block glyph
    s = W * 0.16
    x0, y0 = W*0.09, H*0.06
    if letter == 'A':
        d.polygon([(x0+s*0.38, y0), (x0+s*0.62, y0), (x0+s, y0+s*1.4), (x0+s*0.72, y0+s*1.4), (x0+s/2, y0+s*0.45), (x0+s*0.28, y0+s*1.4), (x0, y0+s*1.4)], fill=col)
        d.rectangle([x0+s*0.22, y0+s*0.85, x0+s*0.78, y0+s*1.05], fill=col)
    else:
        d.rectangle([x0, y0, x0+s*0.3, y0+s*1.4], fill=col)
        d.polygon([(x0+s*0.3, y0+s*0.7), (x0+s, y0), (x0+s, y0+s*0.4), (x0+s*0.55, y0+s*0.75), (x0+s, y0+s*1.4), (x0+s*0.6, y0+s*1.4)], fill=col)
    return im.rotate(angle, expand=True, resample=Image.BICUBIC)

def icon(size, maskable=False, background=True):
    big = size * 4
    im = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if background:
        if maskable:
            d.rectangle([0, 0, big, big], fill=(11, 107, 58, 255))
        else:
            d.rounded_rectangle([0, 0, big-1, big-1], radius=int(big*0.22), fill=(11, 107, 58, 255))
        d.ellipse([big*0.1, big*0.1, big*0.9, big*0.9], fill=(19, 138, 76, 255))
    scale = 0.78 if maskable else 1.0
    c1 = card(big*scale, 12, 's', 'A')
    c2 = card(big*scale, -12, 'h', 'K')
    im.alpha_composite(c1, (int(big*0.5 - c1.width*0.85), int(big*0.5 - c1.height/2)))
    im.alpha_composite(c2, (int(big*0.5 - c2.width*0.15), int(big*0.5 - c2.height/2 + big*0.02)))
    # gold ring
    d = ImageDraw.Draw(im)
    if background and not maskable:
        d.rounded_rectangle([big*0.02, big*0.02, big*0.98, big*0.98], radius=int(big*0.2), outline=(255, 213, 79, 255), width=max(2, big//60))
    return im.resize((size, size), Image.LANCZOS)

def save(img, rel):
    p = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p)

if __name__ == '__main__':
    master = icon(1024)
    save(master, 'assets/icon/icon-1024.png')
    for name, s in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        save(icon(s), f'android/app/src/main/res/mipmap-{name}/ic_launcher.png')
    save(icon(192), 'web/icons/Icon-192.png')
    save(icon(512), 'web/icons/Icon-512.png')
    save(icon(192, maskable=True), 'web/icons/Icon-maskable-192.png')
    save(icon(512, maskable=True), 'web/icons/Icon-maskable-512.png')
    save(icon(180), 'web/icons/apple-touch-icon.png')
    save(icon(32), 'web/favicon.png')
    # iOS: full-bleed square (iOS applies its own mask), no alpha
    ios = icon(1024, maskable=True).convert('RGB')
    ios_sizes = {'20x20@1x': 20, '20x20@2x': 40, '20x20@3x': 60, '29x29@1x': 29, '29x29@2x': 58, '29x29@3x': 87,
                 '40x40@1x': 40, '40x40@2x': 80, '40x40@3x': 120, '60x60@2x': 120, '60x60@3x': 180,
                 '76x76@1x': 76, '76x76@2x': 152, '83.5x83.5@2x': 167, '1024x1024@1x': 1024}
    for k, s in ios_sizes.items():
        save(ios.resize((s, s), Image.LANCZOS), f'assets/icon/ios/Icon-App-{k}.png')
    print('icons written')
