"""Copies the sounds Fedir picked (2026-12-21) into both games."""
import os, subprocess, numpy as np, soundfile as sf
H=os.path.join(os.path.dirname(os.path.abspath(__file__)),".."); D=H+"/.."
S=D+"/FigureShelf/FigureShelf.swiftpm/Resources/Sounds/"; W=D+"/FigureWorlds/FigureWorlds.swiftpm/Resources/Sounds/"
def put(take,dests,gain=1.0,mono=False,rate="128000"):
    x,sr=sf.read(f"{H}/out/{take}.wav",always_2d=True)
    if mono: x=x.mean(1,keepdims=True)
    x=x*gain; tmp=H+"/out/_tmp.wav"; sf.write(tmp,x,sr,subtype="PCM_16")
    for d in dests:
        subprocess.run(["afconvert","-f","m4af","-d","aac","-b",rate,tmp,d],check=True)
        print(os.path.relpath(d,D),f"{len(x)/sr:.2f}s peak {20*np.log10(abs(x).max()):.1f} dBFS {os.path.getsize(d)//1024} KB")
    os.remove(tmp)
put("village_4",[W+"sfx_dance_village.m4a"])
put("dino_4",[S+"sfx_dance_dino.m4a",W+"sfx_dance_dino.m4a",W+"sfx_dance_prehistoric.m4a"])   # Dino Valley shares the dinosaur tune
put("steps_3",[S+"sfx_run.m4a",W+"sfx_run.m4a"])
put("dinocall_1",[S+"sfx_dino_wave.m4a",W+"sfx_dino_wave.m4a"])
put("pond_3",[W+"amb_pond.m4a"],rate="96000"); put("dinovalley_1",[W+"amb_prehistoric.m4a"],rate="96000")
# WorldSounds plays these at 0.7, which the listening page had already applied, so undo it here.
put("splash_4",[W+"world_splash.m4a"],1/.7,True,"64000"); put("quack_4",[W+"world_quack.m4a"],1/.7,True,"64000")
