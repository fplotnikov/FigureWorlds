# Figure Worlds 1.0

The second toy after Figure Shelf. His Figure Shelf animal walks around a small 3D village
with a friend animal. Everything is open from the start: no missions, no locks, no scores,
no text to read, nothing can go wrong.

Design doc: https://claude.ai/artifact/NAFhLifw7Bw6omjye7hXfU

## What's in the Cozy Village

| Place | Things to do |
|---|---|
| Square | Fountain (tap: big splash), 4 street lamps (tap: on/off), 2 benches (sit), bell (ding) |
| 3 houses | Doors open and close. Inside: bed to bounce on, lamp, toy box that pops out 3 balls |
| Playground | Swing, slide (climbs up, slides down), merry-go-round |
| Toys | 5 big balls to kick, 12 blocks in two towers, 6 flower pots, 9 small balls: carry and throw |
| Mailbox | Flag up/down |

## The map

The map button (top left) opens eight big picture buttons: the Cozy Village 🏡, Forest Pond 🦆,
Snowy Hill ⛄, Robot Workshop 🤖, Night Carnival 🎠, Dino Valley 🌋, Sunny Beach 🏖️ and Quiet Moon 🚀. Tap one to go there; tap outside to close. All of them are open from the start. Each
place remembers where its toys were left, and the app opens in the last place he visited.

## Forest Pond

| Thing | What happens |
|---|---|
| Stepping stones | Hop across the pond to the other side |
| Boat | Sit in, one full loop round the pond, back to the jetty |
| Ducks, frogs | Tap from anywhere: a duck quacks and hops, a frog jumps to a free lily pad (never one next to a duck) |
| Campfire | On/off. The flames flicker and the light glows; the animal stops at the stones, facing the fire. Two logs to sit on |
| Giant mushrooms | Bounce on top, like the beds |
| Also | Tree swing, picnic with apples, pinecones to carry, two balls, fish that jump, butterflies |

## Snowy Hill

| Thing | What happens |
|---|---|
| Hill | Climb the icy steps, sled down the front |
| Ice pond | Skate a big circle, then spin |
| Snowman | Tap: waves, and the hat changes (4 hats) |
| Igloo | A snow-block tunnel with a dark doorway at the front. Walk in through it; the dome and tunnel hide while inside. Tapping the igloo from behind walks round to the door. Lantern inside |
| Snowballs | 8 to carry and throw; 2 big ones grow as they roll |
| Also | 2 benches, 2 street lamps, gently falling snow |

The camera comes in closer (or looks down from higher up) when a tree, lamp post or the igloo
would hide the animal, and it never goes outside the fence.

## Robot Workshop

| Thing | What happens |
|---|---|
| Conveyor belt | Green button: on/off. Crates on the belt ride along and tip into the blue bin |
| Crane | Red button: the magnet lowers, picks up a metal crate from the yellow pad, swings round and drops it in the green bin |
| Marble run | Purple button: a marble goes up the lift and zig-zags down three ramps (click at each turn, ding at the end) |
| Robot | Tap: waves (and the animal waves back), dances, or looks around with a light show. Chest lights change colour |
| Gear wall | Tap: four gears turn together, each the right way round |
| Big buttons | Red, yellow, blue: each lights its own lamp |
| Also | A ramp to kick balls up, wooden and metal crates to carry, workbenches with tools |

## Night Carnival

| Thing | What happens |
|---|---|
| Carousel | Climb on a horse; it turns and the horses go up and down. Lights twinkle |
| Ferris wheel | Sit in a gondola, one full turn, back at the bottom |
| Light board | Pink: string lights chase in colours. Yellow: the star signs at the gate light up. Blue: three gentle bursts of fireworks |
| Duck tub | Ducks swim round; tap one and it quacks and hops |
| Popcorn cart | Tap: the popcorn pops |
| Also | Striped tents, lamps that start lit, balls to kick, stars and a moon in the sky |

## Dino Valley

| Thing | What happens |
|---|---|
| Caves | Three open caves to walk into. No doors. Inside, the roof fades away and glowing crystals light a sandy floor |
| Triceratops | A friendly Triceratops wanders slowly round the valley and steps out of the way |
| Volcano | Far away behind the fence, with a warm orange glow and a slow, soft smoke plume. Scenery only: it never erupts |
| Also | Rocky ground, boulders, palm trees, ferns and bushes; boulders and palms block the way like trees elsewhere |

All of it is built from simple shapes in code (`World/Village+Prehistoric.swift`), so the place adds almost nothing to the app size.

## Sunny Beach

