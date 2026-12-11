"""Apply the approved tray artwork to the unsigned Windows 2.1.1 release.
Usage: python build_icons.py original.exe output.exe (Pillow, Windows Segoe UI Bold).
"""
import hashlib
import io
import os
from pathlib import Path
import struct
import sys
from PIL import Image, ImageFont, ImageDraw

BASE = '414081daab1beafb26f09a4551f7f0f21798eaa6383e359653d3db442aafa49e'
# Offsets and lengths verified against the three managed resource streams.
ICONS = {
    'Switch.ico': (15500, 114346, '6KRO', '#ffad48'),
    'Switch.On.ico': (129852, 115494, 'NKRO', '#50e59b'),
    'Switch.Unknown.ico': (245356, 114324, 'NKRO', '#a4aab2')
}
SIZES = (16,20,24,32,40,48,64,128,256)
font = ImageFont.truetype(str(Path(os.environ['WINDIR'])/'Fonts'/'segoeuib.ttf'),96)

def glyph(c):
    m = Image.new('L',(160,160))
    ImageDraw.Draw(m).text((10,0),c,font=font,fill=255)
    return m.crop(m.getbbox())

letters = {c:glyph(c) for c in 'NK6RO'}

def artwork(n, text, color):
    alpha = Image.new('L',(n,n))
    h = round(7*n/16)
    for pair,y,gap in [(text[:2],0,round(n/8)),('RO',n-h,round(n/16))]:
        images = [letters[c] for c in pair]
        widths = [round(min(7,round(7*g.width/g.height))*n/16) for g in images]
        x = (n-gap-sum(widths)+1)//2
        for g,w in zip(images,widths):
            alpha.paste(g.resize((w,h),Image.Resampling.LANCZOS),(x,y))
            x += w+gap
    im = Image.new('RGBA',(n,n),color)
    im.putalpha(alpha)
    return im

def dib(im):
    n = im.width
    head = struct.pack('<IiiHHIIiiII',40,n,2*n,1,32,0,4*n*n,0,0,0,0)
    flipped = im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    pixels = flipped.tobytes('raw','BGRA')
    mask = flipped.getchannel('A').point(lambda a: 255 if a==0 else 0,'1')
    return head+pixels+mask.tobytes('raw','1',4*((n+31)//32))

def compact_png(im):
    # The 256 px frame has a limited slot. Quantize only its opacity.
    out = io.BytesIO()
    palette = im.getchannel('A').point(lambda a:round(8*a/255))
    palette.putpalette(list(im.getpixel((0,0))[:3])*16)
    palette.save(out,'PNG',transparency=bytes(round(i*255/8) for i in range(9)),bits=4,optimize=True)
    return out.getvalue()

def build(src,dst):
    data = bytearray(src.read_bytes())
    if hashlib.sha256(data).hexdigest()!=BASE:
        raise ValueError('Expected original Wooting NKRO Switch 2.1.1')
    for name,(start,length,text,color) in ICONS.items():
        assert struct.unpack_from('<I',data,start-4)[0]==length
        ico = bytearray(data[start:start+length])
        for i,n in enumerate(SIZES):
            entry = 6+16*i
            width,height,planes,depth,capacity,offset = struct.unpack_from('<BBxxHHII',ico,entry)
            assert (width,height,planes,depth)==(n%256,n%256,1,32)
            im = artwork(n,text,color)
            frame = dib(im) if n<256 else compact_png(im)
            if len(frame)>capacity or (n<256 and len(frame)!=capacity):
                raise ValueError((name,n,len(frame),capacity))
            ico[offset:offset+capacity] = frame.ljust(capacity,b'\0')
            struct.pack_into('<I',ico,entry+8,len(frame))
        parsed = Image.open(io.BytesIO(ico))
        for n in SIZES:
            got = parsed.ico.getimage((n,n)).convert('RGBA')
            want = artwork(n,text,color)
            if n<256:
                assert got.tobytes()==want.tobytes()
            else:
                assert max(abs(a-b) for a,b in zip(got.getchannel('A').tobytes(),want.getchannel('A').tobytes()))<=16
        data[start:start+length]=ico
    dst.write_bytes(data)
    print(hashlib.sha256(data).hexdigest())

if __name__=='__main__':
    build(Path(sys.argv[1]),Path(sys.argv[2]))
