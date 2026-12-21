import sys,math,random
import numpy as np, cv2
from PIL import Image,ImageDraw,ImageFilter,ImageEnhance
D,S,OUT=sys.argv[1:]
N=2048;K=N/1024;F=.765;FX,FY=512-.765*497,512-.765*600
def mask(size,poly,sc=1):
    m=Image.new("L",(size[0]*4,size[1]*4),0)
    ImageDraw.Draw(m).polygon([(x*4*sc,y*4*sc) for x,y in poly],fill=255)
    return m.resize(size,Image.LANCZOS)
src=Image.open(f"{D}/12_25_team_einmarsch.png").convert("RGB").crop((660,0,1320,640))
body=[(75,800),(78,780),(100,645),(165,597),(205,592),(268,540),(252,530),(252,492),(273,480),(273,397),(328,365),(328,273),(357,262),(385,264),(391,198),(429,184),(432,134),(480,120),(493,122),(515,79),(597,95),(601,113),(677,74),(767,97),(782,133),(812,140),(872,160),(901,216),(910,333),(886,362),(878,403),(845,438),(826,402),(798,451),(767,440),(757,426),(750,470),(735,512),(768,491),(772,536),(793,522),(795,562),(815,554),(812,613),(824,628),(793,691),(682,686),(716,748),(775,713),(840,723),(894,805),(850,878),(722,841),(680,800),(560,795),(420,800),(330,830),(135,870)]
handL=[(112,800),(122,750),(196,713),(226,683),(290,681),(333,722),(355,740),(371,780),(341,802),(318,803),(285,831),(262,822),(135,868)]
handR=[(716,748),(775,713),(840,723),(894,805),(850,878),(780,850),(722,841)]
egg0=Image.open(f"{D}/24_57_galaxy_trex_schluepft.png").convert("RGB").crop((940,440,1640,1000))
rim=[(74,200),(82,146),(102,126),(128,113),(136,150),(138,216),(175,216),(178,203),(192,202),(192,184),(295,184),(295,198),(345,198),(345,188),(405,188),(405,199),(445,199),(445,172),(533,172),(533,197),(577,197),(583,150),(602,126),(640,124),(667,142),(672,200),(668,262),(660,320),(640,372),(600,422),(562,455),(530,476),(470,490),(370,496),(270,490),(205,476),(172,455),(130,410),(95,350),(80,300)]
def cut(im,poly,sc):
    r=im.convert("RGBA"); r.putalpha(mask(im.size,poly,sc)); return r
def place(rgba,scale,ox,oy):
    ox,oy,scale=ox*F+FX,oy*F+FY,scale*F;w,h=[int(v*scale*K) for v in rgba.size]
    r=rgba.resize((w,h),Image.LANCZOS)
    c=Image.new("RGBA",(N,N)); c.paste(r,(int(ox*K),int(oy*K))); return c
gs=1.02 # canvas px per g3 px
ox,oy=512-500*gs, 92-72*gs
dino=place(cut(src,body,1/1.5),gs*1.5,ox,oy)
hands=Image.alpha_composite(place(cut(src,handL,1/1.5),gs*1.5,ox,oy),place(cut(src,handR,1/1.5),gs*1.5,ox,oy))
es=1.5; ex,ey=512-373*es, 742-184*es
_e=np.array(egg0).astype(np.float32);_l=_e@np.array([.3,.55,.15],np.float32)
_w=np.clip((_e[...,2]-_e[...,1]*.62)/45,0,1);_w[205:460,170:575]*=0
_g=np.stack([np.minimum(255,_l*1.12+40),_l*.86+8,_l*.22],-1)
egg0=Image.fromarray(np.clip(_e*(1-_w[...,None])+_g*_w[...,None],0,255).astype(np.uint8))
egg=place(cut(egg0,rim,1),es,ex,ey)
def pop(im,sat,con,br):
    a=im.getchannel("A"); r=im.convert("RGB")
    r=ImageEnhance.Color(r).enhance(sat);r=ImageEnhance.Contrast(r).enhance(con);r=ImageEnhance.Brightness(r).enhance(br)
    r=r.filter(ImageFilter.UnsharpMask(3,70,2)).convert("RGBA");r.putalpha(a);return r
