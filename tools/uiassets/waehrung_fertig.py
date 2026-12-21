# Dunkler Rand um die Icons (wie die anderen Icons im Spiel) + Uebersicht
import sys
from PIL import Image, ImageFilter, ImageDraw, ImageFont
D=sys.argv[1]; names=[("schuppe","Dragon Scales"),("glut","Embers"),("auge","Dragon Coins")]
sheet=Image.new("RGB",(1200,560),(46,40,58)); dr=ImageDraw.Draw(sheet); F="C:/Windows/Fonts/ariblk.ttf"
for i,(k,t) in enumerate(names):
    im=Image.open(f"{D}/roh_{k}.png").convert("RGBA"); a=im.split()[3]
    e=a.filter(ImageFilter.MaxFilter(19)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v:min(255,int(v*1.6)))
    o=Image.new("RGBA",im.size,(30,14,22,0)); o.putalpha(e); o.alpha_composite(im); o.save(f"{D}/{k}.png")
    b=o.resize((340,340),Image.LANCZOS); sheet.paste(b,(30+i*400,10),b)
    w=dr.textlength(t,ImageFont.truetype(F,36)); dr.text((200+i*400-w/2,360),t,font=ImageFont.truetype(F,36),fill="white",stroke_width=3,stroke_fill="black")
    dr.rounded_rectangle((70+i*400,440,330+i*400,510),20,fill=(24,20,32),outline=(90,80,110),width=3)
    s=o.resize((64,64),Image.LANCZOS); sheet.paste(s,(82+i*400,443),s); dr.text((156+i*400,450),"1.25M",font=ImageFont.truetype(F,34),fill="white")
sheet.save(f"{D}/auswahl.png")
