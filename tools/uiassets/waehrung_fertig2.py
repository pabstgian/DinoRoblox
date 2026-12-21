# Dragon Scales: Kontrast, dunkler Rand, Glanzsterne + Vorschau
import sys, math
from PIL import Image, ImageFilter, ImageDraw, ImageFont, ImageEnhance, ImageChops
D=sys.argv[1]
im=Image.open(f"{D}/roh_schuppe2.png").convert("RGBA"); a=im.split()[3]
rgb=ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.25)).enhance(1.08); im=rgb.convert("RGBA"); im.putalpha(a)
e=a.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v:min(255,int(v*1.6)))
o=Image.new("RGBA",im.size,(48,10,30,0)); o.putalpha(e); o.alpha_composite(im)
def star(x,y,r):
    S=4; l=Image.new("L",(512*S//2,512*S//2),0); d=ImageDraw.Draw(l); k=S/2
    p=[]
    for i in range(8):
        q=r if i%2==0 else r*.2; t=math.pi*i/4; p.append(((x+q*math.sin(t))*k,(y-q*math.cos(t))*k))
    d.polygon(p,fill=255); l=l.resize((512,512),Image.LANCZOS); g=l.filter(ImageFilter.GaussianBlur(5)); 
    m=ImageChops.lighter(l,g); w=Image.new("RGBA",(512,512),(255,250,225,0)); w.putalpha(m); o.alpha_composite(w)
star(208,160,32); star(312,318,19); star(118,196,17)
o.save(f"{D}/dragon_scales.png")
s=Image.new("RGB",(900,540),(46,40,58)); b=o; s.paste(b,(10,10),b); d=ImageDraw.Draw(s); F=ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf",34)
for i,z in enumerate((120,64,40)):
    d.rounded_rectangle((560,40+i*160,870,170+i*160),24,fill=(24,20,32),outline=(90,80,110),width=3); t=o.resize((z,z),Image.LANCZOS); s.paste(t,(635-z//2,105+i*160-z//2),t); d.text((710,82+i*160),"1.25M",font=F,fill="white")
s.save(f"{D}/vorschau2.png")
