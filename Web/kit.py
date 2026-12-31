import bpy,bmesh,math,random,struct,base64,json
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
random.seed(4)
def H(s): return tuple(int(s[i:i+2],16) for i in (0,2,4))
WHITE,CREAM,SAND='fff8ea','f3e2c0','e8cf9a'
RED,BRICK,TERRA='e2503c','b8543f','d9764a'
WOOD,DWOOD,THATCH='a56b3f','6f4630','dcb25e'
STONE,DSTONE,SLATE='c9c3b6','8f8c88','4d6076'
LEAF,DLEAF,LIME='4fa04a','2f7a48','8cc152'
GLASS,TEAL,NAVY='6fb7cf','2f9c9a','2c4a68'
YEL,GOLD,STEEL='ffc93c','e0a72e','aab7c0'
WIN='ffd98a'
class M:
    def __init__(s): s.parts=[]
    def add(s,bm,col,glow=0,smooth=False,bev=0,seg=2):
        if bev:
            es=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>.5]
            bmesh.ops.bevel(bm,geom=es,offset=bev,segments=seg,profile=.6,affect='EDGES',clamp_overlap=True)
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
        bm.normal_update()
        s.parts.append((bm,H(col),glow,smooth)); return bm
    def box(s,x,y,z,w,d,h,col,rz=0,bev=.025,glow=0,rx=0,ry=0):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
        m=Matrix.Translation((x,y,z+h/2))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(ry,4,'Y')@Matrix.Rotation(rx,4,'X')@Matrix.Diagonal((w,d,h,1))
        bm.transform(m); return s.add(bm,col,glow,False,min(bev,w*.3,d*.3,h*.3) if bev else 0)
    def cyl(s,x,y,z,r,h,col,r2=None,n=14,rot=None,glow=0,bev=0,smooth=True):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
        m=Matrix.Translation((0,0,h/2))
        if rot: m=rot@m
        bm.transform(Matrix.Translation((x,y,z))@m); return s.add(bm,col,glow,smooth,bev)
    def ball(s,x,y,z,r,col,sc=(1,1,1),sub=2,rough=0,glow=0,smooth=True):
        bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=r)
        for v in bm.verts:
            v.co*=1+random.uniform(-rough,rough); v.co=Vector((v.co.x*sc[0],v.co.y*sc[1],v.co.z*sc[2]))+Vector((x,y,z))
        return s.add(bm,col,glow,smooth)
    def roof(s,x,y,z,w,d,h,col,over=.07,hip=0,t=.05):
        # 厚みのある切妻/寄棟
        w2,d2=w/2+over,d/2+over; bm=bmesh.new()
        r=d2-hip
        P=[(-w2,-d2,0),(w2,-d2,0),(w2,d2,0),(-w2,d2,0),(-w2,-d2,t),(w2,-d2,t),(w2,d2,t),(-w2,d2,t),(0,-r,h+t),(0,r,h+t)]
        v=[bm.verts.new((p[0]+x,p[1]+y,p[2]+z)) for p in P]
        for f in [(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,8),(6,7,9),(5,6,9,8),(7,4,8,9)]: bm.faces.new([v[i] for i in f])
        return s.add(bm,col,0,False,.018)
    def wins(s,x,y,z,w,d,h,nx,ny,nz,sz=(.09,.12),col=WIN,frac=1):
        for k in range(nz):
            zz=z+h*(k+.5)/nz-sz[1]/2
            for i in range(nx):
                xx=x-w/2+w*(i+.5)/nx
                for sg in(-1,1):
                    if random.random()<frac: s.box(xx,y+sg*d/2,zz,sz[0],.02,sz[1],col,bev=0,glow=1)
            for i in range(ny):
                yy=y-d/2+d*(i+.5)/ny
                for sg in(-1,1):
                    if random.random()<frac: s.box(x+sg*w/2,yy,zz,.02,sz[0],sz[1],col,bev=0,glow=1)
A={}
def asset(f): m=M(); f(m); A[f.__name__]=m; return f
RX=lambda a:Matrix.Rotation(a,4,'X'); RY=lambda a:Matrix.Rotation(a,4,'Y'); RZ=lambda a:Matrix.Rotation(a,4,'Z')
@asset
def palm(m):
    p=Vector((0,0,0))
    for i in range(7):
        a=.05*i; m.cyl(p.x,p.y,p.z,.075-.006*i,.23,'a87b4d' if i%2 else '95683f',.06-.005*i,8,RY(a)); p+=Vector((math.sin(a)*.21,0,math.cos(a)*.21))
    for k in range(8):
        a=k*math.tau/8+.2; L=.78+.1*(k%2)
        bm=bmesh.new(); N=6; rows=[]
        for i in range(N+1):
            t=i/N; r=L*t; z=.24*math.sin(t*2.2)-.42*t*t; w=.15*math.sin(math.pi*min(1,t*.93+.07))**.7
            rows.append([bm.verts.new(q) for q in((r,-w,z-.06*w/.15),(r,0,z+.03),(r,w,z-.06*w/.15),(r,0,z-.015))])
        for i in range(N):
            for j in range(4): bm.faces.new((rows[i][j],rows[i+1][j],rows[i+1][(j+1)%4],rows[i][(j+1)%4]))
        bm.transform(Matrix.Translation(p)@RZ(a)); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,LEAF if k%2 else '6bb04c')
    for k in range(3): m.ball(p.x+.07*math.cos(k*2.1),p.y+.07*math.sin(k*2.1),p.z-.06,.055,DWOOD,sub=1)
@asset
def tree(m):
    m.cyl(0,0,0,.06,.4,DWOOD,.045,8)
    for x,y,z,r,c in((0,0,.62,.3,LEAF),(.17,.08,.5,.22,DLEAF),(-.16,.1,.52,.21,'5cae4e'),(.02,-.17,.52,.2,'5cae4e')): m.ball(x,y,z,r,c,sub=2,rough=.05)
@asset
def pine(m):
    m.cyl(0,0,0,.05,.25,DWOOD,n=8)
    for i in range(4): m.cyl(0,0,.18+i*.2,.33-.07*i,.34,['27694a','2f7a50','37875a','459665'][i],.02,9,smooth=False)
@asset
def rock(m):
    m.ball(0,0,.1,.3,DSTONE,(1,.8,.7),1,.16,smooth=False); m.ball(.27,.1,.05,.17,STONE,(1,1,.8),1,.16,smooth=False)
@asset
def bush(m):
    for x,y,r,c in((0,0,.16,LEAF),(.14,.05,.12,LIME),(-.1,.09,.11,DLEAF)): m.ball(x,y,r*.7,r,c,sub=1,rough=.06)
@asset
def fire(m):
    for k in range(5): a=k*math.tau/5; m.cyl(.16*math.cos(a),.16*math.sin(a),.02,.035,.3,WOOD,n=7,rot=RZ(a)@RY(-.95))
    for k in range(9): a=k*math.tau/9; m.ball(.25*math.cos(a),.25*math.sin(a),.03,.055,STONE,sub=1,rough=.1)
    m.cyl(0,0,.05,.1,.36,'ff7a2b',0,7,glow=1); m.cyl(.03,.02,.05,.06,.24,'ffe07a',0,7,glow=1)
@asset
def hut(m):
    m.cyl(0,0,0,.36,.34,'c99a5e',.34,12,smooth=False); m.cyl(0,0,.3,.52,.5,THATCH,.03,12,smooth=False); m.cyl(0,0,.55,.27,.3,'c99b48',.02,12,smooth=False)
    m.box(0,-.35,0,.17,.05,.26,DWOOD); m.box(0,-.375,.03,.1,.02,.18,WIN,bev=0,glow=1)
@asset
def field(m):
    m.box(0,0,0,1.0,1.0,.05,'8a5a3a')
    for i in range(6):
        c=['e3b93f','e3b93f','7dbb4a','7dbb4a','e3b93f','d46a3a'][i]
        for j in range(9): m.cyl(-.42+i*.168,-.42+j*.105,.05,.05,.15+.03*((i*j)%3),c,.02,5,smooth=False)
    for x in(-.52,.52):
        for j in range(4): m.box(x,-.48+j*.32,0,.035,.035,.17,WOOD,bev=0)
        m.box(x,0,.1,.025,1.0,.03,WOOD,bev=0)
def house(m,wall,roof,L=.72,W=.58,h=.4,two=False):
    if two: h=.72
    m.box(0,0,0,W+.05,L+.05,.07,STONE); m.box(0,0,.05,W,L,h,wall)
    m.roof(0,0,.05+h,W,L,.32,roof); 
    g=bmesh.new()
    for sg in(-1,1): 
        v=[g.verts.new(p) for p in((-W/2,sg*L/2,.05+h),(W/2,sg*L/2,.05+h),(0,sg*L/2,.05+h+.29))]; g.faces.new(v if sg<0 else v[::-1])
    m.add(g,wall)
    m.box(.15,.18,h+.2,.1,.1,.3,BRICK)
    m.box(0,-L/2-.01,.05,.15,.05,.27,DWOOD)
    for k in range(2 if two else 1):
        z=.2+k*.33
        for y in(-.17,.17):
            for sg in(-1,1): m.box(sg*W/2,y,z,.03,.13,.14,WIN,bev=0,glow=1); m.box(sg*(W/2+.015),y,z-.03,.05,.17,.025,WHITE,bev=0)
        if k or not two:
            for sx in(-1,1): m.box(sx*.18,-L/2,z,.11,.03,.13,WIN,bev=0,glow=1)
@asset
def house_a(m): house(m,WHITE,RED)
@asset
def house_b(m): house(m,CREAM,TERRA,.8,.55)
@asset
def house_c(m): house(m,'d7e6e0',SLATE,.7,.6,two=True)
@asset
def house_d(m): house(m,'f6cf8f',BRICK,.66,.56,two=True)
@asset
def windmill(m):
    m.cyl(0,0,0,.36,.95,WHITE,.24,10,smooth=False); m.cyl(0,0,.93,.31,.3,RED,.03,10,smooth=False); m.box(0,-.33,0,.16,.08,.28,DWOOD); m.box(0,-.28,.5,.1,.05,.13,WIN,bev=0,glow=1)