| Thing | What happens |
|---|---|
| Sea | Walk in down the sloping sand. Under water the animals swim or sink softly to the floor; nobody can drown or get stuck. Sea species swim above the floor |
| Reef | Clams that open, bubbles, five schools of fish, corals, seaweed and a rock arch |
| Sailboat | Sail anywhere on the sea; a tap on the land brings everyone back to the shore |
| Beach | Sandcastle that grows with each tap, crabs that hop, loungers, swings, shells and beach balls |

The beach and the Moon are the only places where the ground is not flat (`Village.floorY(at:)`). All of it is code (`World/Village+Beach.swift`).

## Quiet Moon

| Thing | What happens |
|---|---|
| Rocket | Climb in (tap it or its pad): it rises slowly, waits up high, and comes back down to its pad. A tap on the way brings it down gently |
| Big crater | A round mat in the middle: three slow, high bounces |
| Small craters | Walk over the rim and in; one has moon rocks to carry and throw |
| Moon base | A white dome to walk into: a desk where each tap lights a lamp and plays the next note of a small tune, a bed, a lamp |
| Buggy | Drive it, with up to three friends. It tilts over the crater rims |
| Dish | Turns to the sky and plays a few notes, and the Earth answers |
| Singing stones | Six stones, one note each |
| Swing, benches, three planet balls | As in the other places |

Everything is slower and lighter here: jumps go high and come down softly, with their own quiet sound (`tools/make_moon_sounds.py`). The Earth and stars are in the sky, and the other sky buttons work too. The code is `World/Village+Moon.swift`.

## Rides

Tap a vehicle to climb on, tap the ground to drive there, tap his own animal to climb off. Friends come along if there
are seats, and the others follow on foot. A little car (Cozy Village), a train with wagons (Night Carnival), a big dinosaur to ride
(Dino Valley), the sailboat (Sunny Beach) and the moon buggy (Quiet Moon). They stay where he left them; Tidy up sends them home and the round arrow
undoes that. Code: `World/Mounts.swift` (the shapes and seats) and `World/Riding.swift` (driving).

## Sky and weather

The cloud and sun button (next to the map) has six pictures: sunny day, sunset, night with stars, rain with puddles,
snow and a rainbow. Each place remembers its own. The change is a slow 3 s fade. Rain is quiet, with no thunder and no
lightning; puddles splash when walked through, and snow slowly whitens the ground. Code: `World/WorldSky.swift`.
`tools/make_weather_sounds.py` makes the quiet rain and sea loops (`amb_rain.m4a`, `amb_beach.m4a`).

## Friends

The animal button's row has a plus: up to four friends. Each has its own look, and the waving hand says goodbye to the
chosen one (one always stays). They follow, copy his dances and moves, use the swings and loungers, and make room when
he wants the swing. Code: `World/Friends.swift`.

## Musical garden

In the Cozy Village: flowers and stones that glow and play one soft note when stepped on, by him or a friend. The notes are a
pentatonic scale, so any order sounds nice. Code: `World/Village+Garden.swift`; the notes are made in `WorldSounds.swift`.

## How to play

- **Tap the ground** to walk there. Tap far away and the animal walks a bit faster.
- **Tap a thing** to walk over and use it. Big balls get kicked. Blocks, pots and small balls are
  picked up and carried over the head. **Tap the animal (or what it carries)** to throw it.
- **Tap the friend** to wave at each other. The friend follows, wanders nearby and sometimes copies dances.
- **Drag with one finger** to turn the camera, **pinch** to zoom. The camera button puts it back
  behind the animal. While walking the camera slowly comes back behind on its own (not right after he turned it,
  after a sharp turn, or during the sled, skating, boat, stones or frogs).