dino,hands=pop(dino,1.18,1.08,1.08),pop(hands,1.18,1.08,1.08)
egg=pop(egg,1.1,1.05,1.0)
# background sunburst
yy,xx=np.mgrid[0:N,0:N].astype(np.float32)
cx,cy=N/2,N*.47
r=np.hypot(xx-cx,yy-cy)/(N*.62); a=np.arctan2(yy-cy,xx-cx)
t=np.clip(r,0,1)[...,None]
c0,c1,c2=np.array([255,214,120.]),np.array([168,70,240.]),np.array([52,14,120.])
bg=np.where(t<.45,c0+(c1-c0)*(t/.45),c1+(c2-c1)*((t-.45)/.55))
ray=(np.sin(a*14)>0).astype(np.float32); ray=cv2.GaussianBlur(ray,(0,0),2)
bg=bg*(1+.22*(ray[...,None]-.5)*np.clip(t*2,0,1))
bg=Image.fromarray(np.clip(bg,0,255).astype(np.uint8)).convert("RGBA")
rnd=random.Random(4);d=ImageDraw.Draw(bg)
for _ in range(26):
    an=rnd.random()*6.283;rr=rnd.uniform(.43,.475)*N;x,y=N/2+rr*math.cos(an),N/2+rr*math.sin(an);s=rnd.uniform(5,13)*K
    d.polygon([(x,y-s),(x+s*.25,y-s*.25),(x+s,y),(x+s*.25,y+s*.25),(x,y+s),(x-s*.25,y+s*.25),(x-s,y),(x-s*.25,y-s*.25)],fill=(255,240,170,255))
def grow(al,px):
    k=int(px*K);m=cv2.dilate(np.array(al),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*k+1,2*k+1)))
    return Image.fromarray(cv2.GaussianBlur(m,(0,0),1.2))
def under(can,al,px,col):
    l=Image.new("RGBA",(N,N),col+(0,));l.putalpha(grow(al,px));return Image.alpha_composite(can,l)
sil=Image.fromarray(np.maximum(np.array(dino.getchannel("A")),np.array(egg.getchannel("A"))))
g=Image.new("RGBA",(N,N),(255,244,190,0));g.putalpha(grow(sil,16).filter(ImageFilter.GaussianBlur(26*K)))
_y,_x=np.nonzero(np.array(sil)>128);print('bbox',_x.min()/K,_x.max()/K,_y.min()/K,_y.max()/K,'max radius',np.hypot(_x/K-512,_y/K-512).max())
can=Image.alpha_composite(bg,g)
_k=int(22*K);_c=cv2.morphologyEx(np.pad(np.array(sil),_k*2),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*_k+1,2*_k+1)))[_k*2:-_k*2,_k*2:-_k*2]
can=under(can,Image.fromarray(_c),12,(24,8,48))
can=Image.alpha_composite(can,dino)
def inside(can,al,px,clip):  # dark seam line limited to the figure
    l=Image.new("RGBA",(N,N),(40,16,10,0));m=np.minimum(np.array(grow(al,px)),np.array(grow(clip,1)));l.putalpha(Image.fromarray(m));return Image.alpha_composite(can,l)
sh=Image.new("RGBA",(N,N),(20,5,30,0));m=np.minimum(np.array(grow(egg.getchannel("A"),14).filter(ImageFilter.GaussianBlur(10*K))),np.array(dino.getchannel("A")));sh.putalpha(Image.fromarray((m*.65).astype(np.uint8)))
can=Image.alpha_composite(can,sh)
can=inside(can,egg.getchannel("A"),4,sil);can=Image.alpha_composite(can,egg)
can=inside(can,hands.getchannel("A"),4,sil);can=Image.alpha_composite(can,hands)
can.convert('RGB').save(f'{S}/big.png');f=can.convert("RGB").resize((1024,1024),Image.LANCZOS);f.save(f"{OUT}/server-icon-1024.png")
# preview
p=Image.new("RGB",(1024+420,1024),(49,51,56));p.paste(f,(0,0));y=30
for s in (256,128,96,64,48,32):
    m=Image.new("L",(s*4,s*4));ImageDraw.Draw(m).ellipse((0,0,s*4,s*4),fill=255);p.paste(f.resize((s,s),Image.LANCZOS),(1060,y),m.resize((s,s),Image.LANCZOS));y+=s+25
p.save(f"{S}/prev.png")
