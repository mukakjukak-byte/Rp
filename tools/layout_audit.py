"""Проверка расстановки города: машины в зданиях/друг в друге, предметы на проезжей части,
деревья в фонарях, фасады не к дороге. Запуск: python3 tools/layout_audit.py"""
import math, runpy, sys, io, contextlib
sys.argv=['x']
buf=io.StringIO()
with contextlib.redirect_stdout(buf):
    g = runpy.run_path('tools/city_layout.py')
items=g['items']; size=g['size']; MAP=g['MAP']
def fp(it, shrink=0.0):
    if "fp" in it:
        f = it["fp"]; return (f[0]+shrink, f[1]+shrink, f[2]-shrink, f[3]-shrink)
    w,h,d = size(it["key"], it["s"]) if it["kind"]!="hill" else (0,0,0)
    if abs(math.sin(it["yaw"]))>0.7: w,d=d,w
    return (it["x"]-w/2+shrink, it["z"]-d/2+shrink, it["x"]+w/2-shrink, it["z"]+d/2-shrink)
def ov(a,b): return a[0]<b[2] and b[0]<a[2] and a[1]<b[3] and b[1]<a[3]
def cell(x,z):
    cx,cz=int(x//12),int(z//12)
    if 0<=cz<len(MAP) and 0<=cx<len(MAP[cz]): return MAP[cz][cx]
    return "."
def carriage(x,z):
    # на проезжей части дороги: клетка '#', и не в полосе тротуара (2 м у края без соседней дороги)
    if cell(x,z)!="#": return False
    cx,cz=int(x//12),int(z//12); lx,lz=x-cx*12,z-cz*12
    road=lambda dx,dz: cell((cx+dx)*12+6,(cz+dz)*12+6)=="#"
    if not road(0,-1) and lz<2: return False
    if not road(0,1) and lz>10: return False
    if not road(-1,0) and lx<2: return False
    if not road(1,0) and lx>10: return False
    # углы перекрёстка — тротуар
    if (lx<2 or lx>10) and (lz<2 or lz>10): return False
    return True
from collections import Counter
issues=Counter(); ex={}
def rep(kind,msg):
    issues[kind]+=1; ex.setdefault(kind,[]).append(msg)
blds=[i for i in items if i["kind"]=="building"]
cars=[i for i in items if i["kind"]=="car"]
solid=[i for i in items if i["kind"] in ("tree","lamp","bush")]
props=[i for i in items if i["group"]=="Props" and i["kind"] not in ("flat",)]
for c in cars:
    f=fp(c,0.15)
    for b in blds:
        if ov(f,fp(b)): rep("машина в здании",(c["key"],c["x"],c["z"],b["key"])); break
    for o in solid+props:
        if o is c: continue
        if f[0]<o["x"]<f[2] and f[1]<o["z"]<f[3]: rep("предмет внутри машины",(o["key"],o["x"],o["z"],c["key"])); break
for i,a in enumerate(cars):
    for b in cars[i+1:]:
        if ov(fp(a,0.1),fp(b,0.1)): rep("машины друг в друге",(a["key"],a["x"],a["z"],b["x"],b["z"]))
for o in solid+props:
    if carriage(o["x"],o["z"]): rep("на проезжей части: "+o["kind"],(o["key"],round(o["x"],1),round(o["z"],1)))
for o in solid+props:
    for b in blds:
        # у деревьев и фонарей считаем только ствол/столб (крона и плечо фонаря висят над тротуаром)
        pole = o["kind"] in ("tree", "lamp")
        if ov(fp(o,0.05) if not pole else (o["x"]-0.3,o["z"]-0.3,o["x"]+0.3,o["z"]+0.3), fp(b,0.1)):
            rep("задевает здание: "+o["kind"],(o["key"],round(o["x"],1),round(o["z"],1),b["key"])); break
# близко: дерево/фонарь/скамейка в одной точке
pts=solid+props
for i,a in enumerate(pts):
    for b in pts[i+1:]:
        if abs(a["x"]-b["x"])<0.6 and abs(a["z"]-b["z"])<0.6 and a["y"]==b["y"] and a["kind"]!="stack" and b["kind"]!="stack" \
                and not ("ree" in a["key"] and b["key"]=="carto_Cube_041") and not ("ree" in b["key"] and a["key"]=="carto_Cube_041"): rep("в одной точке",(a["key"],b["key"],round(a["x"],1),round(a["z"],1)))
# фасады: +Z повернутый на yaw должен смотреть к ближайшей дороге
FLIP=g["FLIP"]
for b in blds:
    if b["key"] in FLIP or b["key"].startswith("special:"): continue   # у этих вход сзади модели — развёрнуты специально
    f=fp(b); fx,fz=math.sin(b["yaw"]),math.cos(b["yaw"])
    def dist(dx,dz):
        cx=(f[0]+f[2])/2; cz=(f[1]+f[3])/2
        hx=(f[2]-f[0])/2; hz=(f[3]-f[1])/2
        for s in range(0,40):
            px=cx+dx*(hx+s); pz=cz+dz*(hz+s)
            if cell(px,pz)=="#": return s
        return 99
    d={k:dist(*v) for k,v in {"N":(0,-1),"S":(0,1),"W":(-1,0),"E":(1,0)}.items()}
    face="S" if fz>0.7 else "N" if fz<-0.7 else "E" if fx>0.7 else "W"
    best=min(d.values())
    if d[face]>best+8 and d[face]>10: rep("фасад не к дороге",(b["key"],round(b["x"]),round(b["z"]),face,d))
for k,v in issues.items():
    print(k, v)
    for e in ex[k][:60]: print("   ", e)
print("--- близко (<1.3 м) дерево/фонарь/светофор/скамейка")
keys=("tree","lamp")
pts=[i for i in items if i["kind"] in ("tree","lamp") or i["key"].startswith("special:traffic") or i["key"].startswith("special:bench") or "hydrant" in i["key"]]
n=0
for i,a in enumerate(pts):
    for b in pts[i+1:]:
        d=math.hypot(a["x"]-b["x"],a["z"]-b["z"])
        if d<1.3 and abs(a.get("y",0)-b.get("y",0))<0.1:
            n+=1
            if n<40: print("  ",a["key"],b["key"],round(a["x"],1),round(a["z"],1),round(d,2))
print("всего",n)