@asset
def sails(m):
    m.ball(0,0,0,.06,DWOOD,sub=1)
    for k in range(4):
        r=RY(k*math.pi/2); 
        for args in((0,0,.32,.035,.03,.64,WOOD),(.075,.0,.36,.12,.015,.5,WHITE)):
            x,y,z,w,d,h,c=args; bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bm.transform(r@Matrix.Translation((x,y,z))@Matrix.Diagonal((w,d,h,1))); m.add(bm,c)
@asset
def church(m):
    m.box(0,.12,0,.6,.95,.6,STONE); m.roof(0,.12,.6,.6,.95,.42,SLATE); m.box(0,-.48,0,.36,.36,1.15,STONE); m.cyl(0,-.48,1.15,.29,.7,SLATE,.01,4,RZ(math.pi/4),smooth=False)
    m.box(0,-.665,.75,.14,.02,.22,WIN,bev=0,glow=1); m.box(0,-.665,0,.17,.03,.3,DWOOD,bev=0)
    for y in(-.1,.15,.4):
        for sg in(-1,1): m.box(sg*.3,y,.2,.02,.1,.26,WIN,bev=0,glow=1)
@asset
def lighthouse(m):
    m.cyl(0,0,0,.42,.14,STONE,.38,16)
    for i in range(5): m.cyl(0,0,.14+i*.3,.29-.028*i,.301,RED if i%2 else WHITE,.262-.028*i,20)
    m.cyl(0,0,1.64,.24,.06,DSTONE,n=16); m.cyl(0,0,1.7,.12,.24,'fff0b0',n=12,glow=1); m.cyl(0,0,1.94,.18,.2,RED,.01,16)
@asset
def castle(m):
    m.box(0,0,0,2.3,2.0,.35,DSTONE,bev=.06); 
    for sx in(-1,1):
        for sy in(-1,1):
            m.cyl(sx*1.02,sy*.87,0,.3,1.25,STONE,.27,14); m.cyl(sx*1.02,sy*.87,1.25,.34,.12,DSTONE,n=14); m.cyl(sx*1.02,sy*.87,1.36,.33,.7,NAVY if sx*sy>0 else SLATE,.01,14)
            m.box(sx*1.02,sy*1.155,.75,.08,.03,.18,WIN,bev=0,glow=1)
    for sy in(-1,1):
        m.box(0,sy*.87,.3,1.6,.18,.6,STONE)
        for i in range(8): m.box(-.7+i*.2,sy*.87,.88,.1,.2,.12,STONE,bev=.01)
    for sx in(-1,1):
        m.box(sx*1.02,0,.3,.18,1.3,.6,STONE)
        for i in range(6): m.box(sx*1.02,-.5+i*.2,.88,.2,.1,.12,STONE,bev=.01)
    m.box(0,-.97,.3,.42,.06,.45,DWOOD)
    m.box(0,.05,.3,1.05,.9,1.25,CREAM,bev=.03); m.roof(0,.05,1.55,1.05,.9,.5,NAVY,.08,.2); m.wins(0,.05,.75,1.05,.9,.8,4,3,2,(.1,.17))
    m.cyl(.3,.2,1.5,.2,1.1,CREAM,.18,14); m.cyl(.3,.2,2.6,.26,.75,NAVY,.01,14); m.cyl(-.36,-.1,1.4,.15,.75,CREAM,n=12); m.cyl(-.36,-.1,2.15,.2,.55,NAVY,.01,12)
    m.cyl(.3,.2,3.3,.012,.42,DWOOD,n=5); m.box(.43,.2,3.52,.26,.02,.17,RED,bev=0)
    m.box(.3,.0,2.2,.07,.04,.16,WIN,bev=0,glow=1); m.box(-.36,-.25,1.8,.07,.03,.14,WIN,bev=0,glow=1)
@asset
def factory(m):
    m.box(0,0,0,1.7,1.1,.6,BRICK); 
    for i in range(4):
        bm=bmesh.new(); x=-.85+i*.425
        v=[bm.verts.new(p) for p in((x,-.55,.6),(x+.425,-.55,.6),(x,-.55,.93),(x,.55,.6),(x+.425,.55,.6),(x,.55,.93))]
        for f in((0,1,2),(3,5,4),(1,4,5,2),(0,2,5,3),(0,3,4,1)): bm.faces.new([v[k] for k in f])
        m.add(bm,SLATE); m.box(x-.005,0,.64,.02,.95,.22,WIN,bev=0,glow=1)
    for i in range(6): m.box(-.7+i*.28,-.55,.18,.16,.03,.26,WIN,bev=0,glow=1)
    for x,y,h in((.55,.85,1.9),(.1,.85,1.55)):
        m.cyl(x,y,0,.17,h,'c4644c',.12,14); m.cyl(x,y,h-.22,.13,.09,WHITE,n=14); m.cyl(x,y,h,.14,.06,DWOOD,n=14)
    m.cyl(-.55,.85,0,.27,.62,STEEL,n=18,bev=.03); m.cyl(-1.12,.4,0,.22,.5,'d9dee0',n=16,bev=.03); m.box(-1.0,-.35,0,.34,.5,.35,TEAL)
@asset
def loco(m):
    m.box(0,0,.05,.6,.24,.07,'2b2f36'); m.cyl(-.27,0,.22,.105,.36,'23805f',n=14,rot=RY(math.pi/2)); m.box(.18,0,.12,.22,.24,.27,'23805f'); m.box(.18,0,.39,.28,.29,.03,RED); m.cyl(-.19,0,.3,.035,.14,'2b2f36',.05,8); m.cyl(-.03,0,.31,.035,.06,GOLD,n=8)
    m.box(.18,-.12,.23,.12,.02,.1,WIN,bev=0,glow=1); m.box(.18,.12,.23,.12,.02,.1,WIN,bev=0,glow=1)
    for x in(-.2,-.03,.17):
        for y in(-.13,.13): m.cyl(x,y,.07,.065,.03,RED,n=10,rot=RX(math.pi/2))
@asset
def wagon(m):
    m.box(0,0,.05,.5,.24,.06,'2b2f36'); m.box(0,0,.11,.48,.23,.21,RED); m.box(0,0,.32,.52,.27,.03,CREAM)
    for x in(-.14,0,.14):
        for y in(-.115,.115): m.box(x,y,.18,.09,.02,.09,WIN,bev=0,glow=1)
@asset
def boat(m):
    bm=bmesh.new(); prof=[(-.5,.13),(-.3,.2),(0,.23),(.3,.17),(.56,.0)]
    top=[];bot=[]
    for x,w in prof: top.append((bm.verts.new((x,-w,.17+.05*abs(x))),bm.verts.new((x,w,.17+.05*abs(x))))); bot.append((bm.verts.new((x*.8,-w*.5,-.08)),bm.verts.new((x*.8,w*.5,-.08))))
    for i in range(4):
        for q in((top[i][0],bot[i][0],bot[i+1][0],top[i+1][0]),(top[i][1],top[i+1][1],bot[i+1][1],bot[i][1]),(top[i][0],top[i+1][0],top[i+1][1],top[i][1]),(bot[i][0],bot[i][1],bot[i+1][1],bot[i+1][0])): bm.faces.new(q)
    bm.faces.new((top[0][0],top[0][1],bot[0][1],bot[0][0])); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.001); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,WOOD)
    m.cyl(.05,0,.15,.02,.95,DWOOD,n=6)
    bm=bmesh.new(); 
    for sg,c in((1,0),):
        N=6; R=[]
        for i in range(N+1):
            t=i/N; z=.3+.72*t; w=.5*(1-t)+.02; R.append([bm.verts.new((.04-w*u,.13*math.sin(math.pi*u)*(1-t*.6),z)) for u in(0,.33,.66,1)])
        for i in range(N):
            for j in range(3): bm.faces.new((R[i][j],R[i][j+1],R[i+1][j+1],R[i+1][j]))
    g=bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=.015); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,WHITE)
    bm=bmesh.new(); v=[bm.verts.new(p) for p in((.09,0,.3),(.5,0,.25),(.09,.0,.92),(.2,.06,.45))]; [bm.faces.new([v[k] for k in f]) for f in((0,1,3),(1,2,3),(2,0,3),(0,2,1))]; bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,RED)
@asset
def ship(m):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    bm.transform(Matrix.Diagonal((2.0,.55,.36,1)))
    bmesh.ops.subdivide_edges(bm,edges=[e for e in bm.edges if abs(e.verts[0].co.x-e.verts[1].co.x)>1],cuts=4)
    for v in bm.verts:
        if v.co.x>.55: v.co.y*=max(.04,(1.02-v.co.x)/.5); v.co.z+=.1 if v.co.z>0 else 0
        if v.co.z<0: v.co.y*=.75; v.co.x*=.93
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,NAVY,bev=.02); m.box(0,0,.17,1.5,.5,.03,RED)
    m.box(-.66,0,.18,.34,.42,.42,WHITE); m.box(-.62,0,.6,.24,.3,.1,WHITE); m.box(-.485,0,.42,.02,.34,.09,WIN,bev=0,glow=1); m.cyl(-.74,0,.68,.08,.24,RED,n=12)
    cs=[TERRA,TEAL,YEL,'d8dfe2',RED,'4f86b8']
    for i in range(5):
        for j in range(2):
            for k in range(1+(i*3+j)%3): m.box(-.32+i*.21,-.11+j*.22,.2+k*.13,.19,.2,.125,cs[(i*2+j+k*3)%6],bev=.008)
