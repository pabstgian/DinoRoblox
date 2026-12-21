# Icons fuer die Waehrung der Drachenwelt (21.12.2026). Aufruf: blender --background --factory-startup --python waehrung.py -- <schuppe2|glut|auge|kralle|kristall> <Ausgabe.png>
import bpy, sys, math
from mathutils import Vector, Matrix
KIND, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def lin(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return [x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]
def mat(name, stops, metallic=0., rough=.25, glow=0., axis="Y", lo=-1., hi=1., coat=1.):
    """Farbverlauf entlang einer Objektachse; axis R = Abstand zur Mitte."""
    m=bpy.data.materials.new(name); m.use_nodes=True; n,l=m.node_tree.nodes,m.node_tree.links; p=n["Principled BSDF"]
    co=n.new("ShaderNodeTexCoord"); 
    if axis=="R":
        s=n.new("ShaderNodeVectorMath"); s.operation="MULTIPLY"; s.inputs[1].default_value=(1,1,0); l.new(co.outputs["Object"],s.inputs[0])
        v=n.new("ShaderNodeVectorMath"); v.operation="LENGTH"; l.new(s.outputs[0],v.inputs[0]); src=v.outputs["Value"]
    else:
        s=n.new("ShaderNodeSeparateXYZ"); l.new(co.outputs["Object"],s.inputs[0]); src=s.outputs[axis]
    r=n.new("ShaderNodeMapRange"); r.inputs[1].default_value=lo; r.inputs[2].default_value=hi; l.new(src,r.inputs[0])
    c=n.new("ShaderNodeValToRGB"); e=c.color_ramp.elements
    while len(e)<len(stops): e.new(.5)
    for i,(pos,h) in enumerate(stops): e[i].position=pos; e[i].color=(*lin(h),1)
    l.new(r.outputs[0],c.inputs[0]); l.new(c.outputs[0],p.inputs["Base Color"]); l.new(c.outputs[0],p.inputs["Emission Color"])
    p.inputs["Emission Strength"].default_value=glow; p.inputs["Metallic"].default_value=metallic; p.inputs["Roughness"].default_value=rough
    p.inputs["Coat Weight"].default_value=coat; p.inputs["Coat Roughness"].default_value=.05
    return m
def mesh(name, v, f, m, smooth=40):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(x) for x in v],[],f); me.materials.append(m)
    me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(smooth))
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); return o
def spline(pts, n=160):
    """Geschlossene Catmull-Rom-Kurve; Punkt mit drittem Wert 1 = Spitze (doppelt)."""
    P=[]
    for q in pts: P += [Vector(q[:2])]*(2 if len(q)>2 else 1)
    k=len(P); out=[]
    for i in range(n):
        t=i*k/n; a=int(t); u=t-a; p0,p1,p2,p3=(P[(a+j-1)%k] for j in range(4))
        out.append(.5*((2*p1)+(p2-p0)*u+(2*p0-5*p1+4*p2-p3)*u*u+(3*p1-p0-3*p2+p3)*u**3))
    return out
def dome(name, line, centre, height, m, rings=26, ridge=0., power=.5, base=0., back=.25):
    v=[]; f=[]; n=len(line); c=Vector(centre)
    for i in range(rings+1):
        q=i/rings
        for p in line:
            x=c+(p-c)*q; z=base+height*(max(1-q**2.4,0))**power
            if ridge: z+=ridge*math.exp(-((x.x-c.x)/.11)**2)*(1-q**4)
            v.append((x.x,x.y,z))
    for i in range(rings):
        for j in range(n): f.append((i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n))
    s=len(v); v+=[(p.x,p.y,base-back) for p in line]; f+=[((rings)*n+j,s+j,s+(j+1)%n,(rings)*n+(j+1)%n) for j in range(n)]
    return mesh(name,v,f,m)
