"""Second batch: tunes for every kind of figure and place, moves, and a hello per animal. usage: generate2.py <part 0-2>"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
H=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),"..")); MLX=H+"/model-code/optimized/mlx"; RAW=H+"/raw2"
M="TrackType: Music, VocalType: Instrumental. "; E=" Cozy, simple, repetitive, steady, soft dynamics. 120 BPM"
MUSIC={
"dance":"A cheerful gentle children's tune for little toy animals dancing. Marimba and glockenspiel melody, soft pizzicato strings, warm bass, light shaker.",
"dance_creature":"A dreamy magical children's tune for imaginary creatures. Music box and celesta melody, soft harp, warm pad, light tambourine beat.",
"dance_robot":"A friendly cute electro children's tune for toy robots. Soft rounded synth melody, gentle beep boops, light electronic drums, warm synth bass.",
"anim_dance":"A gentle vintage theme park tune. Soft calliope organ melody, glockenspiel, light brushed snare, oom-pah tuba.",
"dance_pond":"A calm happy forest tune. Wooden flute melody, acoustic guitar picking, soft harp, light hand percussion.",
"dance_snow":"A cozy winter tune. Music box and celesta melody, soft sleigh bells, warm strings, light bass.",
"dance_workshop":"A playful toy workshop tune. Soft square synth and xylophone melody, wood block ticking, gentle bass, light beat.",
"dance_carnival":"A sweet night carnival tune. Soft accordion and glockenspiel melody, oom-pah bass, light brushed drums, twinkling bells."}
S="TrackType: SFX, "; C=", soft, gentle, quiet, clean, close recording"
HELLO={"bunny":"a cute little rabbit, tiny soft squeaks and nose sniffing","kitty":"a cute kitten, one soft short meow","bear":"a friendly baby bear cub, soft low hum","penguin":"a baby penguin, soft friendly chirping honk","frog":"a small friendly frog, two soft ribbits","fox":"a friendly baby fox, soft little yips","lion":"a friendly lion cub, soft little mew growl","zebra":"a friendly baby zebra, soft short whinny bark","ostrich":"a friendly baby ostrich, soft low chirps","horse":"a friendly horse, soft nicker","tiger":"a friendly tiger cub, soft chuffing","beaver":"a friendly baby beaver, soft little whining hum","raccoonkid":"a friendly baby raccoon, soft chittering","elephant":"a friendly baby elephant, soft little trumpet toot","hippo":"a friendly baby hippo, soft low grunting hum","rhino":"a friendly baby rhino, soft squeaky hum","mouse":"a tiny mouse, two soft little squeaks","turtle":"a small turtle, soft slow breath and a tiny water bubble","shark":"soft friendly underwater bubbles rising","mole":"a small mole, soft little squeak and digging in soft earth","bee":"a small friendly bee, soft low buzz passing by","parrot":"a friendly parrot, soft happy whistle","koala":"a friendly baby koala, soft little squeak","panda":"a friendly baby panda, soft little bleat","deer":"a friendly fawn, soft little bleat","redpanda":"a friendly red panda, soft twittering","moose":"a friendly baby moose, soft low moo hum","kangaroo":"a friendly baby kangaroo, soft clucking","giraffe":"a friendly baby giraffe, soft low hum","capybara":"a friendly capybara, soft purring clicks","creatures":"a magical little creature, soft sparkling chime and a friendly coo","robots":"a friendly small toy robot, two soft rounded beeps saying hello"}
SFX={**{"hello_"+k:(2.5,S+v+C) for k,v in HELLO.items()},
"jump_one":(1.5,S+"one soft cartoon hop, light springy bounce and a soft landing on grass"+C),
"spin":(2,S+"one soft airy whoosh, light fabric twirl"+C),
"dino_step":(1.5,S+"one soft heavy padded footstep on earth, low muffled thump"+C),
"dino_fly":(4.5,S+"slow soft wing flaps, large gentle leathery wings in the air, steady"+C),
"sea_jump":(2.5,S+"a soft splash as something jumps out of water and dives back in, with bubbles"+C),
"sea_run":(4.5,S+"soft underwater swimming swishes, steady, calm, small bubbles"+C),
"sea_wave":(2.5,S+"soft friendly whale like coo under water with small bubbles"+C)}
def run(a):
    n,sec,p,s=a; mu=n in MUSIC
    r=subprocess.run([MLX+"/.venv/bin/python","scripts/sa3_mlx.py","--dit","medium" if mu else "sm-sfx","--decoder","same-l" if mu else "same-s","--seconds",str(sec),"--seed",str(s),"--prompt",p,"--out",f"{RAW}/{n}_{s}.wav"],cwd=MLX,capture_output=True,text=True,stdin=subprocess.DEVNULL)
    return None if r.returncode==0 else f"FAILED {n}_{s} {r.stderr[-300:]}"
mus=[(n,40,M+p+E,s) for n,p in MUSIC.items() for s in (1,2,3)]; sfx=[(n,sec,p,s) for n,(sec,p) in SFX.items() for s in (1,2,3)]
if __name__=="__main__":
    with ThreadPoolExecutor(1) as a, ThreadPoolExecutor(3) as b:
        out=list(a.map(run,mus)) if False else None
        fm=[a.submit(run,j) for j in mus]; fs=[b.submit(run,j) for j in sfx]
        bad=[f.result() for f in fm+fs if f.result()]
    print(len(mus)+len(sfx),"takes,",len(bad),"failed"); print("\n".join(bad[:5]))
