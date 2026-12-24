"""合成全部音效與環境音（原創，無外部素材）。執行：python3 tools/make_audio.py"""
import numpy as np, wave
R=32000; rng=np.random.default_rng(3)
def t(d): return np.arange(int(R*d))/R
def nz(d): return rng.uniform(-1,1,int(R*d))
def filt(x,lo,hi):
    f=np.fft.rfft(x); q=np.fft.rfftfreq(len(x),1/R); f*=1/(1+(lo/np.maximum(q,1))**4)*1/(1+(q/hi)**4); return np.fft.irfft(f,len(x))
def env(d,a=.004,k=6): x=t(d); return np.minimum(x/a,1)*np.exp(-k*x/d)
def tone(f0,f1,d): f=np.geomspace(f0,f1,int(R*d)); return np.sin(2*np.pi*np.cumsum(f)/R)
def verb(x,l=1.0,w=.3):
    ir=nz(l)*np.exp(-6*t(l)/l); ir=filt(ir,120,3500); n=len(x)+len(ir); y=np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(ir,n),n); y/=np.abs(y).max()+1e-9; o=np.zeros(n); o[:len(x)]=x; return o+w*y*np.abs(x).max()
def save(n,x,g=.8): x=np.tanh(x/np.abs(x).max()*1.3)*g/np.tanh(1.3); w=wave.open(f'assets/audio/{n}.wav','wb'); w.setparams((1,2,R,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def pad(x,n): o=np.zeros(max(n,len(x))); o[:len(x)]=x; return o
def mix(*a): n=max(map(len,a)); return sum(pad(x,n) for x in a)
for i in range(3):
    s=1+.13*i; d=.22; save(f'swing{i}',filt(nz(d),500*s,3200*s)*np.sin(np.pi*t(d)/d)**2,.4)
    save(f'hit{i}',verb(mix(filt(nz(.16),200,2600*s)*env(.16,.001,8),.9*tone(170*s,48,.2)*env(.2,.002,6),.25*filt(nz(.09),2500,8000)*env(.09,.001,9)),.35,.18),.7)
save('boom',verb(mix(filt(nz(.9),25,700)*env(.9,.003,6),1.2*tone(90,26,.9)*env(.9,.003,5),.4*filt(nz(.2),700,5000)*env(.2,.001,8)),1.6,.35),.95)
save('fire',verb(filt(nz(.6),150,2200)*np.minimum(t(.6)/.06,1)*np.exp(-5*t(.6)),.6,.2),.6)
ice=sum(tone(f,f*.97,.9)*env(.9,.001,7+i) for i,f in enumerate([1870,2630,3410,4490,5210])); save('ice',verb(mix(ice*.3,filt(nz(.5),3000,9000)*env(.5,.002,7)),1.3,.4),.55)
save('hurt',verb(mix(filt(nz(.2),150,900)*env(.2,.003,6),.7*tone(210,85,.25)*env(.25,.004,5)),.3,.15),.6)
save('die',verb(mix(filt(nz(.5),90,1200)*env(.5,.01,6),.6*np.sign(tone(130,40,.5))*env(.5,.02,5)*.4),.7,.25),.55)
save('loot',verb(mix(tone(1180,1180,.4)*env(.4,.002,7),pad(np.r_[np.zeros(2200),tone(1770,1770,.5)*env(.5,.002,7)],1)),.8,.3),.35)
chord=lambda fs,d,k,s: mix(*[np.r_[np.zeros(int(R*s*i)),(tone(f,f,d)+.35*tone(2*f,2*f,d)+.15*tone(3.01*f,3.01*f,d))*env(d,.01,k)] for i,f in enumerate(fs)])
save('legend',verb(chord([196,294,392,587,784],1.8,4,.08),2.4,.5),.6)
save('level',verb(chord([147,220,294,440,587],2,4,.1),2.4,.5),.65)
save('potion',verb(mix(*[np.r_[np.zeros(int(R*.07*i)),tone(300+90*i,520+90*i,.12)*env(.12,.01,4)] for i in range(4)]),.4,.2),.4)
save('roar',verb(filt(np.sign(tone(75,42,1.5))*(1+.6*np.sin(2*np.pi*27*t(1.5)))+1.2*nz(1.5),40,900)*np.sin(np.pi*np.minimum(t(1.5)/1.5,1))**.7,2,.4),.85)
save('step',filt(nz(.08),90,900)*env(.08,.002,7),.22)
save('click',filt(nz(.04),800,4000)*env(.04,.001,7),.25)
# 24 秒可循環環境音：低頻持續音、風、遠方鐘聲
D=24; x=t(D); lp=lambda f:np.sin(2*np.pi*np.round(f*D)/D*x)
dr=sum(a*lp(f)*(1+.5*np.sin(2*np.pi*k/D*x+f)) for f,a,k in [(41.2,.9,1),(41.7,.7,2),(61.8,.5,3),(82.4,.28,2),(98,.2,1),(123.5,.1,3)])
w=filt(nz(D),180,700); fade=int(R*2); w[:fade]=w[:fade]*np.linspace(0,1,fade)+w[-fade:]*np.linspace(1,0,fade)*0; w[-fade:]*=np.linspace(1,0,fade); w*=.8*(1+.7*np.sin(2*np.pi*2/D*x))
b=np.zeros(len(x))
for s,f in [(5,110),(14.5,98)]:
    q=sum(tone(f*m,f*m,7)*env(7,.004,5+m)*a for m,a in [(1,.5),(2.02,.35),(2.76,.3),(4.1,.12)]); i=int(R*s); b[i:i+len(q)]+=q[:len(b)-i]
save('ambient',dr*.35+w*.35+b*.4,.6)