def rim(name, line, rad, m, z=0., flat=1.):
    v=[]; f=[]; n=len(line); k=14
    for i,p in enumerate(line):
        t=(line[(i+1)%n]-line[i-1]); t=t.normalized() if t.length>1e-5 else Vector((1,0)); nn=Vector((t.y,-t.x))
        for j in range(k):
            a=2*math.pi*j/k; q=p+nn*rad*math.cos(a); v.append((q.x,q.y,z+rad*flat*math.sin(a)))
    for i in range(n):
        for j in range(k): f.append((i*k+j,((i+1)%n)*k+j,((i+1)%n)*k+(j+1)%k,i*k+(j+1)%k))
    return mesh(name,v,f,m,70)
def group(objs, loc=(0,0,0), rot=(0,0,0), scale=1.):
    M=Matrix.Translation(loc)@Matrix.Rotation(math.radians(rot[2]),4,"Z")@Matrix.Rotation(math.radians(rot[0]),4,"X")@Matrix.Rotation(math.radians(rot[1]),4,"Y")@Matrix.Scale(scale,4)
    for o in objs: o.matrix_world=M
GOLD=[(0,"b85c08"),(.45,"ffb41e"),(1,"fff08a")]
if KIND in ("schuppe","schuppe2"):
    # Drachenschuppe: oben rund, unten spitz, mit Wachstumsrillen, Mittelgrat und glattem Goldrand
    line=spline([(0,1.16),(.46,1.0),(.8,.62),(.88,.12),(.72,-.44),(.42,-.95),(.1,-1.27),(-.1,-1.27),(-.42,-.95),(-.72,-.44),(-.88,.12),(-.8,.62),(-.46,1.0)],260)
    def scalemat(name, stops):
        m=mat(name,stops,.12,.24,.16,"Y",-1.25,1.0,.65); return m
    def body(tag, stops):
        n=len(line); rings=90; c=Vector((0,.18)); v=[]; f=[]
        for i in range(rings+1):
            q=i/rings
            for p in line:
                x=c+(p-c)*q
                z=.36*max(1-q**2.6,0)**.55
                z+=.13*math.exp(-(abs(x.x)/.10)**1.6)*(1-q**5)                      # Mittelgrat
                w=(q*4.2)%1.0; z+=.05*(w**3)*(1 if q>.24 else 0)*(1-q**6)              # Wachstumsrillen
                v.append((x.x,x.y,z))
        for i in range(rings):
            for j in range(n): f.append((i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n))
        s0=len(v); v+=[(p.x,p.y,-.2) for p in line]; f+=[(rings*n+j,s0+j,s0+(j+1)%n,rings*n+(j+1)%n) for j in range(n)]
        return [mesh("s"+tag,v,f,scalemat("m"+tag,stops),50), rim("r"+tag,line,.115,mat("g"+tag,GOLD,.9,.22,.16,"Y",-1.3,1.1),.03,1.15)]
    group(body("a",[(0,"086a4e"),(.45,"12c98a"),(1,"a8ffcf")]),(-.62,-.1,-.8),(0,-6,25),.86)
    group(body("b",[(0,"3a1aa8"),(.45,"8a4dff"),(1,"dcb4ff")]),(.62,-.1,-.8),(0,6,-25),.86)
    group(body("c",[(0,"9c0420"),(.42,"f5203a"),(.75,"ff5a2a"),(1,"ffb23e")]),(0,.1,.15),(-5,0,0),1.1)
elif KIND=="glut":
    outer=spline([(.12,1.42,1),(.3,.85),(.62,.52),(.7,.92,1),(.98,.1),(.82,-.6),(.42,-1.02),(0,-1.12),(-.42,-1.02),(-.84,-.6),(-.96,.02),(-.72,.5),(-.62,.86,1),(-.36,.62),(-.12,.98)],220)
    mid=[Vector((p.x*.7,p.y*.68-.24)) for p in outer]; core=[Vector((p.x*.4,p.y*.42-.46)) for p in outer]
    a=dome("o",outer,(0,-.25),.42,mat("o",[(0,"c40c10"),(.45,"ff3a10"),(1,"ff7a18")],.1,.18,.35,"Y",-1.1,1.4))
    b=dome("i",mid,(0,-.42),.24,mat("i",[(0,"ff7a00"),(.5,"ffa818"),(1,"ffd23c")],0,.2,.75,"Y",-1.,.75),base=.34)
    c=dome("k",core,(0,-.55),.16,mat("k",[(0,"ffd84a"),(1,"fffbd0")],0,.2,1.1,"Y",-.95,.15),base=.54)
    group([a,b,c],(0,-.12,0),(-4,0,0))
