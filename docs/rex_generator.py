import math
parts = []
cones = []
def cone_(name, r, h, pos, col, a=0, down=False, tilt=0):
    cones.append((name, r, h, pos, col, a, down, tilt))
def conel(name, r, h, origin, a, local, col, down=False, tilt=0):
    o = R(a, local); cone_(name, r, h, (origin[0]+o[0], origin[1]+o[1], origin[2]+o[2]), col, a, down, tilt)
cols = {
 'g': (0.40,0.64,0.47), 'gl': (0.52,0.76,0.58), 'gd': (0.24,0.43,0.31), 'gdd': (0.16,0.30,0.22),
 'b': (0.93,0.87,0.74), 'bd': (0.80,0.73,0.60), 'p': (0.82,0.38,0.45), 'pd': (0.55,0.20,0.27),
 'w': (0.97,0.96,0.92), 'k': (0.06,0.06,0.08), 'am': (0.98,0.74,0.18),
}
def R(a, v):
    lx, ly, lz = v; c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return (lx*c - lz*s, ly, lx*s + lz*c)
def add(name, size, pos, col, a=0):
    parts.append([name, size, list(pos), col, a])
def addl(name, size, origin, a, local, col, extra=0):
    o = R(a, local); add(name, size, (origin[0]+o[0], origin[1]+o[1], origin[2]+o[2]), col, a+extra)

# ---------- spine: tail tip -> neck ----------
pts = [(-5.3,2.62),(-4.6,2.5),(-3.9,2.38),(-3.2,2.27),(-2.5,2.17),(-1.8,2.1),(-1.05,2.07),(-0.2,2.12),(0.6,2.22),(1.2,2.48),(1.62,2.95)]
wh  = [(0.14,0.14),(0.22,0.22),(0.32,0.32),(0.44,0.44),(0.58,0.6),(0.76,0.8),(1.0,1.05),(1.16,1.18),(1.02,1.08),(0.78,0.8)]
for i in range(len(pts)-1):
    (x0,z0),(x1,z1) = pts[i], pts[i+1]
    w,h = wh[i]; L = math.hypot(x1-x0, z1-z0) + 0.12
    a = math.degrees(math.atan2(z1-z0, x1-x0)); c = ((x0+x1)/2, 0, (z0+z1)/2)
    n = f"s{i}"
    add(n, (L,w,h), c, 'g', a)
    addl(n+"top", (L*0.92, w*0.62, 0.07), c, a, (0,0,h/2+0.03), 'gd')
    if i >= 3:
        addl(n+"bel", (L*0.9, w*0.72, 0.06), c, a, (0,0,-h/2-0.02), 'b')
        nb = 3 if i >= 6 else 2
        for j in range(nb):
            lx = -L*0.35 + j*(L*0.7/(nb-1))
            addl(f"{n}bp{j}", (0.07, w*0.74, 0.03), c, a, (lx,0,-h/2-0.055), 'bd')
    if i < 9:
        for j,lx in enumerate((-L*0.22, L*0.2)):
            addl(f"{n}st{j}", (0.09, w+0.025, h*0.5), c, a, (lx,0,h*0.2), 'gd')
            sz = max(0.06, w*0.2)
            addl(f"{n}sc{j}", (sz*1.2, sz*0.6, sz), c, a, (lx+0.05,0,h/2+0.06+sz/2), 'gdd')
    if 6 <= i <= 8:
        for sgn,sd in ((1,'L'),(-1,'R')):
            addl(f"{n}hl{sd}", (L*0.55, 0.03, h*0.25), c, a, (0, sgn*(w/2+0.01), h*0.36), 'gl')