@asset
def pier(m):
    m.box(0,-1.1,.18,.42,2.2,.06,WOOD); m.box(0,-2.1,.18,1.3,.36,.06,WOOD)
    for y in(-.4,-1,-1.6,-2.1):
        for x in(-.18,.18): m.cyl(x,y,-.6,.045,.95,DWOOD,n=7)
    for x in(-.6,.6): m.cyl(x,-2.1,-.6,.045,.95,DWOOD,n=7)
    m.box(-.45,-2.08,.24,.18,.18,.16,THATCH); m.box(.45,-2.1,.24,.14,.14,.14,TEAL); m.cyl(.6,-2.25,.24,.02,.4,DWOOD,n=5); m.ball(.6,-2.25,.68,.06,WIN,sub=1,glow=1)
@asset
def midrise(m):
    m.box(0,0,0,.82,.76,1.3,'f2e6d2'); m.box(0,0,1.3,.88,.82,.06,WHITE); m.box(-.2,-.05,1.36,.34,.5,.03,LEAF); m.box(.18,.1,1.36,.26,.22,.18,STEEL); m.wins(0,0,.3,.82,.76,.98,4,4,4,(.12,.14),frac=.85); m.box(0,-.4,.02,.6,.05,.2,WIN,bev=0,glow=1); m.box(0,-.44,.25,.72,.16,.035,RED)
@asset
def midrise_b(m):
    m.box(0,0,0,.78,.78,.95,'d98764'); m.box(0,0,.95,.84,.84,.05,CREAM); m.wins(0,0,.28,.78,.78,.66,3,3,3,(.15,.14),frac=.85); m.box(-.15,.1,1.0,.3,.3,.03,LEAF); m.cyl(.2,.18,1.0,.13,.26,WOOD,n=12); m.cyl(.2,.18,1.26,.15,.1,DWOOD,.02,12)
def strips(m,w,d,z,h,n,col):
    for k in range(n):
        zz=z+h*(k+.5)/n-h/n*.27
        m.box(0,0,zz,w+.02,d+.02,h/n*.54,col,bev=0,glow=.55 if k%3 else 1)
@asset
def sky_a(m):
    m.box(0,0,0,.95,.95,.3,DSTONE); m.box(0,0,.3,.8,.8,2.5,WHITE,bev=.05); strips(m,.8,.8,.4,2.3,11,GLASS); m.box(0,0,2.8,.6,.6,.35,WHITE,bev=.04); m.cyl(0,0,3.15,.025,.7,STEEL,.008,6); m.ball(0,0,3.86,.04,RED,sub=1,glow=1)
@asset
def sky_b(m):
    m.cyl(0,0,0,.52,.25,DSTONE,n=24); m.cyl(0,0,.25,.43,1.95,TEAL,n=24,bev=.04)
    for k in range(8): m.cyl(0,0,.38+k*.23,.445,.1,'bfe6df',n=24,glow=.6)
    m.cyl(0,0,2.2,.36,.12,WHITE,n=24); m.cyl(0,0,2.32,.3,.05,LEAF,n=20)
@asset
def sky_c(m):
    m.box(-.18,0,0,.5,.78,3.3,NAVY,bev=.03); m.box(.24,0,0,.4,.66,2.3,'d5dde0',bev=.03)
    for k in range(15):
        for y in(-.24,0,.24):
            if random.random()<.8: m.box(-.435,y,.3+k*.19,.02,.15,.1,WIN,bev=0,glow=1)
        for x in(-.3,-.08):
            for sg in(-1,1):
                if random.random()<.8: m.box(x,sg*.392,.3+k*.19,.14,.02,.1,WIN,bev=0,glow=1)
    for k in range(9): m.box(.445,0,.3+k*.21,.02,.54,.09,GLASS,bev=0,glow=.8)
    m.box(-.18,0,3.3,.3,.4,.1,STEEL); m.box(.24,0,2.3,.28,.4,.04,LEAF)
@asset
def sky_d(m):
    bm=bmesh.new(); N=17; prev=None; n=8
    for k in range(N):
        t=k/(N-1); a=t*1.35; w=.5*(1-.38*t); ring=[bm.verts.new((w*1.1*math.cos(a+j*math.tau/n+.39),w*1.1*math.sin(a+j*math.tau/n+.39),t*3.0)) for j in range(n)]
        if prev: [bm.faces.new((prev[j],prev[(j+1)%n],ring[(j+1)%n],ring[j])) for j in range(n)]
        prev=ring
    bm.faces.new(prev); m.add(bm,'8fcbd6')
    for k in range(1,16):
        t=k/16; a=t*1.35; w=.5*(1-.38*t); m.cyl(0,0,t*3-.03,w*1.125,.05,WHITE,n=8,rot=RZ(a+.39),smooth=False,glow=.35 if k%2 else 0)
@asset
def wheelbase(m):
    m.box(0,0,0,1.1,.7,.08,DSTONE)
    for sg in(-1,1):
        for sx in(-1,1): m.cyl(sx*.42,sg*.24,.05,.035,1.38,WHITE,n=8,rot=RY(-sx*.31))
    m.cyl(0,-.3,1.35,.07,.6,YEL,n=12,rot=RX(-math.pi/2)); m.box(.0,-.45,0,.3,.22,.24,RED)
@asset
def wheel(m):
    n=12;R=1.12
    for sg in(-.12,.12):
        for k in range(24):
            a=k*math.tau/24; L=2*R*math.sin(math.pi/24)*1.02
            bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bm.transform(RY(a)@Matrix.Translation((0,sg,R))@Matrix.Diagonal((L,.035,.045,1))); m.add(bm,WHITE,glow=.5)
        for k in range(n): bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bm.transform(RY(k*math.tau/n)@Matrix.Translation((0,sg,R/2))@Matrix.Diagonal((.018,.018,R,1))); m.add(bm,STEEL)
    cs=[RED,YEL,TEAL,'4f86b8']
    for k in range(n): a=k*math.tau/n; m.ball(R*math.sin(a),0,R*math.cos(a),.12,cs[k%4],(1,1,1.05),2,glow=.25)
@asset
def pad(m):
    m.cyl(0,0,0,1.25,.12,DSTONE,1.2,28); m.cyl(0,0,.12,.95,.03,'5d6266',n=28); m.cyl(0,0,.15,.6,.02,YEL,n=28); m.cyl(0,0,.16,.52,.02,'5d6266',n=28)
    for z in range(7):
        for x in(.72,.96):
            for y in(-.12,.12): m.box(x,y,.15+z*.42,.035,.035,.42,RED,bev=0)
        m.box(.84,0,.55+z*.42,.28,.28,.03,RED,bev=0)
    m.box(.52,0,2.2,.42,.09,.06,STEEL); m.box(.52,0,1.2,.42,.09,.06,STEEL); m.ball(.84,0,3.2,.06,RED,sub=1,glow=1)
    m.box(-1.75,.3,0,.6,.8,.32,WHITE); m.box(-1.75,.3,.1,.62,.7,.1,GLASS,bev=0,glow=1); m.cyl(-1.75,.3,.32,.05,.2,STEEL,n=8); m.cyl(-1.75,.3,.5,.06,.16,WHITE,.32,18,RX(.5))
@asset
def rocket(m):
    bm=bmesh.new(); prof=[(.2,0),(.29,.12),(.32,.5),(.32,1.6),(.29,2.0),(.2,2.4),(.09,2.65),(0.01,2.75)]; n=24; prev=None
    for i,(r,z) in enumerate(prof):
        ring=[bm.verts.new((r*math.cos(j*math.tau/n),r*math.sin(j*math.tau/n),z)) for j in range(n)]
        if prev: [bm.faces.new((prev[j],prev[(j+1)%n],ring[(j+1)%n],ring[j])) for j in range(n)]
        else: bm.faces.new(ring[::-1])
        prev=ring
    bm.faces.new(prev); m.add(bm,WHITE,smooth=True)
    m.cyl(0,0,2.02,.293,.4,RED,.205,24); m.cyl(0,0,2.4,.206,.26,RED,.09,24); m.cyl(0,0,2.64,.095,.13,RED,.005,16); m.cyl(0,0,.72,.328,.12,RED,n=24)
    m.cyl(0,0,-.12,.2,.16,'3a3f45',.13,18)
    m.cyl(0,-.27,1.55,.14,.07,STEEL,n=18,rot=RX(math.pi/2)); m.cyl(0,-.3,1.55,.1,.06,'8fe3ff',n=18,rot=RX(math.pi/2),glow=1)
    for k in range(4):
        a=k*math.tau/4+math.pi/4; bm=bmesh.new(); pts=[(.28,.65),(.58,.2),(.6,-.12),(.28,.08)]
        F=[bm.verts.new((x,-.025,z)) for x,z in pts]; B=[bm.verts.new((x,.025,z)) for x,z in pts]
        bm.faces.new(F); bm.faces.new(B[::-1]); [bm.faces.new((F[(i+1)%4],F[i],B[i],B[(i+1)%4])) for i in range(4)]
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.transform(RZ(a)); m.add(bm,RED,bev=.01)
@asset
def cloud(m):
    for x,y,z,r in((0,0,0,.9),(.95,.1,-.12,.68),(-.95,.05,-.14,.7),(.4,.15,.42,.62),(-.42,-.1,.3,.6),(1.6,0,-.3,.42),(-1.6,.1,-.32,.4)): m.ball(x,y,z,r,'ffffff',(1,.8,.75),3)
@asset
def person(m):
    m.cyl(0,0,0,.05,.13,RED,.035,8); m.ball(0,0,.17,.045,'f0c09a',sub=1)
@asset
def igloo(m):
    m.ball(0,0,0,.42,'f4fafd',(1,1,.92),3); 
    for z,r in((.12,.405),(.24,.345),(.33,.245)): m.cyl(0,0,z,r+.012,.014,'c4dbe8',n=24)
    m.cyl(0,-.3,.0,.18,.3,'e6f1f7',n=16,rot=RX(math.pi/2)); m.cyl(0,-.595,.0,.12,.012,WIN,n=16,rot=RX(math.pi/2),glow=1)
