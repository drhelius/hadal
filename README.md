<p align="center">
  <img src="images/title.png" width="640" alt="HADAL title screen: a diver shines a torch on the open eye of a huge creature">
</p>

<h3 align="center">A deep sea diving demo for the Atari Lynx</h3>

<p align="center">
  <a href="https://www.drhelius.com/hadal/"><b>Play in the browser</b></a>
  &nbsp;·&nbsp;
  <a href="https://www.drhelius.com/hadal/hadal_v1.lnx"><b>Download the ROM</b></a>
</p>

Dive from a sunlit reef to the bottom of a trench more than 7,000 metres down. The ocean is one continuous map the size of 2,000 screens, with 32 relics to find. In the deepest zones, your torch is often the only light.

<p align="center">
  <img src="images/shelf.png" width="32%" alt="Diver and buoy near the surface">
  <img src="images/manta.png" width="32%" alt="Manta ray in the kelp forest">
  <img src="images/galleon.png" width="32%" alt="Whale above the masts of a galleon">
  <img src="images/liner.png" width="32%" alt="Funnel of a sunken liner">
  <img src="images/shark.png" width="32%" alt="Shark attacking the diver">
  <img src="images/station.png" width="32%" alt="Torch light on an abandoned station">
  <img src="images/chimney.png" width="32%" alt="Volcanic chimney in the vent field">
  <img src="images/squid.png" width="32%" alt="Squid among glowing crystals">
  <img src="images/bones.png" width="32%" alt="Whale bones lit by the torch">
</p>

## Controls

| Button | Action |
|---|---|
| D-pad | Swim |
| A | Start the dive, fire the harpoon |
| B | Turn the torch on or off |

## Under the hood

- **Real-time light.** Rays are traced against the rock, so the beam stops where the rock does, and creatures cast shadows. The beam is drawn into a hidden buffer with stretched and tilted sprites, then combined with the scene by an XOR.
- **Two palettes in one.** The underwater art uses eight colours. The 16 hardware colours hold them twice, unlit and lit, so the XOR flips one bit to light a pixel.
- **Streaming world.** The 8192x4096 pixel map uses about 1,700 tiles. Only 82 fit in memory, and the rest are read from the cartridge as you swim.
- **More than 16 colours.** The water is painted in 13 bands by changing the palette while the screen is drawn.
- **Memory.** The light buffer extends into the RAM under the hardware registers and the boot ROM, and variables overwrite the start-up code.

## Building

You need [cc65](https://cc65.github.io/), GNU Make and Python 3.12 or later.

```sh
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
make PYTHON=.venv/bin/python
```

This generates the world, assembles the music and the game, and writes `hadal.lnx`. If `ca65` and `ld65` are not in your `PATH`, set `CA65` and `LD65` to their locations.

| Directory | Contents |
|---|---|
| `src` | 65SC02 assembly source |
| `assets` | Sprites, scenery, title art and palettes |
| `tools` | World generator, music compiler and ROM builder |

Run the ROM with [Gearlynx](https://github.com/drhelius/Gearlynx) or another Atari Lynx emulator.

## Credits

HADAL is 100% AI generated, including the code, the art and the music. [DrHelius](https://github.com/drhelius) directed the project.

`tools/boot.bin` is the Lynx boot loader by Karri Kaksonen from [cc65](https://github.com/cc65/cc65), used under the [zlib license](https://github.com/cc65/cc65/blob/master/LICENSE).

## License

The code is licensed under the [GNU General Public License v3.0](LICENSE). The art and the music are licensed under [CC BY-NC-SA 4.0](assets/LICENSE).
