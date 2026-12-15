![Disc Golf for GTA VI](Images/banner.jpeg)

# Disc Golf for GTA VI

A single-player disc golf mod for GTA VI, made with the VISE script extender.

Play a 9-hole course (Lost Disc Ridge, par 29). Buy a disc bag with seven discs on your phone, and throw for real
baskets with chains. You can also build your own courses in the game.

Version 0.1.0. Made for GTA VI build 1.0.2.1 and VISE 0.6.0.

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
- **Disc art:** discs don't have their own art yet. I'm still working on a way to bring custom textures into the game.
- **Short throws:** throws under about 80 ft use the game's own disc flight, so flight numbers only change longer throws.
- **Glide:** discs show a glide number, but it doesn't change the flight yet.
- **Basket collision:** the basket has no solid body, so a disc can pass through the pole or cage instead of bouncing off.
- **Tee pads:** some tee pads show small broken chunks along the edge.
- **Trees and walls:** throws that hit trees or walls haven't been fully tested.

## What you need

- GTA VI, build 1.0.2.1, on PC
- [VISE](https://github.com/letilav0/VISE) 0.6.0, installed (this guide calls its folder `Vodka`)
- To build the basket once: [Python 3](https://www.python.org/downloads/) and
  [vicerpf](https://github.com/0x000NULL/vicerpf) (`vicerpf.exe`)

## Install

1. Download `discgolf-v0.1.0.zip` from the Releases page.
2. Unzip it into your `Vodka` folder, so `scripts`, `plugins` and `discgolf-basket` land next to the ones already
   there. Say yes if it asks to merge folders.
3. Build the basket (once): put `vicerpf.exe` in `Vodka\discgolf-basket`, then double-click `make-basket.bat`
   there. It reads the shop skateboard rack from your own game, reshapes it into a disc golf basket, and writes
   `Vodka\mods\stream\discgolf\mint_skateboards_dsp_01a.zdr`. If it can't find your game folder (the one with
   `levels.rpf`), it asks for it.
4. Start the game with VISE.

The basket file isn't included because it's made from the game's own files. Building it from your own copy keeps
the download free of game content. While the basket file is in place, the shop skateboard racks in the game
look like baskets too.

## Playing

- Open the **Disc Golf** app on your phone. Buy the **Disc Golf Bag** in the Shop for $500 from your bank (not
  cash), and wear it from the app.
- On the **Scorecard** page, choose **Start my round**. The current hole's basket is marked, and the **Map** page
  shows where you are and the next tee.
- A throw counts when the disc leaves your hand. It's in when it goes through the chains or lands in the tray.
  Pick the disc out of the basket to move on to the next hole.
- In the water: 1 penalty stroke, and your disc is put back on land near where it went in.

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

- The disc's label can't show custom art yet. Each disc has its own colour instead.
- The basket has no collision: the disc only counts as in through the chains or the tray.
- Throws into trees and walls haven't been tested much.
- Everything the mod does is written to `Vodka\vise.log`, on lines that start with `Disc golf:`. Please include
  those lines when you report a problem.

## Roadmap

- Getting the different discs in game
- Being able to buy new discs from stores
- Creating more courses
- A course creator so other people can create courses
- Disc flight mechanics tweaked to make the flight more realistic
- Forehand throws
- Basket textures

## For developers

- `scripts\discgolf_course.luau`: the main script (VISE won't load a script over 262,144 bytes, so parts live in
  `scripts\lib`).
- `source\discgolf-spawner`: the VISE plugin that places the baskets and tee pads. Build it with Visual Studio 2022
  in an x64 Native Tools prompt:
  `cmake -S source\discgolf-spawner -B build -G "Visual Studio 17 2022" -A x64` then
  `cmake --build build --config Release`, and copy `build\Release\discgolf-spawner.asi` to `Vodka\plugins`.
- `discgolf-basket\discgolf_basket_v5.py`: the basket builder (Python standard library only).

## Credits

- VISE by letilav0 and contributors. The plugin's `third_party\vise` headers are VISE's, under the MIT License
  (`LICENSE-VISE.txt`).
- The basket builder's file reading and writing comes from
  [vise-skate](https://github.com/xdyujx/vise-skate) by xdyujx, MIT License (`LICENSE-vise-skate.txt`).
- Disc art, app pictures and app icon made by the mod's author (some with Google Gemini). Course design by the mod's author.

## License

MIT License: see `LICENSE`. The VISE headers and the vise-skate code keep their own MIT notices.
