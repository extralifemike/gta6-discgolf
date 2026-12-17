![Disc Golf for GTA VI](Images/banner.jpeg)

# Disc Golf for GTA VI

A single-player disc golf mod for GTA VI, made with the VISE script extender.

Play a 9-hole course (Lost Disc Ridge, par 29). Buy a disc bag with seven discs on your phone, and throw for real
baskets with chains. You can also build your own courses in the game.

Version 0.2.0. Made for GTA VI build 1.0.2.1, VISE 0.7.1 and gta6-texture-swap 0.7.2.

## Screenshots

![Disc golf in GTA VI](Images/shot1.jpeg)
![Disc golf in GTA VI](Images/shot2.jpeg)
![Disc golf in GTA VI](Images/shot3.jpeg)
![Disc golf in GTA VI](Images/shot4.jpeg)
![Disc golf in GTA VI](Images/shot5.jpeg)
![Disc golf in GTA VI](Images/shot6.jpeg)
![Disc golf in GTA VI](Images/shot7.jpeg)
![Disc golf in GTA VI](Images/shot8.jpeg)

## Known issues

- **Pick up your last throw first:** if you throw your next disc before picking up the one in the basket, the disc stays stuck there and the next tee pad isn't marked.
- **Cut-off text:** some words get cut off in the phone app.
- **Basket colours:** baskets only show their colours when you're very close.
- **Short throws:** throws under about 80 ft use the game's own disc flight, so flight numbers only change longer throws.
- **Basket collision:** the basket has no solid body, so a disc can pass through the pole or cage instead of bouncing off.
- **Tee pads:** some tee pads show small broken chunks along the edge.
- **Trees and walls:** throws that hit trees or walls haven't been fully tested.
- **Other mods that change am_sport.ztyp:** the discs are added to a copy of the game's `am_sport.ztyp` in
  `Vodka\mods\stream`. Another mod that replaces the same file can stop the discs from showing (or the other way
  round). `make-discs.bat` adds the discs to a copy that's already there if it has no discs in it yet.

## What you need

