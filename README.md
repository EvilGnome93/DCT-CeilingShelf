# DCT-CeilingShelf: ceiling shelves for DataCenter Tycoon

Cable shelves that **hang from the ceiling**, so your cables can cross the room over your racks instead of over the
floor. There are two: a yellow one for **power** and a green one for **network**.

![A yellow power shelf and a green network shelf hanging from the ceiling, with cables going up to them from the floor](images/shelves.jpg)

> Tested in co-op, in the datacenter you move to at level 10. Back up your saves first, and please report problems in
> [Issues](https://github.com/EvilGnome93/DCT-CeilingShelf/issues).

## What it does

- Two new items at the end of the build menu: **Power ceiling shelf** and **Network ceiling shelf**. $200 per piece of
  1 m, from company level 10.
- Both hang at 2.6 m. Pieces join, also around corners, and you can hang the two kinds right next to each other.
- Cables lie neatly next to each other in the shelf.
- Each shelf takes only its own kind of cable. It is full at **6 power** or **8 network** cables.
- While you place one, the build grid is at shelf height, and the shelf hangs where you look.

![Six power cables next to each other in a power shelf](images/cables.jpg)

![Placing a network shelf: the green preview and the build grid hang at shelf height](images/placing.jpg)

## Laying a cable

The game doesn't plan a route over a ceiling shelf by itself, so you show it the way:

1. Take a cable and click a point on the floor below the shelf.
2. Look up and click points in the shelf, one at every corner.
3. Click a point on the floor again where the cable has to come down, and connect it.

Cables can go straight up from the floor, or come from a wall shelf or another ceiling shelf. Within about a second the
mod gives the cable its own place in the shelf.

<img src="images/from-the-floor.jpg" width="300" alt="A bundle of power cables going straight up from the floor into a power shelf">

### From a wall shelf

Hang the ceiling shelf **right above** the wall shelf, and the cable goes straight up from one to the other. If the ceiling
shelf only hangs next to the wall shelf, the cable goes down and over the floor first.

![Power cables going straight up from a wall shelf into the power shelf that hangs right above it](images/from-a-wall-shelf.jpg)

## Requirements

- DataCenter Tycoon (Steam, Windows)
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0
- [DCT ModKit](https://github.com/MajinBarx/DCTModKit) 0.8.0 or newer
- **Co-op: every player needs this mod**, in the same version

## Installing

The easy way: install **Ceiling Shelf** with the [ModRack Launcher](https://github.com/ModworksDCT/DCT-Launcher) (before: DCT Launcher).
It also installs UE4SS and the DCT ModKit, and keeps the mod up to date.

By hand: download `CeilingShelf-v<version>.zip` from [Releases](https://github.com/EvilGnome93/DCT-CeilingShelf/releases) and
unpack it so you get `DataCenter Tycoon\DCTMods\CeilingShelf\mod.json`. Start the game and load a save.

Back up your saves first, as with any mod: `%LOCALAPPDATA%\AITycoon\Saved\SaveGames`.

## Good to know

- Water, cooling, drain, medium and high voltage lines can't go on a ceiling shelf.
- Not under a low ceiling: a shelf needs at least 3.5 m of room above the floor.
- Dragging a corner of a cable that is already in a shelf can put it on the floor. Lay the cable again to get it back up.
- Not tested together with Cable Management, which also changes shelves and cable heights.
- The cables start to be sorted about 10 seconds after a save has loaded.
- Do you also use my [Poster](https://github.com/EvilGnome93/DCT-PosterMod) mod? Update it to 1.0.3 or newer: with older versions the shelves can be missing from the build menu.

## Other mods

- [Second Floor](https://github.com/TheBeepBoop/DCT-Second-Floor) by Gruff: shelves hang under the floor and upstairs.
  Wires stop at the floor above, also for shelves built before the floor.
- [The Office](https://github.com/p0st21/DCT-TheOffice) 0.2.1 by p0st21: its room has a 3 m ceiling, too low for a shelf.
  The Office is supported in version 0.2.1 only. Version 0.2.4 brings a second floor of its own, which does not go
  together with Second Floor, so it is not supported.
- [Area Extension](https://github.com/ModworksDCT/DCT-AreaExtension) by ModworksDCT: not in the yards or in its office.

## Where the shelves come from

The shelf models are the game's own. The game already has hanging cable trays, but they are not in the shop. This mod
puts them there, and fixes what was needed to use them.

## Problems?

The game's log: `DataCenter Tycoon\AITycoon\Binaries\Win64\ue4ss\UE4SS.log`, lines with `[CeilingShelf]`.

## Removing

Delete the `CeilingShelf` folder. My test save also loaded without the mod: the shelves stay, because they are the game's
own. They look different then: the network shelf is grey, and the power shelf hangs at the game's own height of 3.2 m, so
power cables may not line up with it. To be safe, sell the shelves before you remove the mod.

## License

All rights reserved, see [LICENSE](LICENSE). You're free to play with this mod and show it in videos and streams. Want to
use its code, models or pictures, or upload it somewhere else? Just ask me first.
Versions up to and including 1.0.1 were released under the MIT License and stay under it.

This mod only uses the DCT ModKit API; it adds no game assets and changes no game files.
