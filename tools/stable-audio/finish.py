"""Turn raw takes into game-ready samples: seamless loops, soft starts, no sudden peaks, level-matched to the current sounds."""
import os, subprocess, numpy as np, soundfile as sf, pyloudnorm as pyln, warnings
from concurrent.futures import ProcessPoolExecutor
from scipy.signal import butter, sosfiltfilt
from scipy.ndimage import minimum_filter1d, uniform_filter1d
warnings.filterwarnings("ignore")
H=os.path.join(os.path.dirname(os.path.abspath(__file__)),".."); SR=44100
db=lambda v:20*np.log10(max(v,1e-9))
def lufs(x):
    x=np.atleast_2d(x.T).T
    while len(x)<SR*3: x=np.concatenate([x,x])       # short sounds: repeat so the meter has enough to read
    return pyln.Meter(SR).integrated_loudness(x)
def band(x,lo,hi): return sosfiltfilt(butter(2,[lo,hi],'band',fs=SR,output='sos'),x,axis=0)
def limit(x,ceil):                                    # look-ahead peak limiter, smooth gain
    p=abs(x).max(1); g=np.minimum(1,ceil/np.maximum(p,1e-9)); w=int(.01*SR)|1
    return x*uniform_filter1d(minimum_filter1d(g,2*w+1),w)[:,None]
def level(x,target,ceil):
    for _ in range(4): x=limit(x*10**((target-lufs(x))/20),10**(ceil/20))
    return x
def feats(x,hop):
    m=x.mean(1); w=np.hanning(4096); f=np.fft.rfftfreq(4096,1/SR); e=np.geomspace(60,6000,49); 
    F=np.array([abs(np.fft.rfft(m[i:i+4096]*w)) for i in range(0,len(m)-4096,hop)])
    B=np.log1p(30*np.stack([F[:,(f>=a)&(f<b)].sum(1) if ((f>=a)&(f<b)).any() else F[:,0]*0 for a,b in zip(e[:-1],e[1:])],1)); return B-B.mean(0)
def music(x,L=16.0):
    hop=SR//20; F=feats(x,hop); o=np.maximum(np.diff(F,axis=0),0).sum(1); n=int(L*20)
    ph=max(range(10),key=lambda k:o[k::10].sum())    # beat position, 0.5 s grid
    best=(-9,0)
    for s in range(ph,len(F)-n-40,10):
        a=F[s:s+40].ravel(); b=F[s+n:s+n+40].ravel(); sim=a@b/np.sqrt((a@a)*(b@b)+1e-9)
        e=F[s:s+n].mean(1); steady=-(np.convolve(e,np.ones(20)/20,'valid').std())*.1
        if sim+steady>best[0]: best=(sim+steady,s,sim)
    s=best[1]; i=s*hop; 
    j=max(0,i-int(.03*SR)); N=int(L*SR); y=x[j:j+N].copy(); k=int(.025*SR); f=np.linspace(0,1,k)[:,None]
    y[:k]=y[:k]*f+x[j+N:j+N+k]*(1-f)                  # the join: end of the loop flows into its start
    return y,f"loop from {j/SR:.2f}s join match {best[2]:.2f}"
def ambience(x,L=20.0):
    x=x[int(.5*SR):int(28.5*SR)]; N=int(L*SR); k=int(3*SR)
    m=np.sqrt(uniform_filter1d((x**2).mean(1),int(.4*SR))); g=(np.median(m)/np.maximum(m,1e-9)); g=np.where(g<1,g**.6,1)   # soften loud moments
    x=x*uniform_filter1d(g,int(.2*SR))[:,None]; y=x[:N].copy(); f=np.linspace(0,1,k)[:,None]
    y[:k]=y[:k]*np.sqrt(f)+x[N:N+k]*np.sqrt(1-f); return y,"loop 20 s"
def effect(x,maxlen):
    r=np.sqrt(uniform_filter1d((x**2).mean(1),int(.01*SR))); a=np.where(r>r.max()*.03)[0]
    y=x[max(0,a[0]-int(.02*SR)):min(a[-1]+int(.08*SR),a[0]+int(maxlen*SR))].copy(); i,o=int(.015*SR),int(.08*SR)
    y[:i]*=(.5-.5*np.cos(np.pi*np.arange(i)/i))[:,None]; y[-o:]*=np.linspace(1,0,o)[:,None]; return y,"trimmed"
JOBS={"village":("m",(1,2,3,4)),"dino":("m",(1,2,3,4)),"pond":("a",(1,2,3)),"dinovalley":("a",(1,3)),
      "splash":("e",(3,4),1.3),"steps":("e",(1,3),4),"dinocall":("e",(4,1),2),"quack":("e",(4,2),1)}
CEIL={"m":-13,"e":-15}   # the games keep peaks near -15 dBFS
def cur(n):
    p=[os.path.join(H,"current",n+e) for e in (".wav",".m4a") if os.path.exists(os.path.join(H,"current",n+e))]
    if not p: return None
    r=subprocess.run(["ffmpeg","-v","error","-i",p[0],"-f","f32le","-ac","2","-ar",str(SR),"-"],capture_output=True).stdout
    return np.frombuffer(r,np.float32).reshape(-1,2).astype(float)
def job(a):
    n,s=a; k=JOBS[n]; x,_=sf.read(f"{H}/raw/{n}_{s}.wav",always_2d=True); x=x/abs(x).max()
    c=cur(n); T=lufs(c) if c is not None else -36.0
    if k[0]=="m": y,i=music(band(x,55,9000)); y=level(y,T,CEIL[k[0]])
    elif k[0]=="a": y,i=ambience(band(x,90,7000)); y=level(y,T,-20)
    else: y,i=effect(band(x,70,8000),k[2]); y=level(y,T,CEIL[k[0]])
    out=f"{H}/out/{n}_{s}"; sf.write(out+".wav",y,SR,subtype="PCM_16")
    subprocess.run(["afconvert","-f","m4af","-d","aac","-b","128000",out+".wav",out+".m4a"],check=True)
    h=int(.05*SR); q=len(y)//h; r=20*np.log10(np.sqrt((y[:q*h].reshape(q,h,2)**2).mean((1,2)))+1e-5); body=np.maximum(r,-60)
    return f"{n}_{s:<2} {len(y)/SR:5.2f}s target {T:6.1f} LUFS got {lufs(y):6.1f} peak {db(abs(y).max()):6.1f} (current peak {db(abs(c).max()) if c is not None else 0:6.1f}) loudest-vs-median {body.max()-np.median(body):4.1f}dB {os.path.getsize(out+'.m4a')//1024}KB {i}"
if __name__=="__main__":
    os.makedirs(H+"/out",exist_ok=True)
    with ProcessPoolExecutor(5) as e: print("\n".join(e.map(job,[(n,s) for n,k in JOBS.items() for s in k[1]])))