@asset
def tent(m):
    m.cyl(0,0,0,.44,.36,'f3dfb4',.4,10,smooth=False); m.cyl(0,0,.34,.52,.46,'d8503f',.03,10,smooth=False); m.cyl(0,0,.78,.015,.24,DWOOD,n=5); m.box(.08,0,.94,.16,.015,.09,YEL,bev=0); m.box(0,-.41,0,.18,.05,.27,WIN,bev=0,glow=1)
@asset
def adobe_a(m):
    m.box(0,0,0,.74,.7,.5,'f0cf98',bev=.05); m.box(-.12,.08,.45,.44,.46,.4,'f7deb0',bev=.05); m.ball(.2,-.14,.5,.17,'4aa8b5',(1,1,.9),2)
    m.box(0,-.35,.02,.16,.03,.28,'2c7d8a'); m.wins(-.12,.08,.5,.44,.46,.3,2,2,1,(.08,.12)); m.wins(0,0,.12,.74,.7,.36,3,3,1,(.09,.13),frac=.7)
    for i in range(3): m.cyl(-.25+i*.25,-.42,.42,.02,.12,DWOOD,n=5,rot=RX(-math.pi/2))
@asset
def adobe_b(m):
    m.box(0,0,0,.72,.72,.8,'e8b980',bev=.05); m.box(0,0,.78,.78,.78,.07,'f7deb0',bev=.02); m.ball(0,0,.83,.28,'e9f3ee',(1,1,1.05),3); m.cyl(0,0,1.1,.03,.18,GOLD,.005,6); m.wins(0,0,.2,.72,.72,.6,3,3,2,(.1,.15),frac=.85); m.box(0,-.38,.25,.5,.16,.03,RED)
@asset
def pyramid(m):
    for x,y,s,h in((0,0,1.55,1.95),(1.45,.75,.8,1.0),(-1.35,.85,.62,.75)):
        n=int(9*h/1.95)+2
        for i in range(n): t=i/n; m.box(x,y,h*t,2*s*(1-t)*.78,2*s*(1-t)*.78,h/n+.005,'eec375' if i%2 else 'e2b061',bev=.02)
        m.cyl(x,y,h,s*.17,.16*s,GOLD,.01,4,RZ(math.pi/4),smooth=False,glow=.7)
    m.box(0,-1.2,0,.36,.12,.42,'c98d48'); m.box(0,-1.27,0,.2,.03,.3,WIN,bev=0,glow=1)
@asset
def cactus(m):
    def seg(x,y,z,r,h): m.cyl(x,y,z,r,h,'3f9a5c',n=9,smooth=False); m.ball(x,y,z+h,r,'4aab68',sub=1)
    seg(0,0,0,.1,.62); seg(.23,0,.3,.07,.26); seg(-.22,0,.2,.07,.3); m.cyl(0,0,.3,.06,.24,'3f9a5c',n=7,rot=RY(math.pi/2)); m.cyl(-.23,0,.21,.06,.24,'3f9a5c',n=7,rot=RY(math.pi/2)); m.ball(0,0,.74,.055,'ff6f91',sub=1)
@asset
def balloon(m):
    bm=bmesh.new(); n=16; prof=[(.12,0),(.3,.22),(.52,.5),(.66,.85),(.66,1.15),(.52,1.45),(.28,1.66),(.02,1.74)]
    for j in range(n):
        b2=bmesh.new(); prev=None
        for r,z in prof:
            ring=[b2.verts.new((r*math.cos((j+q/2)*math.tau/n),r*math.sin((j+q/2)*math.tau/n),z+.45)) for q in range(3)]
            if prev: [b2.faces.new((prev[q],prev[q+1],ring[q+1],ring[q])) for q in range(2)]
            prev=ring
        m.add(b2,[RED,WHITE,YEL,WHITE][j%4],smooth=False,glow=.12)
    bm.free(); m.box(0,0,0,.24,.24,.18,WOOD)
    for x in(-.1,.1):
        for y in(-.1,.1): m.cyl(x,y,.15,.008,.34,DWOOD,n=4)
@asset
def floe(m):
    m.cyl(0,0,-.12,.9,.26,'cfeaf5',.8,7,smooth=False,bev=.03); m.cyl(.1,.05,.13,.72,.06,'ffffff',.66,7,smooth=False); m.cyl(-.25,.2,.15,.24,.4,'dff3fb',.05,5,smooth=False)
@asset
def sakura(m):
    m.cyl(0,0,0,.065,.44,'5b3d32',.045,8,RY(.08))
    for x,y,z,r,c in((.03,0,.68,.32,'f7b6cf'),(.2,.1,.54,.23,'f29bbd'),(-.17,.1,.56,.22,'fbd3e1'),(.03,-.19,.56,.21,'f7b6cf'),(-.02,.05,.88,.2,'fbd3e1')): m.ball(x,y,z,r,c,sub=2,rough=.05)
def wa(m,two=False):
    L,W,h=.74,.6,.36; KAWARA='3f4852'
    m.box(0,0,0,W+.06,L+.06,.06,DSTONE); m.box(0,0,.05,W,L,h,'efe4cf')
    for sx in(-1,1):
        for sy in(-1,1): m.box(sx*W/2,sy*L/2,.05,.05,.05,h,'5b4636',bev=0)
    m.box(0,-L/2-.005,.31,W,.025,.04,'5b4636',bev=0)
    for sx in(-.15,.15): m.box(sx,-L/2-.005,.1,.17,.02,.19,WIN,bev=0,glow=1)
    for sy in(-.18,.18):
        for sx in(-1,1): m.box(sx*W/2,sy,.16,.02,.15,.15,WIN,bev=0,glow=1)
    z=.05+h
    if two:
        m.roof(0,0,z,W+.1,L+.1,.12,KAWARA,.1,.12)
        m.box(0,0,z+.08,W*.78,L*.78,.3,'efe4cf'); m.wins(0,0,z+.15,W*.78,L*.78,.18,2,2,1,(.11,.11)); z+=.38
        m.roof(0,0,z,W*.78,L*.78,.26,KAWARA,.12,.14)
    else: m.roof(0,0,z,W,L,.3,KAWARA,.12,.12)
@asset
def wa_a(m): wa(m)
@asset
def wa_b(m): wa(m,True)
@asset
def tenshu(m):
    m.cyl(0,0,0,1.55,.75,STONE,1.15,4,RZ(math.pi/4),smooth=False); z=.75
    for i,(w,hh) in enumerate(((1.5,.5),(1.12,.45),(.78,.42))):
        m.box(0,0,z,w,w*.92,hh,WHITE,bev=.02); m.wins(0,0,z+.12,w,w*.92,hh*.5,3 if i<2 else 2,3 if i<2 else 2,1,(.09,.13))
        z+=hh; m.roof(0,0,z,w,w*.92,.24 if i<2 else .42,'3f4852',.22,w*.3 if i<2 else .1)
        if i<2: z+=.13
    for sy in(-.3,.3): m.box(0,sy,z+.44,.06,.12,.12,GOLD,glow=.6)
    for sx in(-1,1): m.box(sx*1.5,0,0,.1,2.7,.3,WHITE); m.box(sx*1.5,0,.3,.17,2.74,.05,'3f4852')
    for sy in(-1,1): m.box(0,sy*1.35,0,3.0,.1,.3,WHITE); m.box(0,sy*1.35,.3,3.04,.17,.05,'3f4852')
@asset
def pagoda(m):
    m.box(0,0,0,.85,.85,.1,DSTONE); z=.1
    for i in range(5):
        w=.52-.06*i; m.box(0,0,z,w,w,.26,'b5412f',bev=.01); m.box(0,-w/2,z+.06,.1,.02,.14,WIN,bev=0,glow=1); z+=.24
        m.cyl(0,0,z,(w+.36)*.72,.09,'3f4852',(w+.04)*.72,4,RZ(math.pi/4),smooth=False); z+=.07
    m.cyl(0,0,z,.02,.48,GOLD,.008,6)
@asset
def lolli(m):
    m.cyl(0,0,0,.028,.62,WHITE,n=6)
    for y,r,h,c in((.04,.24,.08,'ff6f9c'),(.05,.16,.1,'ffffff'),(.06,.085,.12,'ff6f9c')): m.cyl(0,y,.82,r,h,c,n=20,rot=RX(math.pi/2))
@asset
def gumdrop(m):
    m.ball(0,0,0,.2,'ff8fb0',(1,1,1.15),2); m.ball(.2,.08,0,.13,'ffd24a',(1,1,1.15),2)
@asset
def cupcake(m):
    m.cyl(0,0,0,.29,.34,'f0c08c',.38,12,smooth=False)
    for z,r,c in((.36,.42,'ffb3cc'),(.52,.33,'ffc4d8'),(.66,.23,'ffd6e4'),(.77,.12,'ffeaf0')): m.ball(0,0,z,r,c,(1,1,.55),2)
    m.ball(0,0,.88,.075,RED,sub=1,glow=.3); m.box(0,-.31,.02,.14,.05,.2,'7a4a2e'); m.box(0,-.335,.05,.08,.02,.12,WIN,bev=0,glow=1)
@asset
def ginger_a(m): house(m,'c98a4b','fff6ee')
@asset
def ginger_b(m): house(m,'b9773c','ffd0df',.7,.6,two=True)
@asset
def cake(m):
    m.cyl(0,0,0,1.4,.12,'fff6ee',n=28); z=.12
    for r,hh,c,ic in((1.15,.6,'f7c58f','fff6ee'),(.85,.55,'ffb3cc','fff6ee'),(.55,.5,'7a4a2e','ffe1ea')):
        m.cyl(0,0,z,r,hh,c,n=28,bev=.03); m.cyl(0,0,z+hh-.07,r+.035,.11,ic,n=28,bev=.03)
        for q in range(12): a=q*math.tau/12; m.ball((r+.02)*math.cos(a),(r+.02)*math.sin(a),z+hh-.12,.085,ic,(1,1,1.7),1)
        for q in range(8): a=q*math.tau/8+.2; m.ball(r*math.cos(a),r*math.sin(a),z+.2,.055,WIN,sub=1,glow=1)
        z+=hh
    for q in range(5):
        a=q*math.tau/5; x,y=.32*math.cos(a),.32*math.sin(a); m.cyl(x,y,z,.03,.32,['ff6f9c','6fc7ff','ffd24a','8ee08e','c79bff'][q],n=8); m.ball(x,y,z+.38,.05,'ffd98a',(1,1,1.6),1,glow=1)
    m.ball(0,0,z+.13,.17,RED,sub=2)
