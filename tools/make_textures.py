"""生成可無縫拼貼的石材貼圖：albedo、normal、ORM（粗糙度在 G）。執行：python3 tools/make_textures.py"""
import numpy as np
from PIL import Image
S=1024; rng=np.random.default_rng(4)
def noise(freq,oct=5,beta=.55):
    out=np.zeros((S,S)); a=1; t=0
    for o in range(oct):
        f=freq*2**o; g=rng.random((f,f)); u=np.arange(S)/S*f; i=u.astype(int); w=u-i; w=w*w*(3-2*w); j=(i+1)%f
        r0=g[i][:,i]*(1-w)+g[i][:,j]*w; r1=g[j][:,i]*(1-w)+g[j][:,j]*w
        out+=a*(r0*(1-w[:,None])+r1*w[:,None]); t+=a; a*=beta
    return out/t
def ss(a,b,x): x=np.clip((x-a)/(b-a),0,1); return x*x*(3-2*x)
def save(name,alb,h,rough,strength):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*strength; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*strength
    n=np.dstack([-dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
    f=lambda a:Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8))
    f(alb).save(f'assets/textures/{name}_a.png'); f(n*.5+.5).save(f'assets/textures/{name}_n.png')
    ao=np.clip(.35+h,0,1); f(np.dstack([ao,rough,h])).save(f'assets/textures/{name}_o.png')
# 鋪石地板：錯縫、大小不一的石板
yy,xx=np.mgrid[0:S,0:S]/S; wx=(noise(4)-.5)*.02; wy=(noise(4)-.5)*.02
X=(xx+wx)%1; Y=(yy+wy)%1; rows=8; r=np.floor(Y*rows).astype(int)%rows; v=Y*rows-np.floor(Y*rows)
edge=np.zeros((S,S)); idv=np.zeros((S,S)); tilt=np.zeros((S,S))
for k in range(rows):
    n=rng.integers(4,7); c=np.sort((np.arange(n)+rng.uniform(-.24,.24,n)+rng.random())/n%1); m=r==k; x=X[m]
    idx=np.searchsorted(c,x)%n; lo=c[idx-1]; w=(c[idx]-lo)%1; u=((x-lo)%1)/w
    edge[m]=np.minimum(np.minimum(u,1-u)*w,np.minimum(v[m],1-v[m])/rows); idv[m]=rng.random(n)[idx]; tx=rng.uniform(-1,1,n)[idx]; ty=rng.uniform(-1,1,n)[idx]; tilt[m]=tx*(u-.5)+ty*(v[m]-.5)
n1=noise(8); n2=noise(32,4); cr=np.abs(noise(6,4)-.5); crack=1-ss(.0,.012,cr); crack*=ss(.45,.6,noise(3,3))
slab=ss(.002,.014+.008*n2,edge)
h=slab*(.55+.16*idv+.1*tilt+.14*n1+.1*n2)-crack*.22*slab
base=np.array([.34,.32,.305])*(.55+.6*idv[...,None])*(.6+.75*n1[...,None])*(.85+.3*n2[...,None])
base+=(np.array([.05,.025,0])*(idv[...,None]-.5))
moss=ss(.52,.72,noise(5))*(1-slab*.75); dirt=np.array([.075,.058,.042]); alb=base*slab[...,None]+dirt*(1-slab[...,None])
alb=alb*(1-.75*crack[...,None]); alb=alb*(1-moss[...,None]*.6)+np.array([.09,.105,.045])*moss[...,None]*.6
save('floor',alb,h,.95-.32*slab*(.5+.5*n1),11)
# 粗鑿石面：給牆、柱、角色材質細節
a=noise(4,7,.62); b=noise(24,5,.6); pit=ss(.6,.95,noise(20,4)); h=.65*a+.35*b-.12*pit
save('rock',np.dstack([.35+.75*a+.3*b-.12*pit]*3),h,.6+.4*b,16)
# 泥土
a=noise(6,7,.62); p=ss(.66,.74,noise(40,3)); h=.7*a+.35*p
save('dirt',np.array([.17,.125,.09])*(.35+1.1*a[...,None])+p[...,None]*np.array([.09,.08,.07]),h,np.full((S,S),.95),12)
# shader 用雜訊：R 為三階 fbm、G 為單階；一張貼圖涵蓋 16 個單位
def vn(f):
    g=rng.random((f,f)); u=np.arange(S)/S*f; i=u.astype(int); w=u-i; w=w*w*(3-2*w); j=(i+1)%f
    return (g[i][:,i]*(1-w)+g[i][:,j]*w)*(1-w[:,None])+(g[j][:,i]*(1-w)+g[j][:,j]*w)*w[:,None]
save_n=np.dstack([vn(16)*.5+vn(32)*.3+vn(80)*.2,vn(16),vn(16)]); Image.fromarray((save_n*255).astype(np.uint8)).save('assets/textures/noise.png')
