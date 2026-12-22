"""Second batch: picks the two gentlest takes, then loops / trims / levels them. Writes out2/<name>_a|b.wav and .m4a"""
import os, sys, subprocess, numpy as np, soundfile as sf
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from finish import music,band,level,effect,lufs,feats,db,SR,H
from generate2 import MUSIC,HELLO
O=H+"/out2/"
def env(y): h=int(.05*SR); q=len(y)//h; return 20*np.log10(np.sqrt((y[:q*h]**2).reshape(q,-1).mean(1))+1e-4)
def rough(y):    # bigger = harsher: bright energy, spiky loudness
    m=y.mean(1); X=abs(np.fft.rfft(m))**2; f=np.fft.rfftfreq(len(m),1/SR); e=env(y/abs(y).max())
    return float(3*X[f>3500].sum()/X.sum()+np.maximum(np.diff(e[e>-30]) if (e>-30).sum()>1 else [0],0).max()/20)
def raw(n,s):
    x,_=sf.read(f"{H}/raw2/{n}_{s}.wav",always_2d=True); return x/max(abs(x).max(),1e-9),abs(x).max()
def pad(y,sec,at=0.0):
    z=np.zeros((int(sec*SR),2)); i=int(at*SR); y=y[:len(z)-i].copy(); k=min(len(y),int(.06*SR)); y[-k:]*=np.linspace(1,0,k)[:,None]; z[i:i+len(y)]=y; return z
def put(z,y,t,g=1.0): i=int(t*SR); y=y[:max(0,len(z)-i)]; z[i:i+len(y)]+=g*y
def build(n,s):
    x,_=raw(SRC.get(n,n),s)
    if n in MUSIC: y,i=music(band(x,55,9000)); return y,i
    if n.startswith("hello_"): y,i=effect(band(x,90,6500),1.9); return pad(y,min(2.35,.2+len(y)/SR),.2),i
    if n=="jump":
        x,_=raw("jump_one",s); y,_=effect(band(x,80,6000),.7); z=np.zeros((int(2.4*SR),2)); [put(z,y,.12+.8*h,(1,.9,.95)[h]) for h in range(3)]; return z,""
    if n=="dino_run":
        x,_=raw("dino_step",s); y,_=effect(band(x,45,2500),.4); z=np.zeros((int(4*SR),2)); [put(z,y,.15+.42*k,1 if k%2==0 else .82) for k in range(9)]; return z,""
    if n=="dino_jump":
        x,_=raw("dino_step",s); y,_=effect(band(x,45,2500),.5); w,_=effect(band(raw("spin",s)[0],100,2500),.8); z=np.zeros((int(2.4*SR),2)); put(z,w,.2,.35); put(z,y,1.15); return z,""
    L={"spin":1.55,"dino_fly":4,"sea_jump":2.4,"sea_run":4,"sea_wave":2.4}[n]; y,_=effect(band(x,70,5500),L); return y,""
SRC={"jump":"jump_one","dino_run":"dino_step","dino_jump":"dino_step"}
MOVES=["jump","spin","dino_run","dino_jump","dino_fly","sea_jump","sea_run","sea_wave"]
def job(n):
    c=[]
    for s in (1,2,3):
        y,i=build(n,s); pk=raw(SRC.get(n,n),s)[1]
        if n in MUSIC: join=float(i.split()[-1]); r=(1-join)+rough(y)*.3
        else: r=rough(y)
        if pk<10**(-45/20): r+=5
        c.append((r,s,y,pk,i))
    c.sort(key=lambda t:t[0]); out=[]
    for tag,(r,s,y,pk,i) in zip("ab",c):
        T,C=(-27,-13) if n in MUSIC else (-27,-15) if n.startswith("hello") else (-30,-15)
        y=level(y,T,C); sf.write(O+f"{n}_{tag}.wav",y,SR,subtype="PCM_16")
        subprocess.run(["afconvert","-f","m4af","-d","aac","-b","128000" if n in MUSIC else "80000",O+f"{n}_{tag}.wav",O+f"{n}_{tag}.m4a"],check=True)
        out.append(f"{tag}=take{s} rough {r:.2f} raw {db(pk):.0f}dB {len(y)/SR:.2f}s {lufs(y):.1f} LUFS pk {db(abs(y).max()):.1f}{' '+i if n in MUSIC else ''}")
    return f"{n:18s} "+" | ".join(out)
if __name__=="__main__":
    os.makedirs(O,exist_ok=True)
    with ProcessPoolExecutor(6) as e: print("\n".join(e.map(job,list(MUSIC)+MOVES+["hello_"+k for k in HELLO])))