def lathe(m,x,y,z,prof,cols,n=16,glow=0,smooth=True):
    if isinstance(cols,str): cols=[cols]
    if len(cols)==1:
        bm=bmesh.new(); prev=None
        for r,h in prof:
            ring=[bm.verts.new((x+r*math.cos(j*math.tau/n),y+r*math.sin(j*math.tau/n),z+h)) for j in range(n)]
            if prev: [bm.faces.new((prev[j],prev[(j+1)%n],ring[(j+1)%n],ring[j])) for j in range(n)]
            prev=ring
        bm.faces.new(prev); m.add(bm,cols[0],glow,smooth)
    else:
        for j in range(n):
            bm=bmesh.new(); prev=None
            for r,h in prof:
                ring=[bm.verts.new((x+r*math.cos((j+q)*math.tau/n),y+r*math.sin((j+q)*math.tau/n),z+h)) for q in (0,1)]
                if prev: bm.faces.new((prev[0],prev[1],ring[1],ring[0]))
                prev=ring
            m.add(bm,cols[j%len(cols)],glow,False)
def torus(m,x,y,z,R,r,col,rot=None,n=26,k=10,glow=0,sc=1):
    bm=bmesh.new(); V=[]
    for i in range(n):
        a=i*math.tau/n; V.append([bm.verts.new(((R+r*math.cos(b))*math.cos(a),(R+r*math.cos(b))*math.sin(a),r*sc*math.sin(b))) for b in [j*math.tau/k for j in range(k)]])
    for i in range(n):
        for j in range(k): bm.faces.new((V[i][j],V[(i+1)%n][j],V[(i+1)%n][(j+1)%k],V[i][(j+1)%k]))
    if rot: bm.transform(rot)
    bm.transform(Matrix.Translation((x,y,z))); m.add(bm,col,glow,True)
def ice(m,x,y,z,r,h,col,rz=0,tilt=0,ta=0,glow=.45):
    R=RZ(ta)@RY(tilt)@RZ(rz)
    m.cyl(x,y,z,r,h*.76,col,r*.82,6,R,glow=glow,smooth=False)
    t=R@Vector((0,0,h*.76)); m.cyl(x+t.x,y+t.y,z+t.z,r*.82,h*.24,'f2fcff',0,6,R,glow=glow,smooth=False)
# ---- 雪の島
@asset
def chalet(m):
    m.box(0,0,0,.72,.78,.14,STONE); m.box(0,0,.12,.66,.72,.34,'9a6238'); m.roof(0,0,.44,.66,.72,.66,'6b3f28',.16)
    for sg in(-1,1):
        g=bmesh.new(); v=[g.verts.new(p) for p in((-.33,sg*.36,.46),(.33,sg*.36,.46),(0,sg*.36,1.08))]; g.faces.new(v if sg<0 else v[::-1]); m.add(g,'b0733f')
    for sx in(-.17,.17): m.box(sx,-.365,.22,.13,.03,.15,WIN,bev=0,glow=1)
    m.box(0,-.37,.62,.16,.03,.17,WIN,bev=0,glow=1); m.wins(0,0,.2,.66,.72,.2,0,2,1,(.12,.13)); m.box(.2,.18,.6,.11,.11,.5,DSTONE)
@asset
def chalet_b(m):
    m.box(0,0,0,.8,.82,.42,STONE); m.box(0,0,.42,.78,.8,.42,'8a5530'); m.box(0,-.45,.42,.82,.14,.05,'6b3f28',bev=0); m.box(0,-.51,.47,.82,.025,.12,'b0733f',bev=0)
    m.roof(0,0,.84,.78,.8,.62,'9b2f2a',.17); m.wins(0,0,.1,.8,.82,.28,3,3,1,(.12,.15)); m.wins(0,0,.5,.78,.8,.28,3,3,1,(.12,.15)); m.box(.24,.2,1.0,.12,.12,.52,DSTONE)
ONION=[(.0,0),(.2,.0),(.31,.12),(.33,.24),(.26,.38),(.13,.52),(.05,.66),(.0,.82)]
@asset
def onion(m):
    m.box(0,0,0,.74,.74,1.0,'f4e7d6',bev=.03); m.box(0,0,1.0,.82,.82,.07,WHITE); m.wins(0,0,.2,.74,.74,.7,2,2,2,(.13,.19)); m.cyl(0,0,1.07,.25,.4,'f4e7d6',n=12)
    for q in range(6): a=q*math.tau/6; m.box(.25*math.cos(a),.25*math.sin(a),1.15,.03,.08,.2,WIN,rz=a,bev=0,glow=1)
    lathe(m,0,0,1.46,ONION[1:],[RED,YEL,RED,'2f9c9a'],16); m.cyl(0,0,2.26,.015,.22,GOLD,n=5); m.ball(0,0,2.5,.04,GOLD,sub=1)
@asset
def ice_a(m):
    m.cyl(0,0,0,.52,.12,'dff3fb',.46,6,smooth=False)
    ice(m,0,0,.08,.27,3.0,'a9e2f6',.2)
    for q,(r,h,c) in enumerate(((.17,1.9,'c9f0fb'),(.15,1.45,'8fd6f2'),(.18,2.2,'bdebfa'),(.13,1.1,'d9f6fd'),(.15,1.6,'9bdcf4'))): a=q*math.tau/5+.4; ice(m,.29*math.cos(a),.29*math.sin(a),.05,r,h,c,q,.1,a)
@asset
def ice_b(m):
    z=0
    for r,h,c in((.52,.7,'cfeffa'),(.42,.75,'a9e2f6'),(.31,.75,'c9f0fb')):
        m.cyl(0,0,z,r,h,c,r*.9,8,glow=.4,smooth=False); m.cyl(0,0,z+h,r*1.08,.07,'f4fcff',n=8,smooth=False)
        for q in range(8): a=(q+.5)*math.tau/8; m.box(r*.93*math.cos(a),r*.93*math.sin(a),z+h*.28,.03,.1,h*.4,'ffe6ad',rz=a,bev=0,glow=1)
        z+=h+.05
    ice(m,0,0,z,.22,1.0,'e4f8fe')
@asset
def icepalace(m):
    m.cyl(0,0,0,1.75,.3,'dff3fb',1.6,8,smooth=False)
    for q in range(8):
        a=q*math.tau/8+.39; x,y=1.38*math.cos(a),1.38*math.sin(a); m.cyl(x,y,.28,.27,.9+.35*(q%2),'cfeffa',.23,6,glow=.3,smooth=False); ice(m,x,y,1.1+.35*(q%2),.27,1.25,'a9e2f6',q)
        b=a+math.tau/16; m.box(1.27*math.cos(b),1.27*math.sin(b),.28,.12,.85,.62,'e4f8fe',rz=b,glow=.2)
    for r,z,h,c in((.86,.28,1.15,'c9f0fb'),(.6,1.4,1.0,'b2e6f8'),(.38,2.35,.8,'d9f6fd')):
        m.cyl(0,0,z,r,h,c,r*.88,8,glow=.4,smooth=False)
        for q in range(8): a=(q+.5)*math.tau/8; m.box(r*.92*math.cos(a),r*.92*math.sin(a),z+h*.3,.04,.17,h*.42,'ffe6ad',rz=a,bev=0,glow=1)
    ice(m,0,0,3.1,.33,1.9,'eefbff')
    for q in range(4): a=q*math.tau/4+.39; ice(m,.58*math.cos(a),.58*math.sin(a),1.4,.17,1.7,'a9e2f6',q)
    m.box(0,-1.55,.1,.5,.3,.7,'e4f8fe'); m.box(0,-1.71,.12,.3,.03,.5,WIN,bev=0,glow=1)
@asset
def pen(m):
    m.box(0,0,0,1.02,1.02,.04,'dfe9ee',bev=0)
    for sg in(-1,1):
        for i in range(5): m.box(-.5+i*.25,sg*.5,0,.04,.04,.24,WOOD,bev=0); m.box(sg*.5,-.5+i*.25,0,.04,.04,.24,WOOD,bev=0)
        for z in(.09,.18): m.box(0,sg*.5,z,1.02,.02,.03,WOOD,bev=0); m.box(sg*.5,0,z,.02,1.02,.03,WOOD,bev=0)
    for x,y,a in((-.2,.1,.3),(.2,.22,2),(.12,-.24,4),(-.26,-.26,5.2)):
        m.ball(x,y,.17,.13,'fffaf0',(1.25*abs(math.cos(a))+.8*abs(math.sin(a)),1,.95),1,.08); m.ball(x+.15*math.cos(a),y+.15*math.sin(a),.2,.06,'3c3a40',sub=1)
        for q in(-.06,.06): m.box(x+q,y,.03,.03,.03,.09,'3c3a40',bev=0)
# ---- 桜の島
@asset
def paddy(m):
    m.box(0,0,0,1.06,1.06,.08,'8a6a45'); 
    for sx in(-1,1):
        for sy in(-1,1):
            m.box(sx*.26,sy*.26,.07,.46,.46,.02,'8ecbd8',bev=0)
            for i in range(4):
                for j in range(4): m.cyl(sx*.26-.16+i*.107,sy*.26-.16+j*.107,.08,.028,.14,'7cc04a',0,4,smooth=False)
