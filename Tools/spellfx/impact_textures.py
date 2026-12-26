import numpy as np, cv2
rng=np.random.default_rng(7)
S=512
yy,xx=np.mgrid[0:S,0:S].astype(np.float32); cx=(xx-S/2)/(S/2); cy=(yy-S/2)/(S/2)
R=np.hypot(cx,cy); A=np.arctan2(cy,cx)
def noise(sc,oct=5,seed=0,shape=(S,S)):
    r=np.random.default_rng(seed); out=np.zeros(shape,np.float32); amp=1;tot=0
    for o in range(oct):
        n=max(2,int(sc*2**o)); g=r.random((n+3,n+3)).astype(np.float32)
        out+=amp*cv2.resize(g,(shape[1],shape[0]),interpolation=cv2.INTER_CUBIC); tot+=amp; amp*=.55
    return out/tot
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def save(n,rgb,a):
    im=np.dstack([rgb[...,::-1],a[...,None] if a.ndim==2 else a]); cv2.imwrite(n,(np.clip(im,0,1)*255).astype(np.uint8)); print(n,round(float(a.mean()),3))
# ---- Kegare stains
def splat(i,streak):
    r=np.random.default_rng(100+i); f=np.full((S,S),9.,np.float32)
    ang=r.uniform(0,6.28) if streak else 0
    def blob(x,y,rad,sx=1,sy=1,th=0):
        dx,dy=cx-x,cy-y; c,s=np.cos(th),np.sin(th); u=(dx*c+dy*s)/sx; v=(-dx*s+dy*c)/sy
        return np.hypot(u,v)-rad
    def smin(a,b,k=.05): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
    f=blob(0,0,.22+.05*r.random())
    for k in range(9):
        a=r.uniform(0,6.28) if not streak else ang+r.normal(0,.5); d=r.uniform(.1,.3); f=smin(f,blob(d*np.cos(a),d*np.sin(a),r.uniform(.07,.17)),.08)
    for k in range(26):       # thrown fingers with a drop at the end
        a=r.uniform(0,6.28) if not streak else ang+r.normal(0,.42); d0=.2; d1=r.uniform(.32,.86) if streak else r.uniform(.3,.66)
        w=r.uniform(.006,.022); m=(d0+d1)/2
        f=np.minimum(f,blob(m*np.cos(a),m*np.sin(a),1.,(d1-d0)/2,w,a)*w) if False else np.minimum(f,(np.hypot(np.clip(cx*np.cos(a)+cy*np.sin(a)-d0,None,0)+np.clip(cx*np.cos(a)+cy*np.sin(a)-d1,0,None),-cx*np.sin(a)+cy*np.cos(a))-w*(1.15-.8*np.clip((cx*np.cos(a)+cy*np.sin(a)-d0)/(d1-d0),0,1))))
        f=np.minimum(f,blob(d1*np.cos(a),d1*np.sin(a),w*r.uniform(1.2,2.4),1.5,1,a))
    for k in range(90):
        a=r.uniform(0,6.28) if not streak else ang+r.normal(0,.6); d=r.uniform(.3,.95); f=np.minimum(f,blob(d*np.cos(a),d*np.sin(a),r.uniform(.003,.016),r.uniform(1,2.2),1,a))
    f+= (noise(9,4,200+i)-.5)*.045
    al=ss(.008,-.008,f)
    depth=ss(0,-.16,f); n=noise(6,6,300+i)
    col=np.array([.105,.028,.030],np.float32)*(1-.72*depth[...,None])*(.75+.6*n[...,None])
    rim=np.exp(-((f+.012)/.010)**2)*.35; col*= (1-rim[...,None])
    al*= .80+.18*depth+.0*n; al*=ss(1.0,.93,R)
    save(f'kg_stain{i}.png',col,al)
for i in range(1,5): splat(i,i>=3)
# ---- bullet holes
def hole_conc(i):
    n=noise(7,5,400+i); r2=R*(1+.0)+ (noise(5,4,410+i)-.5)*.30
    core=ss(.17,.10,r2); crater=ss(.52,.40,r2)*(1-core); crk=np.zeros_like(R)
    r=np.random.default_rng(420+i)
    for k in range(7):
        a=r.uniform(0,6.28); da=np.abs(np.angle(np.exp(1j*(A-a-(noise(6,3,430+i*9+k)-.5)*.9)))); L=r.uniform(.6,.95); ww=np.maximum(.013*(1-np.clip(R/L,0,1)),1e-5); crk=np.maximum(crk,np.clip(1.4-da*R/ww,0,1)*ss(.2,.34,R)*(R<L))
    lit=(.56+.30*n)*(1-.35*ss(.1,.5,(cx+cy)*.7+.25)) ; g=np.gradient(n)[0]*30
    col=np.repeat((lit+g)[...,None],3,2)*np.array([1,.97,.92]); col=col*(1-core[...,None])+np.array([.03,.03,.03])*core[...,None]
    dust=ss(.95,.45,r2)*.33; al=np.maximum(np.maximum(core,crater*.96),np.maximum(crk*.85,dust*(.4+n*.8)))
    col=np.where((crk>.4)[...,None]&(crater<.4)[...,None],.06,col); save(f'hole_concrete{i}.png',col.astype(np.float32),al)