# ---------- head ----------
add("cran", (0.95,0.86,0.62), (1.98,0,3.16), 'g')
add("crantop", (0.8,0.58,0.07), (1.98,0,3.5), 'gd')
add("snout", (0.9,0.72,0.44), (2.86,0,3.06), 'g')
add("snouttop", (0.8,0.42,0.06), (2.86,0,3.3), 'gd')
add("tip", (0.26,0.62,0.38), (3.42,0,3.03), 'g')
add("roof", (1.75,0.62,0.06), (2.6,0,2.83), 'p')
for k,x in enumerate((2.55,2.8,3.05)):
    add(f"bump{k}", (0.12,0.12,0.08), (x,0,3.36), 'gdd')
for sgn,sd in ((1,'L'),(-1,'R')):
    y = sgn
    add(f"brow{sd}", (0.4,0.2,0.15), (2.16,0.33*y,3.52), 'gd')
    add(f"horn{sd}", (0.16,0.13,0.14), (2.22,0.33*y,3.66), 'gdd')
    add(f"sock{sd}", (0.3,0.04,0.24), (2.12,0.432*y,3.25), 'gdd')
    add(f"eye{sd}", (0.22,0.05,0.17), (2.12,0.445*y,3.25), 'am')
    add(f"pup{sd}", (0.06,0.06,0.15), (2.14,0.452*y,3.25), 'k')
    add(f"shine{sd}", (0.04,0.066,0.04), (2.07,0.456*y,3.3), 'w')
    add(f"nos{sd}", (0.1,0.12,0.06), (3.42,0.17*y,3.2), 'k')
    add(f"nrid{sd}", (0.3,0.1,0.06), (3.22,0.2*y,3.26), 'gd')
    add(f"cheek{sd}", (0.34,0.06,0.22), (1.72,0.45*y,3.0), 'gd')
    add(f"lip{sd}", (1.75,0.04,0.07), (2.6,0.36*y,2.86), 'bd')
    add(f"sscale{sd}", (0.5,0.04,0.1), (2.75,0.37*y,3.08), 'gd')
    for t,hh in enumerate([0.12, 0.19, 0.13, 0.23, 0.14, 0.21, 0.12, 0.18, 0.13, 0.16, 0.11]):
        cone_(f"ut{sd}{t}", 0.06, hh, (1.78+0.16*t,0.29*y,2.80-hh/2), 'w', 0, True, [6, -5, 3, -7, 4, -3, 7, -4, 5, -6, 3][t])
for t,hh in enumerate([0.14, 0.18, 0.18, 0.14]):
    cone_(f"utf{t}", 0.055, hh, (3.5,-0.2+0.133*t,2.80-hh/2), 'w', 0, True, [6, -5, 3, -7, 4, -3, 7, -4, 5, -6, 3][t])

# lower jaw (hinged, open)
H = (1.6,0,2.86); ja = -20
addl("jaw", (1.8,0.66,0.26), H, ja, (0.9,0,-0.13), 'g')
addl("jawbot", (1.6,0.5,0.05), H, ja, (0.85,0,-0.285), 'b')
addl("jawin", (1.7,0.56,0.04), H, ja, (0.88,0,0.005), 'pd')
addl("tongue", (1.15,0.34,0.07), H, ja, (0.72,0,0.05), 'p')
for sgn,sd in ((1,'L'),(-1,'R')):
    addl(f"jlip{sd}", (1.7,0.04,0.06), H, ja, (0.9,0.34*sgn,0.0), 'bd')
    addl(f"jscale{sd}", (0.6,0.04,0.08), H, ja, (0.7,0.335*sgn,-0.12), 'gd')
    for t,hh in enumerate([0.11, 0.17, 0.12, 0.2, 0.13, 0.18, 0.12, 0.15, 0.11]):
        conel(f"lt{sd}{t}", 0.055, hh, H, ja, (0.3+0.17*t,0.27*sgn,hh/2), 'w', False, [6, -5, 3, -7, 4, -3, 7, -4, 5, -6, 3][t+1])
for t,hh in enumerate([0.13, 0.16, 0.13]):
    conel(f"ltf{t}", 0.05, hh, H, ja, (1.74,-0.14+0.14*t,hh/2), 'w', False, [6, -5, 3, -7, 4, -3, 7, -4, 5, -6, 3][t])