@asset
def wa_c(m):
    K='3f4852'; z=.08; m.box(0,0,0,.92,.92,.1,DSTONE)
    for i,(w,h) in enumerate(((.84,.42),(.74,.4),(.62,.38))):
        m.box(0,0,z,w,w,h,'f3ead8'); m.box(0,0,z+.02,w+.1,w+.1,.04,'c23b2c',bev=0)
        for sg in(-1,1): m.box(0,sg*(w/2+.045),z+.05,w+.1,.02,.1,'c23b2c',bev=0); m.box(sg*(w/2+.045),0,z+.05,.02,w+.1,.1,'c23b2c',bev=0)
        m.wins(0,0,z+.14,w,w,.22,3,3,1,(.15,.18)); z+=h; m.roof(0,0,z,w,w,.13 if i<2 else .34,K,.17,.24 if i<2 else .14); z+=.1
    for sx in(-1,1): m.ball(sx*.5,-.5,.42,.075,'ff7a45',(1,1,1.3),1,glow=1)
@asset
def yagura(m):
    K='3f4852'; m.cyl(0,0,0,.62,.45,STONE,.5,4,RZ(math.pi/4),smooth=False); m.box(0,0,.45,.6,.6,.75,WHITE); m.wins(0,0,.7,.6,.6,.3,2,2,1,(.1,.16)); m.roof(0,0,1.2,.6,.6,.12,K,.17,.18)
    m.box(0,0,1.28,.46,.46,.5,WHITE); m.wins(0,0,1.4,.46,.46,.3,2,2,1,(.1,.16)); m.roof(0,0,1.78,.46,.46,.34,K,.18,.1)
    for sy in(-.2,.2): m.box(0,sy,2.12,.05,.09,.09,GOLD,glow=.5)
@asset
def torii(m):
    V='d9402b'
    for sx in(-1,1): m.cyl(sx*.62,0,0,.09,1.5,V,.075,14); m.cyl(sx*.62,0,0,.13,.14,'2b2f36',n=14); 
    for sx in(-1,1):
        for sy in(-1,1): m.cyl(sx*.62,sy*.3,0,.055,.8,V,.05,10); 
        m.box(sx*.62,0,.55,.06,.74,.06,V)
    m.box(0,0,1.12,1.5,.09,.1,V); m.box(0,0,1.22,.14,.07,.22,GOLD); m.box(0,0,1.44,1.72,.14,.1,V); 
    for i in range(9): t=(i-4)/4; m.box(t*.92,0,1.54+.1*t*t,.24,.22,.09,'2b2f36',ry=-.2*t,bev=.01)
@asset
def bridge(m):
    V='d9402b'; N=11
    for i in range(N):
        t=(i-(N-1)/2)/((N-1)/2); z=.62*(1-t*t)*.75; m.box(t*1.35,0,z,.28,.62,.07,'a56b3f',ry=.62*t,bev=.01)
        for sy in(-1,1):
            m.box(t*1.35,sy*.31,z+.3,.3,.05,.05,V,ry=.62*t,bev=0)
            if i%2==0: m.box(t*1.35,sy*.31,z+.02,.06,.06,.34,V,bev=0); m.ball(t*1.35,sy*.31,z+.38,.04,GOLD,sub=1)
@asset
def chaya(m):
    m.box(0,0,0,.55,.24,.16,'c23b2c'); m.box(-.3,.3,0,.4,.2,.16,'c23b2c'); m.cyl(.1,.1,0,.025,.95,DWOOD,n=6); m.cyl(.1,.1,.78,.5,.22,'d9402b',.02,12,smooth=False); m.cyl(.1,.1,.9,.17,.09,WHITE,.02,12,smooth=False)
# ---- お菓子の島
@asset
def berry(m):
    m.box(0,0,0,1.04,1.04,.07,'7a4a2e')
    for i in range(4):
        for j in range(4):
            x,y=-.38+i*.253,-.38+j*.253; m.ball(x,y,.11,.095,'58b368',(1,1,.7),1,.08)
            if (i+j)%2==0: m.cyl(x+.03,y-.04,.13,.075,.17,'ff4058',.03,7,RX(math.pi)@Matrix.Translation((0,0,-.17)),smooth=True); m.cyl(x+.03,y-.04,.29,.07,.03,'3f9e4e',.01,5,smooth=False)
@asset
def icecream(m):
    m.cyl(0,0,0,.3,1.05,'e2a35a',.46,14,smooth=False)
    for i in range(5): m.cyl(0,0,.14+i*.19,.327+.03*i,.03,'c17f3a',n=14,smooth=False)
    m.cyl(0,0,1.02,.52,.12,'f0bb72',.52,14); 
    for q in range(5): a=q*math.tau/5; m.box(.4*math.cos(a),.4*math.sin(a),.4,.04,.13,.24,WIN,rz=a,bev=0,glow=1)
    z=1.16
    for i in range(6): r=.47-.075*i; torus(m,.03*math.cos(i*2),.03*math.sin(i*2),z+.06,r*.55,r*.52,'fff3ea' if i%2 else 'ffe2ec',RZ(i)@RX(.12),18,8,sc=.75); z+=.2-.012*i
    m.cyl(0,0,z-.06,.09,.24,'fff3ea',.0,8); m.cyl(.16,-.12,1.75,.05,.75,'8a5433',.05,8,RY(.25))
@asset
def macaron(m):
    z=0; cs=['ff9fbf','bfe8a8','ffe08a','c9b2ff','9fdcf5','ffb48f']
    for i in range(6):
        r=.5-.035*i; x,y=.04*math.cos(i*2.3),.04*math.sin(i*2.3)
        lathe(m,x,y,z,[(r*.8,0),(r*.98,.05),(r,.12),(r*.97,.16)],cs[i],18); m.cyl(x,y,z+.15,r*.9,.09,'fff6ee',n=18); lathe(m,x,y,z+.23,[(r*.97,0),(r,.04),(r*.9,.13),(r*.55,.18),(.02,.195)],cs[i],18)
        if i<5:
            for q in range(6): a=q*math.tau/6+i; m.ball(x+r*.93*math.cos(a),y+r*.93*math.sin(a),z+.195,.045,WIN,sub=1,glow=1)
        z+=.405
    m.ball(0,0,z+.08,.12,RED,sub=2)
@asset
def choco(m):
    m.box(0,0,0,.8,.42,.75,'d8dfe6',bev=.03); m.box(0,0,.05,.84,.46,.5,'c23b5c',bev=.03); m.box(0,-.235,.17,.5,.02,.24,'ffe08a',bev=0,glow=.4)
    m.box(0,0,.7,.72,.34,1.75,'6b3d24',bev=.03)
    for i in range(3):
        for j in range(5):
            for sg in(-1,1): m.box(-.235+i*.235,sg*.175,.78+j*.33,.2,.06,.28,'7f4b2d',bev=.03)
    for j in(0,2,3):
        for sg in(-1,1): m.box(0,sg*.208,.86+j*.33,.1,.02,.13,WIN,bev=0,glow=1)
@asset
def donut(m):
    m.box(0,0,0,.9,.5,.12,'fff6ee'); torus(m,0,0,.72,.42,.2,'e0a05a',RX(math.pi/2)); torus(m,0,-.045,.72,.42,.195,'ff8fb5',RX(math.pi/2),sc=.9)
    for q in range(16): a=q*2.4; r=.42+.1*math.sin(q*5); m.box(r*math.cos(a),-.225,.72+r*math.sin(a)-.02,.09,.03,.03,['fff6ee',YEL,'9fdcf5'][q%3],ry=q,bev=0)
@asset
def parfait(m):
    m.cyl(0,0,0,.75,.1,'e9f6fb',.7,24); m.cyl(0,0,.1,.12,.5,'dff0f7',.16,14); z=.6; r=.42
    for h,c in((.5,'c23b5c'),(.42,'fff6ee'),(.5,'ffe08a'),(.42,'8a5433'),(.55,'ffb3cc')):
        m.cyl(0,0,z,r,h,c,r+.16*h/.5,24); 
        for q in range(8): a=q*math.tau/8; m.ball((r+.08)*math.cos(a),(r+.08)*math.sin(a),z+h*.5,.06,WIN,sub=1,glow=1)
        z+=h; r+=.16*h/.5
    m.cyl(0,0,z,r+.08,.1,'e9f6fb',n=24)
    for q in range(7): a=q*math.tau/7; m.ball(.62*math.cos(a),.62*math.sin(a),z+.2,.36,'fff6ee',(1,1,.85),2)
    for i in range(4): m.ball(0,0,z+.4+i*.24,.58-.13*i,'fff6ee' if i%2 else 'ffe2ec',(1,1,.6),2)
    m.ball(0,0,z+1.42,.2,RED,sub=2); m.cyl(.02,0,z+1.58,.02,.35,'4a7a3a',n=5,rot=RY(.3)); m.cyl(-.5,.2,z,.09,1.6,'8a5433',n=10,rot=RY(-.35)); m.box(.6,.1,z+.1,.06,.5,1.1,'e2a35a',ry=.35)
# ---- 火山の島
IR,IR2,EMB='6b6470','948a92','ff7a2b'
@asset
def forge(m):
    m.box(0,0,0,.78,.74,.42,IR2,bev=.03); m.roof(0,0,.42,.78,.74,.26,'574f5c',.06); m.box(-.12,-.38,0,.24,.05,.3,EMB,bev=0,glow=1); m.box(.2,-.38,.14,.13,.03,.14,EMB,bev=0,glow=1); m.wins(0,0,.12,.78,.74,.2,0,2,1,(.12,.13),EMB)
    m.cyl(.22,.18,.45,.11,.62,'5a3a34',.09,10); m.cyl(.22,.18,1.05,.13,.06,IR,n=10)
@asset
def furnace(m):
    m.cyl(0,0,0,.46,.4,IR,.46,12,smooth=False); lathe(m,0,0,.4,[(.46,0),(.43,.2),(.3,.42),(.17,.52)],IR2,12,smooth=False); m.cyl(0,0,.9,.15,.7,'5a3a34',.12,10); m.cyl(0,0,1.58,.17,.07,IR,n=10); m.cyl(0,0,1.6,.1,.07,EMB,n=8,glow=1)
    for q in range(6): a=q*math.tau/6+.5; m.box(.45*math.cos(a),.45*math.sin(a),.1,.05,.17,.22,EMB,rz=a,bev=0,glow=1)
    torus(m,0,0,.42,.47,.035,'b08a5a')