- GTA VI, build 1.0.2.1, on PC
- [VISE](https://github.com/letilav0/VISE) 0.7.1, installed (this guide calls its folder `Vodka`)
- [gta6-texture-swap](https://github.com/extralifemike/gta6-texture-swap) 0.7.2, installed as its README says:
  `texswap.asi` in `Vodka\plugins`, and its tool in `texswap-tool` next to your `game` and `Vodka` folders. The discs'
  logos are loaded by it.
- To build the basket and the discs once: [Python 3](https://www.python.org/downloads/) with numpy and Pillow
  (`py -m pip install numpy pillow`), and [vicerpf](https://github.com/0x000NULL/vicerpf) (`vicerpf.exe`)

## Install

1. Download `discgolf-v0.2.0.zip` from the Releases page.
2. Unzip it into your `Vodka` folder, so `scripts`, `plugins`, `discgolf-basket` and `discgolf-discs` land next to
   the ones already there. Say yes if it asks to merge folders or replace files.
3. Build the basket (once): put `vicerpf.exe` in `Vodka\discgolf-basket`, then double-click `make-basket.bat`
   there. It reads the shop skateboard rack from your own game, reshapes it into a disc golf basket, and writes
   `Vodka\mods\stream\discgolf\mint_skateboards_dsp_01a.zdr`. If it can't find your game folder (the one with
   `levels.rpf`), it asks for it.
4. Build the discs (once, with the game closed): double-click `make-discs.bat` in `Vodka\discgolf-discs`. It reads
   the game's Wheee Disc from your own game and makes 7 copies of it, each with its own logo from
   `discgolf-discs\art`. It writes `Vodka\mods\stream\addon\dg_disc_*.zft`, `Vodka\mods\stream\am_sport.ztyp` and
   `Vodka\plugins\texswap\dg_disc_*.dgtex`. Files it replaces are copied to `discgolf-discs\backup` first. The
   first run lists the game's `levels.rpf` once, which takes a minute or two. It uses the texture tool in
   `texswap-tool` and the `vicerpf.exe` there.
5. Start the game with VISE.

The basket and disc files aren't included because they're made from the game's own files. Building them from your
own copy keeps the download free of game content. While the basket file is in place, the shop skateboard racks in the game
look like baskets too.

## Playing

- Open the **Disc Golf** app on your phone. Buy the **Disc Golf Bag** in the Shop for $500 from your bank (not
  cash), and wear it from the app.
- On the **Scorecard** page, choose **Start my round**. The current hole's basket is marked, and the **Map** page
  shows where you are and the next tee.
- A throw counts when the disc leaves your hand. It's in when it goes through the chains or lands in the tray.
  Pick the disc out of the basket to move on to the next hole.
- In the water: 1 penalty stroke, and your disc is put back on land near where it went in.
- On long throws the camera follows the disc, and gives the view back when it lands.

### Keys (keyboard / controller)

| Keyboard | Controller | What it does |
|---|---|---|
| D-pad left or Left arrow | D-pad left | Set the bag down and open it; pick a disc (Up/Down, Enter takes, Backspace closes) |
| F7 | LB + A | Next disc |
| F11 | LB + X | Bring back your last disc, or give you one |
| Home | LB + B | Go to where you last had a disc |
| F12 | LB + Y | Start a new round from hole 1 |
| F8 (phone out) | | Open or close the Disc Golf app |

**Putting:** with the putter, within 66 ft of a basket, aim at it (right mouse / LT). A white ring sits on the
chains. Hold throw (left mouse / RT) and a pink ring closes in. Let go when it meets the white ring.

### Building your own course

| Keyboard | Controller | What it does |
|---|---|---|
| End | LB + D-pad up | Tee here |
| F6 | LB + D-pad down | Basket here |
| PgDn | LB + D-pad right | Next hole (makes a new one after the last) |
| PgUp | LB + D-pad left | Previous hole |
| F1 | LB + right stick click | Top-down course editor |
| Delete twice | LB + Back twice | Delete the hole you're on |

## Discs

| Disc | Type | Speed / Glide / Turn / Fade |
|---|---|---|
| Pocket Change | Putter | 2 / 3 / 0 / 1 |
| Sunset Turn | Midrange, understable | 5 / 5 / -2 / 0 |
| Ocean Drive | Midrange, straight | 5 / 5 / -1 / 1 |
| Undertow | Midrange, overstable | 5 / 4 / 0 / 3 |
| Night Glide | Driver, understable | 12 / 5 / -3 / 1 |
| Causeway | Driver, straight | 12 / 5 / -1 / 2 |
| Hurricane | Driver, overstable | 12 / 4 / 0 / 4 |

## Known limits

- Each disc shows its own logo in your hand, in the air and on the ground. The body colour comes from the disc's
  tint.
- The basket has no collision: the disc only counts as in through the chains or the tray.
- Throws into trees and walls haven't been tested much.
- Everything the mod does is written to `Vodka\vise.log`, on lines that start with `Disc golf:`. Please include
  those lines when you report a problem.

## Roadmap

- Better baskets
- More discs
- Forehand throws
- Minis for throwing and putting behind
- More streamlined disc retrieval from the bag
- A better bag

## For developers

- `scripts\discgolf_course.luau`: the main script (VISE won't load a script over 262,144 bytes, so parts live in
  `scripts\lib`).
- `scripts\lib\discgolf_flight.luau`: the flight of long throws (over 25 m), worked out from published disc
  aerodynamics: lift, drag and pitching moment on a spinning disc (Hummel 2003; Kamaruddin, Potts and Crowther
  2017), with turn and fade from gyroscopic precession. Speed, glide, turn and fade all change the flight.
- `scripts\discgolf_held_art.luau`: shows each disc's own model (with its logo) in your hand and in the air, picked
  by the disc's tint.
- `scripts\discgolf_flightcam.luau`: the follow camera for long throws, and the flight disc's spin. VISE runs every
  script in `scripts` in name order, so it runs right after the main script each frame.
- `discgolf-discs\make_discs.py`: the disc builder. It uses gta6-texture-swap's `dgtex.py` to copy the game's
  disc (`prop_am_flying_disc_01a`) and give each copy a new logo texture and a flat bump map under it.
- `source\discgolf-spawner`: the VISE plugin that places the baskets and tee pads. Build it with Visual Studio 2026
  in an x64 Native Tools prompt:
  `cmake -S source\discgolf-spawner -B build -G "Visual Studio 18 2026" -A x64` then
  `cmake --build build --config Release`, and copy `build\Release\discgolf-spawner.asi` to `Vodka\plugins`.
- `discgolf-basket\discgolf_basket_v5.py`: the basket builder (Python standard library only).

## Credits

- VISE by letilav0 and contributors. The plugin's `third_party\vise` headers are VISE's, under the MIT License
  (`LICENSE-VISE.txt`).
- The basket builder's file reading and writing comes from
  [vise-skate](https://github.com/xdyujx/vise-skate) by xdyujx, MIT License (`LICENSE-vise-skate.txt`).
- The disc copies and their logo textures are made with
  [gta6-texture-swap](https://github.com/extralifemike/gta6-texture-swap) (GPL-3.0), which the disc builder runs from
  your own install. Its archetype writer comes from VISE's stream-prop tool (MIT).
- Flight model: Hummel 2003 (Frisbee flight simulation and throw biomechanics, UC Davis), Kamaruddin, Potts and
  Crowther 2017 (Aerodynamic performance of flying discs), and the 2022 Sports Engineering paper on disc golf
  trajectory modelling; FrisPy by tmcclintock as a check of the model.
- Disc art, app pictures and app icon made by the mod's author (some with Google Gemini). Course design by the mod's author.

## License

MIT License: see `LICENSE`. The VISE headers and the vise-skate code keep their own MIT notices.