hole_conc(1);hole_conc(2)
def hole_metal():
    r2=R+(noise(8,3,500)-.5)*.05; core=ss(.20,.17,r2); lip=np.exp(-((r2-.235)/.040)**2); dent=ss(.62,.24,r2)
    li=.5+.5*np.cos(A+2.3); col=np.repeat((.10+lip*(.25+.65*li)+.16*dent*(1-li))[...,None],3,2); col=col*(1-core[...,None])+.015*core[...,None]
    al=np.maximum(core,np.maximum(lip*.95,dent*.55)); save('hole_metal.png',col.astype(np.float32),al)
hole_metal()
def hole_wood():
    n=noise(5,4,600); r2=np.hypot(cx*1.45,cy*.72)+(noise(9,4,610)-.5)*.16; core=ss(.17,.12,r2); r=np.random.default_rng(62); sp=np.zeros_like(R); tone=np.zeros_like(R)
    for k in range(34):
        x0=r.normal(0,.13); L=r.uniform(.25,.85); y0=r.normal(0,.05); w=r.uniform(.010,.03); up=r.choice([-1,1]); t=np.clip((cy-y0)*up/L,0,1.2); d=np.abs(cx-x0-r.normal(0,.12)*t); m=ss(w*(1-t),w*(1-t)*.35,d)*((cy-y0)*up>0)*(t<1); sp=np.maximum(sp,m); tone=np.where(m>.3,r.uniform(.45,.95),tone)
    base=np.array([.80,.60,.38],np.float32); col=base*(.45+.75*tone[...,None])*(.7+.6*n[...,None]); col=col*(1-core[...,None])+np.array([.04,.025,.015])*core[...,None]
    al=np.maximum(core,sp*.95); save('hole_wood.png',col.astype(np.float32),al)
hole_wood()
def hole_glass():
    r=np.random.default_rng(77); al=np.zeros_like(R)
    for k in range(17):
        a=k/17*6.283+r.normal(0,.11); L=r.uniform(.55,.98); da=np.abs(np.angle(np.exp(1j*(A-a-(noise(4,2,700+k)-.5)*.22))))*R; al=np.maximum(al,ss(.008,.0025,da)*ss(L,L*.8,R)*(R>.06))
    for rr in (.16,.29,.47,.66):
        seg=ss(.010,.004,np.abs(R*(1+.05*np.cos(A*17+rr*20))-rr)); al=np.maximum(al,seg*(noise(6,2,720+int(rr*100))>.42)*.9)
    core=ss(.10,.08,R+(noise(10,2,730)-.5)*.06); frost=ss(.24,.08,R)*.75; col=np.repeat((.82+0*R)[...,None],3,2); col=col*(1-core[...,None])+.03*core[...,None]; al=np.maximum(np.maximum(al*.85,frost),core); save('hole_glass.png',col.astype(np.float32),al)
hole_glass()
# ---- spray flipbook 4x4, white, tinted in game
N=16; F=256; sheet=np.zeros((F*4,F*4,4),np.float32); r=np.random.default_rng(9)
m=230; ang=r.uniform(0,6.283,m); sp=np.abs(r.normal(0,.55,m))+.12; sz=r.uniform(.006,.030,m)*(1.2-np.clip(sp,0,1)*.7); y2,x2=np.mgrid[0:F,0:F].astype(np.float32); X=(x2-F/2)/(F/2); Y=(y2-F/2)/(F/2)
for f in range(N):
    t=(f+1)/N; e=1-np.exp(-3.4*t); al=np.zeros((F,F),np.float32)
    for k in range(m):
        d=sp[k]*e*.98; px,py=d*np.cos(ang[k]),d*np.sin(ang[k])+.16*t*t; L=.10*sp[k]*np.exp(-3*t)+.004; c,s=np.cos(ang[k]),np.sin(ang[k]); u=(X-px)*c+(Y-py)*s; v=-(X-px)*s+(Y-py)*c; q=np.hypot(np.clip(np.abs(u)-L,0,None),v)-sz[k]*(1-.45*t); al=np.maximum(al,np.clip(.5-q*F/3,0,1))
    mist=np.exp(-(np.hypot(X,Y)/(.16+.62*e))**2*2.2)*(.62*(1-t)**1.3)*(.35+1.1*noise(5,4,900+f,(F,F))); al=np.maximum(al*(1-.55*t**2),mist); al*=ss(.99,.86,np.maximum(np.abs(X),np.abs(Y)))
    sh=.72+.28*noise(9,2,950+f,(F,F)); i,j=divmod(f,4); sheet[i*F:(i+1)*F,j*F:(j+1)*F]=np.dstack([sh,sh,sh,al])
cv2.imwrite('kg_spray.png',(np.clip(sheet,0,1)*255).astype(np.uint8))
names=['kg_stain1','kg_stain2','kg_stain3','kg_stain4','hole_concrete1','hole_concrete2','hole_metal','hole_wood','hole_glass']
tiles=[]
for q,nm in enumerate(names):
    im=cv2.imread(nm+'.png',-1).astype(np.float32)/255; bg=np.ones((S,S,3),np.float32)*(np.array([.38,.40,.42]) if q!=7 else np.array([.16,.26,.36])); tiles.append(cv2.resize((im[...,:3]*im[...,3:]+bg*(1-im[...,3:])),(300,300)))
sp=cv2.resize(cv2.imread('kg_spray.png',-1).astype(np.float32)/255,(300,300)); tiles.append(sp[...,:3]*np.array([.12,.10,.35])*sp[...,3:]+.6*(1-sp[...,3:]))
cv2.imwrite('_sheet.png',(np.vstack([np.hstack(tiles[:5]),np.hstack(tiles[5:])])*255).astype(np.uint8))
