"""Prüfbilder für die Bewertung: je Drache 3 grosse Ansichten (schräg vorne, Seite, vorne), 4 Drachen pro Blatt.

    python tools/modelgen/tests/dragon_jury.py <Ausgabeordner> [Id ...]      # ohne Ids: alle, gemischte Reihenfolge
"""
import sys,os,random
sys.path[:0]=[os.path.dirname(os.path.dirname(os.path.abspath(__file__))),os.path.dirname(os.path.abspath(__file__))]
import dragon_sheet as s
from PIL import Image,ImageDraw,ImageFont
V=((46,14),(0,4),(80,8))
def cell(a):
    n,(az,el)=a
    return s.render([(s.get(n),1.0,(0,0,0))],520,400,az,el,margin=0.04)[0]
def main(out,names):
    from concurrent.futures import ProcessPoolExecutor
    li=s.liste(); f=lambda z:ImageFont.truetype("arialbd.ttf",z)
    with ProcessPoolExecutor(8) as ex: ims=list(ex.map(cell,[(n,v) for n in names for v in V]))
    for k in range(0,len(names),4):
        g=names[k:k+4]; im=Image.new("RGB",(1560,440*len(g)),(237,242,250)); d=ImageDraw.Draw(im)
        for r,n in enumerate(g):
            for c in range(3): im.paste(ims[(k+r)*3+c],(c*520,r*440+36))
            d.text((14,r*440+6),f"{n}  ({li[n][0]})",fill=(20,24,40),font=f(26)); d.line((0,r*440,1560,r*440),fill=(150,160,180),width=2)
        im.save(f"{out}/blatt_{k//4+1:02d}.png")
if __name__=='__main__':
    out=sys.argv[1]; names=sys.argv[2:] or list(s.liste())
    os.makedirs(out,exist_ok=True)
    if not sys.argv[2:]: random.Random(7).shuffle(names)
    main(out,names)