add("throat", (0.62,0.6,0.34), (1.45,0,2.62), 'b')

# ---------- arms ----------
for sgn,sd in ((1,'L'),(-1,'R')):
    y = 0.56*sgn
    add(f"uarm{sd}", (0.4,0.16,0.18), (1.1,y,1.86), 'g', -50)
    add(f"farm{sd}", (0.32,0.14,0.14), (1.3,y,1.66), 'g', 10)
    add(f"hand{sd}", (0.1,0.16,0.12), (1.47,y,1.68), 'gd')
    for f,dy in enumerate((-0.045,0.045)):
        add(f"fin{sd}{f}", (0.14,0.04,0.05), (1.58,y+dy,1.64), 'w', -35)

# ---------- legs (walking pose) ----------
lowest = []
for sgn,sd,a in ((1,'L',22),(-1,'R',-12)):
    Hp = (-0.3, 0.63*sgn, 1.78)
    addl(f"thighU{sd}", (0.95,0.52,0.54), Hp, a, (0,0,-0.2), 'g')
    addl(f"thighD{sd}", (0.74,0.47,0.52), Hp, a, (0.06,0,-0.66), 'g')
    kn = R(a,(0,0,-0.9)); K = (Hp[0]+kn[0], Hp[1], Hp[2]+kn[2])
    b = a - 45
    addl(f"shin{sd}", (0.45,0.4,0.82), K, b, (0,0,-0.36), 'g')
    addl(f"knee{sd}", (0.22,0.42,0.22), K, b, (0.16,0,0.0), 'gd')
    an = R(b,(0,0,-0.72)); A = (K[0]+an[0], K[1], K[2]+an[2])
    c = b + 62
    addl(f"meta{sd}", (0.35,0.35,0.56), A, c, (0,0,-0.24), 'g')
    addl(f"mscale{sd}", (0.06,0.37,0.4), A, c, (0.18,0,-0.24), 'gd')
    fe = R(c,(0,0,-0.48)); F = (A[0]+fe[0], A[1], A[2]+fe[2])
    add(f"foot{sd}", (0.52,0.44,0.15), (F[0]+0.12, F[1], F[2]-0.03), 'gd')
    for t,dy in enumerate((-0.15,0,0.15)):
        add(f"toe{sd}{t}", (0.24,0.11,0.11), (F[0]+0.46, F[1]+dy, F[2]-0.04), 'gd')
        add(f"claw{sd}{t}", (0.12,0.08,0.09), (F[0]+0.62, F[1]+dy, F[2]-0.06), 'w', -25)
    add(f"dew{sd}", (0.1,0.07,0.08), (F[0]-0.18, F[1]+0.2*sgn, F[2]+0.04), 'w', 20)
    lowest.append(F[2]-0.105)

dz = -min(lowest)
out = []
for n,c in cols.items():
    out.append(f"{n} = ({c[0]}, {c[1]}, {c[2]})")
for name,(sx,sy,sz),(x,y,z),col,a in parts:
    rot = f" | rot(0, {-a:.2f}, 0)" if abs(a) > 0.01 else ""
    out.append(f"{name} = box({sx:.3f}, {sy:.3f}, {sz:.3f}){rot} | move({x:.3f}, {y:.3f}, {z+dz:.3f}) | color({col})")
for name,r,h,(x,y,z),col,a,down,tilt in cones:
    rr = " | rot(180, 0, 0)" if down else ""
    pitch = -a + tilt
    out.append(f"{name} = cone({r:.3f}, 0.0, {h:.3f}, segs=4) | rot(0, 0, 45) | scale(1, 0.75, 1){rr} | rot(0, {pitch:.2f}, 0) | move({x:.3f}, {y:.3f}, {z+dz:.3f}) | color({col})")
open('rex7.forma','w').write("\n".join(out)+"\n")
print(len(parts) + len(cones), "Teile")