- **Animal button** (bottom left): the Figure Shelf chooser, for his animal or the friend (🤝).
  Accessories are the same 48 as in Figure Shelf (hats, glasses, masks, neck), including the 17 added in
  Nov 2026 (Santa, sun hat, unicorn, bunny ears, builder; googly, visor, pixel, cat-eye; beard, whiskers,
  piggy; tie, pearls, bell, fairy wings, backpack). `Shared/FigureBuilder.swift` is a straight copy of Figure Shelf's.
  30 animals: the first six, the 12 from the second batch, Shark, Mole, Bee, Parrot, Koala and
  Panda (Nov 2026), and Deer, Red Panda, Moose, Kangaroo, Giraffe and Capybara (Nov 22, 2026;
  screenshots in `screenshots-new-animals-4/`).
  The chooser also has all of Fedir's creatures, robots and animatronics (18 of each, Nov 22, 2026),
  the same as Figure Shelf: the first ten of each were copied in alongside the new ones. That is
  their `.usdz`, `_clips.json`, `_skin_*.jpg` and `_thumb.png` files, the robots' `_vehicle.usdz`
  and the vehicle and servo sounds. Resources are now about 307 MB. The 22 dinosaurs are in too
  (Nov 27, 2026, about 63 MB, 24 in all): the 12 earlier ones, Kentrosaurus and Microraptor, plus Styracosaurus, Iguanodon, Carnotaurus,
  Therizinosaurus, Gallimimus and Dilophosaurus, and the sea species Mosasaur, Elasmosaurus,
  Ichthyosaur and Megalodon. They reuse Figure Shelf's models, rigs and clips; no Meshy credits.
  - **Sea species on land:** they glide just above the ground, playing their swim loop.
  - **Water sounds:** soft glides and water drops (`sfx_sea_*`) instead of footsteps and rawrs.
  - **At the Forest Pond:** when the player's figure is a sea species, the pond stops blocking the
    way (`Village.letSwimmerIn`), so tapping the water sends it swimming in. Tapping the land
    brings it back.
  - **No new limits:** nothing is gated and every tap still goes somewhere.
  - **Screenshots:** `screenshots-prehistoric/` (not committed). Fedir's second set of
  creatures (Pleatbill, Coilusk, Siftrunk, Spindlecrab, Ripplemantis, Tuftwhale, Knotcko and
  Cupspinner, Nov 22, 2026) was added the same way: its `.usdz`, `_clips.json`, `_skin_*.jpg` and
  `_thumb.png` files are in `Resources/`. Screenshots are in `screenshots-creatures-2/`.
  Fedir's second set of robots (Locomotive, Submarine, Tractor, City Bus, Forklift, Cable Car,
  Lunar Rover and Airship) is in too: the robot and `_vehicle.usdz` files, plus the new engine
  sounds in `Resources/Sounds/` (`sfx_run_train` … `sfx_run_airship`). `Shared/FigureRig.swift`
  and `Shared/RealFigure.swift` know the eight new vehicle kinds. Screenshots are in
  `screenshots-robots-2/`.
  Fedir's second set of animatronics is in too: Elephant, Pangolin, Ostrich, Lobster, Chameleon,
  Walrus, Kangaroo and Sloth. Their files are `showelephant`, `pangolin`, `skateostrich`,
  `lobster`, `chameleon`, `walrus`, `showkangaroo` and `sloth` in `Resources/`. Screenshots are in
  `screenshots-animatronics-2/`. Animals without an emoji show their little picture on the button.
  When Figure Shelf gets new animals, copy their `.usdz`, `_clips.json`, `_skin_*.jpg` and `_thumb.png`
  into `Resources/` and add them to `Shared/Model.swift` and `Shared/RealFigure.swift`.
  **Patterns** (Nov 2026): the Colors tab has a second row for the toy animals (Plain, Dots, Stripes,
  Checks, Stars, Hearts), on any color, for his animal and the friend (now all 30 animals). `Shared/PatternPainter.swift`
  is a copy of Figure Shelf's; it uses each animal's `<animal>_pos.png` and the `posBox` in
  `_clips.json` (baked by Figure Shelf's `models/bake_position_map.py`, see its README). For new
  animals, copy their `_pos.png` too. Screenshots: `screenshots-patterns/`.
- **Moves button**: dance, jump, run, spin, wave, again.
- **Sparkles button**: tidy up. Every toy floats back home. The round arrow undoes it.
- **Speaker** (top right): sounds on/off. Sounds are on by default.
- **Small "i"** (next to the speaker): for parents. Hold it for 3 seconds for the version, the privacy policy and support;
  a short tap only shows "Hold for parents".
- Everything stays where he left it, also after closing the app.

## Dance music

Each place has its own little dance tune (4 s, the length of the dance, so **Again** repeats it in time;
the village and Dino Valley tunes are 16 s loops that carry on while the dance repeats):

| Place | Tune |
|---|---|
| Cozy Village | ukulele and marimba folk tune with a warm bass (Stable Audio 3) |
| Forest Pond | wooden flute, acoustic guitar and harp |
| Snowy Hill | music box and celesta with soft sleigh bells |
| Robot Workshop | soft synth and xylophone with a ticking wood block |
| Night Carnival | soft accordion and glockenspiel with twinkling bells |
| Dino Valley | Figure Shelf's dinosaur dance tune, tuba, marimba and hand drums (Stable Audio 3; `sfx_dance_prehistoric.m4a`, a copy of `sfx_dance_dino.m4a`) |

All six are 16 s loops made with Stable Audio 3, quiet like the other sounds, and only play when the dance is tapped (the friend copying the dance plays it too). The
speaker button turns them off with everything else. `tools/make_dance_music.py` makes the old
synthesised tunes and overwrites these files: restore them with git after running it.
Copies to listen to on the Mac: `dance-music/`.

## Background sounds and Stable Audio 3

Forest Pond (`amb_pond.m4a`, birds and water) and Dino Valley (`amb_prehistoric.m4a`, breeze and leaves)
have a very quiet 20 s loop that fades in over 2.5 s when he is there, also when the app opens there.
These, the rain and the Sunny Beach sea are the only sounds that start without a tap. The speaker button and the silent switch stop them.
`World/WorldSounds.swift` plays them, and the splash and duck files (`world_splash`, `world_quack`).

These, all dance tunes, and the moves were made
on the Mac with Stable Audio 3 (Stability AI Community License: free under $1M a year revenue, commercial
use needs registration at https://stability.ai/community-license). Scripts: `tools/stable-audio/`; these are
copies for reference; run them from `audio-samples/tools/` next to this repo, where the model and takes are.

### Spoken names

Picking a figure says its name in a calm voice (`name_<rawValue>.m4a`, 108 files, peaks at -13 dBFS or lower;
`SoundBoard.sayName`). Tapping the same figure again repeats it. The speaker button, the silent switch and
the small wave button next to the tick in the figure chooser turn it off, and it stays quiet while
VoiceOver is on. The voice is "Heart" (`af_heart`) from Kokoro-82M (Apache 2.0), run on the Mac:
`models/names/generate_heart.py` in the FigureShelf repo. Some dinosaur names have a hand-written pronunciation there.
A new figure needs its own `name_<rawValue>.m4a`; without it, no name is said.
Waving says "Hi!" in the same voice (`sfx_hello_hi`), or plays a soft chime (`sfx_hello_chime`) when spoken names are off.

In the Simulator, sounds go to the Mac's current sound output (System Settings > Sound > Output);
if that is a pair of headphones, the Simulator plays there.

## Files

- `FigureWorlds.swiftpm/World/`: the new code (village, walking, camera, taps, sounds, buttons).
- `FigureWorlds.swiftpm/Shared/`: copies of the Figure Shelf files (animals, looks, chooser, sounds),
  with small additions marked "Figure Worlds" (walking loop in FigureRig/RealFigure, a storage key
  for ShelfState). If Figure Shelf changes, copy the files again and redo those small additions.
- `FigureWorlds.swiftpm/Assets.xcassets/`: the app icon (a clay-style bunny in a party hat on a tiny round world, made
  with Figma's image generator). A copy is in `icon/AppIcon-1024.png`; the earlier in-game icon is `icon/AppIcon-1024-old.png`.
- `FigureWorlds.swiftpm/Resources/`: the 30 animals from Figure Shelf (models, clips, color textures, pattern position maps, chooser pictures)
  and the action sounds.

## App Store release (1.1.1)

- Live: 1.1 (2), https://apps.apple.com/app/id6842160174. Next: version 1.1.1, build 3, from `FigureWorlds-Xcode/`.
- Only change since 1.1: the parents' "i" button, with the privacy policy and support links.
- Texts: `appstore/listing.md`, `whats-new-1.1.1.txt`, `review-notes-1.1.1.txt`. The 1.1 pictures stay. Screenshots: `appstore/screenshots/1.1/`.

## App Store release (1.0)

- Branch `release-1.0`. Version 1.0, build 1, bundle ID `app.figureshelf.FigureWorlds`, team B6LBNVRNQ4,
  category Entertainment, iPhone and iPad.
- `FigureWorlds-Xcode/` is an ordinary Xcode project made with [xcodegen](https://github.com/yonaskolb/XcodeGen)
  from `project.yml`. It uses the code and resources in `FigureWorlds.swiftpm` directly. Use it for archives,
  because the app playground stamps an SDK that App Store Connect refuses. If you add a file, run
  `xcodegen generate` in that folder.
- Archive: open `FigureWorlds-Xcode/FigureWorlds.xcodeproj`, choose Any iOS Device, Product > Archive, then
  Distribute App > App Store Connect in the Organizer. The archive and .ipa from the 1.0 prep are in
  `appstore/build/` (not in git).
- App Store screenshots: `appstore/screenshots/iphone-6.3` (iPhone with Dynamic Island, medium display,
  1206×2622; this is the size App Store Connect asks for), `appstore/screenshots/iphone` (6.9", 1320×2868)
  and `appstore/screenshots/ipad` (13", 2064×2752).
- No tracking and no data collected (`Resources/PrivacyInfo.xcprivacy`). `ITSAppUsesNonExemptEncryption` is NO.
  The privacy and support pages are https://fplotnikov.github.io/figureshelf-web/figureworlds/privacy.html and
  …/support.html. In the app, both open from the parents' page: hold the small "i" button (top right, next to the
  speaker) for 3 seconds. Version 1.1 and earlier did not show this button.

## How to run it

Open `FigureWorlds.swiftpm` in Xcode 16 or newer, pick your iPhone or iPad and press Run.
Team B6LBNVRNQ4 is already set. Bundle ID: `app.figureshelf.FigureWorlds`.
