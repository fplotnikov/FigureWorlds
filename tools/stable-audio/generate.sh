#!/bin/zsh
# Makes candidate takes with Stable Audio 3 on this Mac. Takes go to raw/<name>_<seed>.wav
HERE="${0:A:h}"; RAW="${HERE:h}/raw"
cd "${HERE:h}/model-code/optimized/mlx" || exit 1
gen() { # name dit decoder seconds seeds prompt
  for s in ${=5}; do
    .venv/bin/python scripts/sa3_mlx.py --dit $2 --decoder $3 --seconds $4 --seed $s --prompt "$6" --out "$RAW/$1_$s.wav" >/dev/null 2>"$RAW/$1_$s.log" </dev/null \
      && echo "ok $1_$s" || { echo "FAILED $1_$s"; tail -3 "$RAW/$1_$s.log"; }
  done
}
M="TrackType: Music, VocalType: Instrumental."
gen village medium same-l 40 "1 2 3 4" "$M A cheerful gentle children's folk tune for a sunny town square. Plucked ukulele melody, warm acoustic bass, soft marimba, light finger snaps. Cozy, simple, repetitive, steady, happy, soft dynamics. 120 BPM"
gen dino medium same-l 40 "1 2 3 4" "$M A playful bouncy children's tune for a friendly baby dinosaur dancing. Soft tuba bass, marimba and kalimba melody, light hand drums and shaker. Cute, warm, gentle, simple, repetitive, steady. 120 BPM"
gen pond sm-sfx same-s 30 "1 2 3" "TrackType: SFX, peaceful forest pond ambience, gentle water lapping, soft distant songbirds, calm summer morning, quiet field recording"
gen dinovalley sm-sfx same-s 30 "1 2 3" "TrackType: SFX, calm warm jungle valley ambience, soft breeze in big leaves, gentle distant waterfall, quiet insects, peaceful field recording"
gen splash sm-sfx same-s 2 "1 2 3 4" "TrackType: SFX, a small soft water splash in a pond, gentle plop with little droplets, close, clean"
gen steps sm-sfx same-s 4 "1 2 3 4" "TrackType: SFX, soft light footsteps jogging on grass, steady rhythm, gentle, close, clean"
gen dinocall sm-sfx same-s 3 "1 2 3 4" "TrackType: SFX, a cute friendly baby dinosaur cooing hello, soft warm low hum rising in pitch, gentle cartoon creature"
gen quack sm-sfx same-s 2 "1 2 3 4" "TrackType: SFX, a single soft duck quack, gentle, clean, close, outdoors"
