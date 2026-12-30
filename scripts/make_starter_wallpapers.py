from PIL import Image, ImageDraw, ImageFilter
import random, os, sys
out = sys.argv[1] if len(sys.argv) > 1 else r'H:\F6\f6-agent-os\f6app\wallpapers'
os.makedirs(out, exist_ok=True)
W, H = 960, 288

def make(name, base, blobs, grain=6, sun=None):
    random.seed(name)
    im = Image.new('RGB', (W, H), base)
    layer = Image.new('RGB', (W, H), base)
    d = ImageDraw.Draw(layer)
    for (cx, cy, r, color) in blobs:
        d.ellipse((cx-r, cy-r, cx+r, cy+r), fill=color)
    layer = layer.filter(ImageFilter.GaussianBlur(70))
    im = Image.blend(im, layer, 0.85)
    if sun:
        l2 = Image.new('RGB', (W, H), base)
        d2 = ImageDraw.Draw(l2)
        for (cx, cy, r, color) in sun:
            d2.ellipse((cx-r, cy-r, cx+r, cy+r), fill=color)
        l2 = l2.filter(ImageFilter.GaussianBlur(32))
        im = Image.blend(im, l2, 0.7)
    px = im.load()
    for y in range(H):
        for x in range(0, W, 2):
            n = random.randint(-grain, grain)
            r, g, b = px[x, y]
            px[x, y] = (max(0,min(255,r+n)), max(0,min(255,g+n)), max(0,min(255,b+n)))
    im.save(os.path.join(out, name), 'JPEG', quality=88, optimize=True)

make('starter-01-warm-glow.jpg', '#F7F1E7', [(80, 40, 180, '#F2D8C6'), (880, 260, 220, '#EFC7B2'), (500, 240, 230, '#F6E3D3')], sun=[(800, 70, 70, '#E8B79E')])
make('starter-02-sage-mist.jpg', '#F1F4ED', [(120, 250, 220, '#D8E4D3'), (860, 40, 200, '#E7EAD9'), (520, 80, 210, '#E2EBDD')], sun=[(140, 60, 60, '#C9D9C3')])
make('starter-03-blue-dawn.jpg', '#F0F3F7', [(100, 40, 190, '#D6E2EF'), (880, 260, 230, '#DCE3F0'), (460, 240, 220, '#E8E4F0')], sun=[(760, 80, 64, '#C9D6EA')])
make('starter-04-paper-sun.jpg', '#F8F3E9', [(200, 240, 230, '#F3E2CF'), (860, 30, 200, '#F0D9C4'), (480, 100, 220, '#F7EBDD')], sun=[(650, 120, 110, '#E9B79D')])