elif KIND=="kralle":
    # Drachenkralle: gebogenes Horn mit Goldfassung und Edelstein
    def claw(tag, stops, bend=1.):
        N,K=90,40; v=[]; f=[]
        P=lambda t: Vector((-.62+1.5*math.sin(t*1.75)*.62*bend, 1.0-2.25*t+.42*t*t, 0))
        for i in range(N+1):
            t=i/N; p=P(t); d=(P(min(t+.01,1.01))-P(t-.01)).normalized(); nn=Vector((d.y,-d.x,0))
            r=.47*(1-t**1.7)**.8+.004
            for j in range(K):
                a=2*math.pi*j/K; q=p+nn*r*math.cos(a)+Vector((0,0,1))*r*.85*math.sin(a); v.append(q)
        for i in range(N):
            for j in range(K): f.append((i*K+j,i*K+(j+1)%K,(i+1)*K+(j+1)%K,(i+1)*K+j))
        o=[mesh("c"+tag,v,f,mat("c"+tag,stops,.05,.22,.12,"Y",-.95,.95,.8),60)]
        for t0,rad in ((.02,.54),(.2,.52)):
            p=P(t0); d=(P(t0+.01)-P(t0-.01)).normalized(); nn=Vector((d.y,-d.x,0)); w=[]; g=[]
            for i in range(64):
                a=2*math.pi*i/64
                for j in range(14):
                    b=2*math.pi*j/14; R=rad+.09*math.cos(b); w.append(p+nn*R*math.cos(a)+Vector((0,0,1))*R*.88*math.sin(a)+d*.09*math.sin(b))
            for i in range(64):
                for j in range(14): g.append((i*14+j,((i+1)%64)*14+j,((i+1)%64)*14+(j+1)%14,i*14+(j+1)%14))
            o.append(mesh("k"+tag+str(t0),w,g,mat("k"+tag+str(t0),GOLD,.9,.2,.16,"Y",.4,1.2),70))
        p=P(.11); gem=[Vector((p.x+.2*math.cos(2*math.pi*i/60),p.y+.2*math.sin(2*math.pi*i/60))) for i in range(60)]
        o.append(dome("e"+tag,gem,(p.x,p.y),.16,mat("e"+tag,[(0,"0a7a4a"),(1,"5dffb0")],.1,.08,.5,"Y",p.y-.2,p.y+.2),base=.42)); o.append(rim("er"+tag,gem,.05,mat("er"+tag,GOLD,.9,.2,.2,"Y",.4,1.2),.45))
        return o
    group(claw("a",[(0,"6b4a86"),(.5,"b79ad0"),(1,"efe2ff")]),(-.62,-.16,-1.0),(0,0,-20),.84)
    group(claw("b",[(0,"7a4a28"),(.3,"e9c38c"),(.7,"fff3d8"),(1,"ffffff")]),(.2,-.14,.2),(0,0,-10),1.02)
