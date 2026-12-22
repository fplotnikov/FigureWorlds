"""Second batch: copies take A (or the letters in PICKS) into both games. usage: install_picks2.py"""
import os, shutil, sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from generate2 import MUSIC,HELLO,H
from finish2 import MOVES
PICKS={}      # e.g. {"hello_fox":"b"}; everything else uses "a"
S=H+"/../FigureShelf/FigureShelf.swiftpm/Resources/Sounds/sfx_"; W=H+"/../FigureWorlds/FigureWorlds.swiftpm/Resources/Sounds/sfx_"
PLACES=["dance_pond","dance_snow","dance_workshop","dance_carnival"]   # Figure Worlds only
n=0
for k in list(MUSIC)+MOVES+["hello_"+a for a in HELLO]:
    for d in ([W] if k in PLACES else [S,W]):
        shutil.copy(f"{H}/out2/{k}_{PICKS.get(k,'a')}.m4a",d+k+".m4a"); n+=1
for d in (S,W): shutil.copy(d+"dance_dino.m4a",d+"dino_dance.m4a")     # dinosaurs dance to their tune in every place
print(n,"files")
