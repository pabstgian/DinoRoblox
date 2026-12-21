# 3 Ideen fuer die Zweitwaehrung der Drachenwelt: Rand + Uebersicht
import sys
from PIL import Image, ImageFilter, ImageDraw, ImageFont, ImageEnhance
D=sys.argv[1]; names=[("kralle","Dragon Claws"),("kristall","Dragon Crystals"),("glut","Dragon Embers")]
sheet=Image.new("RGB",(1260,600),(46,40,58)); dr=ImageDraw.Draw(sheet); F="C:/Windows/Fonts/ariblk.ttf"; sc=Image.open(f"{D}/dragon_scales.png").resize((60,60),Image.LANCZOS)
for i,(k,t) in enumerate(names):
    im=Image.open(f"{D}/roh_{k}.png").convert("RGBA"); a=im.split()[3]
    r=ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.15)).enhance(1.06).convert("RGBA"); r.putalpha(a)
    e=a.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v:min(255,int(v*1.6)))
    o=Image.new("RGBA",im.size,(30,14,34,0)); o.putalpha(e); o.alpha_composite(r); o.save(f"{D}/zweit_{k}.png")
    b=o.resize((350,350),Image.LANCZOS); x=i*420; sheet.paste(b,(x+35,12),b); f=ImageFont.truetype(F,34)
    s=f"{i+1}  {t}"; dr.text((x+210-dr.textlength(s,f)/2,375),s,font=f,fill="white",stroke_width=3,stroke_fill="black")
    dr.rounded_rectangle((x+20,465,x+400,540),20,fill=(24,20,32),outline=(90,80,110),width=3); q=o.resize((60,60),Image.LANCZOS); g=ImageFont.truetype(F,24)
    sheet.paste(sc,(x+30,472),sc); dr.text((x+94,484),"25,4M",font=g,fill="white"); sheet.paste(q,(x+215,472),q); dr.text((x+280,484),"12,5K",font=g,fill="white")
sheet.save(f"{D}/zweitwaehrung.png")