@asset
def iron_a(m):
    m.cyl(0,0,0,.5,.3,IR,.46,6,smooth=False); m.cyl(0,0,.3,.4,2.0,IR2,.29,6,smooth=False)
    for i in range(4): m.cyl(0,0,.5+i*.48,.425-.027*i,.07,'b08a5a',n=6,smooth=False)
    for i in range(4):
        for q in range(6): a=(q+.5)*math.tau/6; r=(.36-.026*i)*.93; m.box(r*math.cos(a),r*math.sin(a),.62+i*.48,.03,.11,.27,EMB,rz=a,bev=0,glow=1)
    m.cyl(0,0,2.3,.4,.12,IR,n=6,smooth=False); m.cyl(0,0,2.42,.24,.5,IR2,.05,6,smooth=False); m.cyl(0,0,2.9,.02,.5,'b08a5a',n=5); m.ball(0,0,3.4,.05,EMB,sub=1,glow=1)
@asset
def iron_b(m):
    m.box(0,0,0,.86,.8,1.15,IR,bev=.03); m.wins(0,0,.12,.86,.8,.9,3,3,3,(.17,.15),EMB,.9)
    for sx,sy,h in((-.22,.18,1.35),(.22,.18,1.05),(0,-.2,.75)): m.cyl(sx,sy,1.15,.13,h,'5a3a34',.1,10); m.cyl(sx,sy,1.13+h,.14,.09,'b08a5a',n=10)
    torus(m,.0,-.44,.62,.23,.05,'b08a5a',RX(math.pi/2),16,6)
    for q in range(8): a=q*math.tau/8; m.box(.28*math.cos(a),-.44,.6+.28*math.sin(a),.08,.07,.06,'b08a5a',ry=-a,bev=0)
@asset
def fort(m):
    m.box(0,0,0,2.9,2.5,.3,'574f5c',bev=.05)
    for sx in(-1,1):
        for sy in(-1,1):
            m.cyl(sx*1.2,sy*1.0,.2,.42,1.75,IR,.34,8,smooth=False); m.cyl(sx*1.2,sy*1.0,1.95,.45,.2,IR2,n=8,smooth=False)
            for q in range(8): a=q*math.tau/8; m.box(sx*1.2+.4*math.cos(a),sy+.4*math.sin(a) if sy>0 else -1+.4*math.sin(a),2.15,.12,.12,.16,IR2,bev=0)
            m.cyl(sx*1.2,sy*1.0,2.15,.2,.34,EMB,0,7,glow=1,smooth=False); m.box(sx*1.2,sy*1.0-.4*(1 if sy<0 else -1),1.0,.12,.05,.34,EMB,bev=0,glow=1)
    for sy in(-1,1): m.box(0,sy*1.0,.2,2.0,.26,1.0,IR); [m.box(-.85+i*.243,sy*1.0,1.2,.13,.28,.16,IR2,bev=0) for i in range(8)]
    for sx in(-1,1): m.box(sx*1.2,0,.2,.26,1.6,1.0,IR); [m.box(sx*1.2,-.6+i*.24,1.2,.28,.13,.16,IR2,bev=0) for i in range(6)]
    m.box(0,-1.12,.2,.62,.1,.72,'b08a5a'); m.box(0,-1.18,.2,.46,.04,.6,EMB,bev=0,glow=1)
    m.box(0,.1,.3,1.15,1.05,1.6,IR2,bev=.04); m.wins(0,.1,.6,1.15,1.05,1.1,3,3,2,(.15,.3),EMB); m.cyl(0,.1,1.9,.55,1.15,IR,.42,8,smooth=False); m.cyl(0,.1,3.05,.55,.18,IR2,n=8,smooth=False); m.cyl(0,.1,3.2,.36,.75,EMB,0,9,glow=1,smooth=False); m.cyl(.04,.1,3.2,.2,.5,'ffe07a',0,7,glow=1)
@asset
def mine(m):
    m.ball(0,.12,.05,.46,'5a5258',(1,.9,1.15),2,.1,smooth=False); m.box(0,-.32,0,.42,.14,.4,WOOD); m.box(0,-.4,0,.28,.03,.31,'1c1a20',bev=0)
    for sx in(-.07,.07): m.box(sx,-.55,.0,.025,.5,.03,STEEL,bev=0)
    m.box(0,-.62,.05,.24,.28,.16,IR2); m.ball(0,-.62,.22,.12,EMB,(1,1.1,.6),1,.1,glow=.8); m.box(.2,-.36,.36,.07,.07,.09,WIN,bev=0,glow=1)
@asset
def airship(m):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=16,v_segments=14,radius=1); bm.transform(RY(math.pi/2)); bm.transform(Matrix.Diagonal((1.9,.72,.72,1))); m.add(bm,'c4452f',smooth=False)
    for x in(-1.1,-.5,.1,.7,1.3): r=.725*math.sqrt(max(.01,1-(x/1.9)**2)); m.cyl(x-.03,0,0,r+.012,.06,'e0a72e',n=16,rot=RY(math.pi/2),smooth=False)
    m.box(.1,0,-1.12,1.0,.32,.26,'7a4a2e'); m.wins(.1,0,-1.05,1.0,.32,.14,5,1,1,(.12,.1)); m.box(.1,0,-.86,1.08,.38,.04,IR)
    for x in(-.3,.5):
        for y in(-.12,.12): m.cyl(x,y,-.86,.012,.3,DWOOD,n=4)
    for r in(0,math.pi/2,math.pi,-math.pi/2): 
        b2=bmesh.new(); bmesh.ops.create_cube(b2,size=1); b2.transform(RX(r)@Matrix.Translation((-1.7,0,.42))@Matrix.Diagonal((.6,.04,.5,1))); m.add(b2,'e0a72e')
# ---- 砂漠の島
@asset
def minaret(m):
    m.box(0,0,0,.6,.6,.5,'f7deb0'); m.wins(0,0,.12,.6,.6,.3,1,1,1,(.2,.26)); m.cyl(0,0,.5,.2,1.7,'f2cf98',.16,12)
    for z in(1.0,1.55): m.cyl(0,0,z,.215,.06,'2f9c9a',n=12)
    m.cyl(0,0,2.2,.3,.08,'f7deb0',n=14); 
    for q in range(6): a=q*math.tau/6; m.cyl(.2*math.cos(a),.2*math.sin(a),2.28,.025,.3,'f7deb0',n=6)
    m.cyl(0,0,2.3,.11,.24,WIN,n=10,glow=1); lathe(m,0,0,2.56,[(.27,0),(.29,.1),(.22,.26),(.08,.4),(.0,.5)],'2f9c9a',14); m.cyl(0,0,3.04,.012,.2,GOLD,n=5); m.ball(0,0,3.26,.035,GOLD,sub=1,glow=.5)
@asset
def dome(m):
    m.box(0,0,0,1.0,1.0,.75,'f2cf98',bev=.03); m.box(0,0,.75,1.06,1.06,.07,'f7deb0'); m.wins(0,0,.14,1.0,1.0,.48,3,3,1,(.18,.36)); m.cyl(0,0,.82,.42,.22,'f7deb0',n=16)
    for q in range(8): a=q*math.tau/8; m.box(.415*math.cos(a),.415*math.sin(a),.86,.03,.09,.13,WIN,rz=a,bev=0,glow=1)
    lathe(m,0,0,1.04,[(.42,0),(.48,.16),(.44,.38),(.28,.6),(.1,.75),(.0,.86)],['2f9c9a','43b5ad'],20); m.cyl(0,0,1.88,.02,.26,GOLD,n=5); m.ball(0,0,2.16,.05,GOLD,sub=1,glow=.5)
    for sx in(-1,1):
        for sy in(-1,1): m.cyl(sx*.45,sy*.45,.8,.07,.3,'f2cf98',n=8); lathe(m,sx*.45,sy*.45,1.1,[(.09,0),(.1,.05),(.05,.15),(0,.22)],'e0a72e',8)
@asset
def bazaar(m):
    m.box(0,.2,0,.95,.5,.62,'e8b980',bev=.03); m.box(0,.2,.6,1.0,.56,.07,'f7deb0'); m.wins(0,.2,.3,.95,.5,.24,3,1,1,(.13,.17))
    for i in range(6): m.box(-.4+i*.16,-.22,.44,.16,.46,.03,[RED,WHITE,'2f9c9a',WHITE,YEL,WHITE][i],rx=.36,bev=0)
    for sx in(-.45,.45): m.cyl(sx,-.4,0,.02,.38,DWOOD,n=5)
    for i,c in enumerate((RED,YEL,'7cc04a',TERRA)): m.cyl(-.3+i*.2,-.2,0,.09,.13,'a56b3f',.1,8); m.ball(-.3+i*.2,-.2,.15,.08,c,(1,1,.7),1)
@asset
def sunspire(m):
    for i,(r,h) in enumerate(((1.5,.22),(1.15,.22),(.8,.22))): m.cyl(0,0,i*.22,r,h,'f2cf98' if i%2 else 'f7deb0',r*.95,8,smooth=False)
    m.cyl(0,0,.66,.42,3.0,'f7e2b4',.22,4,RZ(math.pi/4),smooth=False)
    for z in(1.1,1.8,2.5): m.cyl(0,0,z,.4-.045*(z-1.1)*1.6,.08,GOLD,n=4,rot=RZ(math.pi/4),smooth=False,glow=.4)
    m.cyl(0,.08,4.3,.62,.16,GOLD,n=28,rot=RX(math.pi/2),glow=.8); m.cyl(0,.12,4.3,.42,.24,'fff0b0',n=24,rot=RX(math.pi/2),glow=1)
    for q in range(12): a=q*math.tau/12; m.box(.84*math.cos(a),0,4.3+.84*math.sin(a)-.05,.32,.1,.1,GOLD,ry=-a,glow=.8)
    for q in range(4): a=q*math.tau/4+.4; m.cyl(1.2*math.cos(a),1.2*math.sin(a),.2,.09,.7,'f2cf98',.07,8); m.cyl(1.2*math.cos(a),1.2*math.sin(a),.9,.12,.24,EMB,0,7,glow=1)