elif KIND=="kristall":
    # Drachenkristall: Gruppe geschliffener Kristalle
    def shard(tag, h, r, stops):
        v=[]; f=[]; n=6
        for y,q in ((-h*.5,.55),(-h*.34,1.),(h*.2,.92),):
            for j in range(n): a=2*math.pi*(j+.5)/n; v.append((r*q*math.cos(a),y+(.06*r if j%2 else 0),r*q*math.sin(a)))
        v+=[(0,h*.56,0),(0,-h*.62,0)]; t,b=len(v)-2,len(v)-1
        for i in range(2):
            for j in range(n): f.append((i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n))
        for j in range(n): f.append((2*n+j,t,2*n+(j+1)%n)); f.append((j,(j+1)%n,b))
        o=mesh("s"+tag,v,f,mat("s"+tag,stops,.05,.1,.38,"Y",-h*.6,h*.56),1); 
        for p in o.data.polygons: p.use_smooth=False
        bv=o.modifiers.new("b","BEVEL"); bv.width=.035; bv.segments=2
        return [o]
    B=[(0,"1b2fd0"),(.45,"2f8dff"),(1,"b8f4ff")]; V=[(0,"4a18c0"),(.5,"9a5cff"),(1,"f0d0ff")]
    group(shard("l",1.9,.42,V),(-.62,-.32,-.5),(8,18,26),1.); group(shard("r",1.75,.4,V),(.64,-.38,-.5),(8,-14,-28),1.)
    group(shard("m",2.7,.6,B),(0,.05,.2),(10,12,0),1.); group(shard("k",1.0,.3,B),(-.3,-.86,.8),(8,6,14),1.); group(shard("j",.85,.27,B),(.42,-.9,.8),(8,-9,-18),1.)
else:
    circ=lambda r,n=160:[Vector((r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n))) for i in range(n)]
    g=mat("g",GOLD,.95,.2,.12,"Y",-1.25,1.25)
    disc=dome("d",circ(1.2),(0,0),.05,mat("d",[(0,"8a3c06"),(1,"e08a14")],.8,.3,.05,"Y",-1.2,1.2))
    parts=[disc,rim("r",circ(1.17),.15,g,.05)]
    for i in range(14):
        a=2*math.pi*i/14; t=[Vector((.0,.2)),Vector((.13,-.02)),Vector((0,-.1)),Vector((-.13,-.02))]
        R=Matrix.Rotation(a-math.pi/2,2); ln=[R@(p*.9)+Vector((math.cos(a),math.sin(a)))*.93 for p in spline([(q.x,q.y) for q in t],32)]
        parts.append(dome(f"z{i}",ln,Vector((math.cos(a),math.sin(a)))*.93,.1,g,6,base=.05,back=.05))
    eye=spline([(.86,0,1),(.45,.5),(0,.66),(-.45,.5),(-.86,0,1),(-.45,-.5),(0,-.66),(.45,-.5)])
    parts.append(dome("e",eye,(0,0),.34,mat("e",[(0,"fff27a"),(.45,"ff9a14"),(1,"b80a14")],0,.08,.55,"R",0,.8),base=.06))
    parts.append(rim("er",eye,.07,mat("er",[(0,"3a0a10"),(1,"6a1218")],.2,.4),.12))
    pup=[Vector((p.x*.17,p.y*.86)) for p in eye]; pup=spline([(0,.52,1),(.13,0),(0,-.52,1),(-.13,0)])
    parts.append(dome("p",pup,(0,0),.05,mat("p",[(0,"140206"),(1,"140206")],0,.1),base=.37,back=.2))
    group(parts,(0,0,0),(-6,0,0),1.0)
cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(cam); cam.data.type="ORTHO"; cam.data.ortho_scale=3.22 if KIND=="schuppe2" else 3.1; cam.location=(0,0,8); sc.camera=cam
def light(loc,e,size,h="ffffff"):
    d=bpy.data.lights.new("l","AREA"); d.shape="DISK"; d.energy=e; d.size=size; d.color=lin(h); o=bpy.data.objects.new("l",d); sc.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector((0,0,0))-Vector(loc)).to_track_quat("-Z","Y").to_euler()
light((-2.5,4,5),420,2.2,"fff4dd"); light((4,-1,4),130,3,"cfe4ff"); light((0,-4,3),90,3,"ffc8a0")
w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.75,.8,.95,1); w.node_tree.nodes["Background"].inputs[1].default_value=.55
sc.render.engine="CYCLES"; sc.cycles.samples=160; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform="Standard"
try:
    pr=bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type="OPTIX"; pr.get_devices(); [setattr(d,"use",True) for d in pr.devices]; sc.cycles.device="GPU"
except Exception as x: print(x)
sc.render.resolution_x=sc.render.resolution_y=512; sc.render.filepath=OUT; bpy.ops.render.render(write_still=True)
