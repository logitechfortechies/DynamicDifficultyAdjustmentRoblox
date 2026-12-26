import numpy as np, cv2
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
F=256; sheet=np.zeros((F*2,F*2,4),np.float32)
yy,xx=np.mgrid[0:F,0:F].astype(np.float32); X=(xx-F/2)/(F/2); Y=(yy-F/2)/(F/2)
def noise(sc,seed,octv=4):
    r=np.random.default_rng(seed); o=np.zeros((F,F),np.float32); a=1; t=0
    for k in range(octv):
        n=int(sc*2**k); o+=a*cv2.resize(r.random((n+3,n+3)).astype(np.float32),(F,F),interpolation=cv2.INTER_CUBIC); t+=a; a*=.55
    return o/t
for f in range(4):
    r=np.random.default_rng(40+f); R=np.hypot(X,Y); A=np.arctan2(Y,X)
    n=noise(5,60+f)-.5; I=np.exp(-(R/.20)**2)*1.1
    k=[5,6,4,5][f]
    for i in range(k):                       # ragged petals of burning gas, not a perfect star
        a=i/k*6.283+r.normal(0,.22); L=r.uniform(.42,.88); w=r.uniform(.17,.32)
        d=np.angle(np.exp(1j*(A-a+n*.7))); u=R*np.cos(d); v=R*np.sin(d)
        body=np.exp(-(v/(w*(.35+.9*np.clip(u/L,0,1))*(1-.85*np.clip(u/L,0,1))+.004))**2)*ss(L,L*.25,u+n*.35)*(u>0)
        I=np.maximum(I,body*(.85-.35*np.clip(u/L,0,1)))
    I+=np.exp(-(R/.5)**2)*.16; I*=.7+.6*noise(9,70+f); I*=ss(.98,.78,R); I=np.clip(I,0,1.2)
    col=np.stack([np.ones_like(I),.50+.48*ss(.25,.95,I),.16+.70*ss(.5,1.05,I)],-1)
    i,j=divmod(f,2); sheet[i*F:(i+1)*F,j*F:(j+1)*F]=np.dstack([col[...,::-1],np.clip(I,0,1)])
cv2.imwrite('muzzle_flash.png',(np.clip(sheet,0,1)*255).astype(np.uint8))
h,w=64,256; y,x=np.mgrid[0:h,0:w].astype(np.float32); v=(y-h/2)/(h/2); u=x/w
a=np.exp(-(v/.28)**2)*ss(0,.75,u)*ss(1,.96,u); im=np.dstack([np.ones((h,w,3),np.float32),a]); cv2.imwrite('streak.png',(im*255).astype(np.uint8))
p=sheet[...,:3]*sheet[...,3:]+np.array([.12,.11,.10])*(1-sheet[...,3:]); cv2.imwrite('_flash.png',(p*255).astype(np.uint8))