# ---- 飾り
@asset
def duck(m):
    m.ball(0,0,.42,.72,'ffd21f',(1.2,.95,.72),3); m.ball(-.72,0,.72,.3,'ffd21f',(1.1,.8,.6),2); m.ball(.45,0,1.2,.45,'ffd21f',sub=3); m.ball(.92,0,1.12,.2,'ff8a2b',(1.2,1.1,.45),2)
    for s in(-1,1): m.ball(.68,s*.27,1.34,.07,'20242a',sub=2); m.ball(-.05,s*.66,.52,.36,'ffc400',(1.2,.35,.6),2)
@asset
def whale(m):
    m.ball(0,0,.25,1.15,'3f77ad',(1.35,.9,.72),3); m.ball(.25,0,-.02,1.05,'e9f2f7',(1.25,.82,.55),3)
    m.cyl(-1.25,0,.3,.42,1.0,'3f77ad',.12,12,RY(-1.05))
    for s in(-1,1): m.ball(-2.1,s*.36,.95,.4,'3f77ad',(.7,1.1,.2),2); m.ball(1.0,s*.72,.4,.07,'20242a',sub=2); m.ball(.1,s*1.05,.0,.42,'356796',(.8,.8,.2),2)
    m.cyl(.3,0,1.0,.05,.5,'e8fbff',.08,8); [m.ball(.3+.3*math.cos(q),.3*math.sin(q),1.5,.16,'f4fdff',sub=2) for q in(0,1.57,3.14,4.71)]
@asset
def snowman(m):
    m.ball(0,0,.36,.42,'ffffff',(1,1,.9),3); m.ball(0,0,.95,.3,'ffffff',sub=3); m.cyl(0,-.27,.95,.05,.3,'ff8a2b',0,8,RX(math.pi/2)); m.cyl(0,0,1.18,.2,.32,RED,.17,12); m.cyl(0,0,1.16,.3,.05,RED,n=14); torus(m,0,0,.73,.24,.06,'2f9c9a')
    for s in(-1,1): m.ball(s*.1,-.27,1.03,.035,'20242a',sub=1); m.cyl(s*.34,0,.5,.025,.5,DWOOD,n=5,rot=RY(s*1.0))
@asset
def moai(m):
    m.box(0,0,0,.62,.5,.2,DSTONE); m.box(0,0,.18,.52,.46,1.15,STONE,bev=.1); m.box(0,-.24,.95,.56,.12,.14,STONE,bev=.03); m.box(0,-.3,.55,.13,.18,.45,STONE,bev=.04); m.box(0,-.25,.36,.26,.06,.07,DSTONE); m.box(0,.03,1.3,.4,.4,.24,'b8543f',bev=.05)
    for s in(-1,1): m.box(s*.15,-.235,.83,.13,.03,.09,'3a3f45',bev=0); m.box(s*.29,0,.6,.08,.2,.5,STONE,bev=.03)
@asset
def ufo(m):
    lathe(m,0,0,0,[(.3,0),(.95,.18),(1.15,.3),(.95,.42),(.45,.52),(.4,.55)],STEEL,24); m.ball(0,0,.5,.44,'8fe3ff',(1,1,.8),3,glow=.5)
    for q in range(10): a=q*math.tau/10; m.ball(1.08*math.cos(a),1.08*math.sin(a),.3,.075,[YEL,'ff6f9c','8fe08e'][q%3],sub=1,glow=1)
    m.cyl(0,0,-.03,.26,.05,WIN,n=16,glow=1)
@asset
def parasol(m):
    lathe(m,0,0,.9,[(.72,0),(.6,.16),(.35,.3),(.02,.38)],[RED,WHITE],12); m.cyl(0,0,0,.025,1.28,WHITE,n=6); m.box(.45,.1,.06,.34,.85,.06,'6fc7ff',rz=.2); m.box(.36,.5,.1,.34,.34,.05,'6fc7ff',rz=.2,rx=.6); m.ball(-.42,-.2,.16,.17,'ff6f9c',sub=2)
@asset
def rainbow(m):
    for i,c in enumerate(('ff5a4d','ff9f3a','ffd93b','5cc866','4aa3ff','8a6be0')):
        R=5.2-i*.24; bm=bmesh.new(); prev=None
        for q in range(33):
            a=math.pi*q/32; ring=[bm.verts.new(((R+dr)*math.cos(a),dy,(R+dr)*math.sin(a))) for dr,dy in((0,-.16),(.24,-.16),(.24,.16),(0,.16))]
            if prev: [bm.faces.new((prev[j],prev[(j+1)%4],ring[(j+1)%4],ring[j])) for j in range(4)]
            prev=ring
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,c,.35)
# ---- 手（人差し指を立てて下に押す）: 球の連なりをボクセルで溶接
def capsule(bm,a,b,r1,r2,n=22):
    a,b=Vector(a),Vector(b)
    for i in range(n+1):
        t=i/n; bmesh.ops.create_icosphere(bm,subdivisions=3,radius=r1+(r2-r1)*t,matrix=Matrix.Translation(a.lerp(b,t)))
def hand():
    bm=bmesh.new()
    capsule(bm,(0,0,.7),(0,.02,2.0),.7,.72); capsule(bm,(0,.02,2.0),(0,.06,3.5),.76,.8); capsule(bm,(0,.06,3.5),(.05,.3,5.0),.82,.9)
    for i,x in enumerate((1.45,2.85,4.15)):   # 握った3本
        r=.74-.05*i; capsule(bm,(x,.35,5.0-.05*i),(x,-.75,4.45),r,r*.96); capsule(bm,(x,-.75,4.45),(x,-1.15,5.2),r*.96,r*.9); capsule(bm,(x,-1.15,5.2),(x,-.45,5.75),r*.9,r*.85)
    for x,y,z,r in((.4,.4,6.0,1.05),(1.6,.5,6.0,1.15),(2.9,.5,6.0,1.12),(3.9,.45,6.0,1.0),(.8,.4,7.2,1.15),(2.2,.45,7.2,1.3),(3.4,.4,7.2,1.1),(2.0,.4,8.4,1.45)): bmesh.ops.create_icosphere(bm,subdivisions=3,radius=r,matrix=Matrix.Translation((x,y,z)))
    capsule(bm,(.9,-.1,7.6),(.35,-1.2,6.5),.95,.78); capsule(bm,(.35,-1.2,6.5),(1.5,-1.95,5.75),.74,.62)   # 親指
    capsule(bm,(2.0,.4,8.6),(2.1,.5,13),1.5,1.7)
    me=bpy.data.meshes.new('h'); bm.to_mesh(me); o=bpy.data.objects.new('h',me); bpy.context.collection.objects.link(o)
    r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=.085
    s=o.modifiers.new('s','SMOOTH'); s.iterations=9; s.factor=.5
    d=o.modifiers.new('d','DECIMATE'); d.ratio=.22
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); out=bmesh.new(); out.from_mesh(ev.to_mesh()); return out

# ---- 出力（AOを頂点に焼く）
random.seed(1); dirs=[]
for i in range(40):
    z=(i+.5)/40; a=i*2.399963; s=math.sqrt(1-z*z); dirs.append(Vector((s*math.cos(a),s*math.sin(a),z)))
out={}; tot=0
for name,m in A.items():
    V=[];F=[]
    for bm,c,g,sm in m.parts:
        o=len(V); bm.verts.index_update(); V+=[v.co.copy() for v in bm.verts]; F+=[[v.index+o for v in f.verts] for f in bm.faces]
    size=max((max(v[i] for v in V)-min(v[i] for v in V)) for i in range(3))
    bvh=BVHTree.FromPolygons(V,F); ground=name not in('sails','wheel','rocket','cloud','hand','ship','boat','balloon','floe','airship','duck','whale','ufo','rainbow')
    maxd=size*.45; ext=max(abs(c) for v in V for c in v); buf=bytearray(); n=0
    cache={}
    for bm,c,g,sm in m.parts:
        for f in bm.faces:
            area=f.calc_area()
            if area<1e-8: continue
            for v in f.verts:
                N=v.normal if sm and f.normal.dot(v.normal)>.5 else f.normal
                k=(round(v.co.x,3),round(v.co.y,3),round(v.co.z,3),round(N.x,1),round(N.y,1),round(N.z,1))
                if k not in cache:
                    up=Vector((0,0,1)) if abs(N.z)<.9 else Vector((1,0,0)); T=N.cross(up).normalized(); B=N.cross(T); P=v.co+N*.012+ (f.calc_center_median()-v.co)*.06; hit=0
                    for d in dirs:
                        D=T*d.x+B*d.y+N*d.z; h=bvh.ray_cast(P,D,maxd)
                        if h[0] is not None: hit+=1-.6*h[3]/maxd
                        elif ground and D.z<0 and P.z/-D.z<maxd: hit+=.55*(1-P.z/-D.z/maxd)
                    cache[k]=1-.75*hit/len(dirs)
                ao=1 if g else cache[k]
                p=[int(round(q/ext*32767)) for q in(v.co.x,v.co.z,-v.co.y)]; q=[int(round(t*127)) for t in(N.x,N.z,-N.y)]
                buf+=struct.pack('<3h3b4BB',*p,*q,*c,int(g*255),int(max(0,min(1,ao))*255)); n+=1
    out[name]={'n':n,'s':ext,'d':base64.b64encode(buf).decode()}; tot+=len(buf); print(name,n//3,'tris')
open('models.js','w').write('// Blenderで作ったモデル。1頂点14バイト: 位置i16x3 法線i8x3 色u8x3 発光u8 陰影u8\nwindow.MODELS='+json.dumps(out).replace('}, ','},\n')+';\n'); print(tot/1e6,'MB')
