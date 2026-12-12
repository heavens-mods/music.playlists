# Music Playlists

Play your own music during fights in Project Eclipse. Put tracks into playlist folders, and the mod plays them in shuffle, in order, or on repeat instead of the game's fight music — with an optional animated HUD visualizer.

## Easiest way (Web Mod Builder — Windows, Linux, Android, iPhone)

Open **[https://heavens-mods.github.io/music.playlists/](https://heavens-mods.github.io/music.playlists/)**, drop your `.mp3` / `.m4a` / `.ogg` / `.wav` / `.flac` files into any playlist tab, and click **Build & Download Mod ZIP**. Everything converts locally in your browser — then install the downloaded ZIP in Eclipse via **Mods → Install ZIP → Apply & Restart**.

## Add your music manually

Tracks must be **`.ogg` (Ogg Vorbis)** or **16-bit PCM `.wav`** inside the mod's `assets/audio/` folder. Eclipse does not support `.mp3`, `.m4a`, `.mp4`, or `.flac`, and mod Lua scripts are sandboxed (no filesystem/decoder access), so files need to be converted before launching the game.

| Folder | Plays in |
| --- | --- |
| `assets/audio/fights/` | Regular campaign fights and duels |
| `assets/audio/bosses/` | Campaign bosses |
| `assets/audio/finale/` | The campaign finale |
| `assets/audio/underworld/` | Underworld fights and raids |
| `assets/audio/underworld_bosses/` | Late Underworld bosses |
| `assets/audio/all/` | Any of the above that has no tracks of its own |

A folder that is empty and has no `all` fallback keeps the game's own music.

**Numbered files** are found automatically: `1.ogg`, `2.ogg`, `3.ogg` and so on, up to 64 per folder. Gaps are fine.

**Named files** work too. List them without the extension in `scripts/playlists.lua`:

```lua
return {
    bosses = { "the_duel", "bury_the_light" },
    all = { "my_favourite_song" },
}
```

That reads `assets/audio/bosses/the_duel.ogg` and so on. Names use letters, digits, `_` and `-`.

### Convert and add tracks

- **Linux / macOS** (requires `ffmpeg`):
  ```bash
  tools/add-tracks.sh fights ~/Music/song1.mp3 ~/Music/song2.flac
  tools/add-tracks.sh all ~/Music/*.mp3
  ```
- **Windows** (requires `ffmpeg` in `PATH`):
  ```bat
  tools\add-tracks.bat fights "C:\Music\song1.mp3" "C:\Music\song2.m4a"
  tools\add-tracks.bat all "C:\Music\*.mp3"
  ```
- **Android / iOS:** convert tracks to `.ogg` (Ogg Vorbis) or 16-bit `.wav` using any audio converter app or web converter, rename them to `1.ogg`, `2.ogg`, ..., and drop them into `assets/audio/<playlist>/`.

After adding or renaming files, open **Mods** and choose **Apply & Restart**. Eclipse reads audio when the game loads.

> Updating the mod replaces its folder. Keep a copy of your `assets/audio/` folder and `scripts/playlists.lua` before you update.

## Settings

Open **Options → Mod settings → Music Playlists**.

### Music Playlists

| Setting | What it does |
| --- | --- |
| **Custom fight playlists** | Turns the whole mod on or off. Off gives you the game's music back. |
| **Play order** | **Shuffle** plays every track once before repeating any, **In order** goes 1, 2, 3 and wraps around, **Repeat one track** loops a single track for the fight. |
| **Playlist volume** | 0 to 100 percent, on top of the game's music volume. Changes apply while a track plays. |
| **Fade length** | After a fight your track holds through the result screen, fades out over this many seconds, and the game's music fades back in. 0 cuts instantly. |
| One switch per playlist | Turn a single playlist off to keep the game's music for those fights. |

### Visualizer

| Setting | What it does |
| --- | --- |
| **Music visualizer** | Shows an animated HUD equalizer while a playlist track plays (off by default). Uses a simulated rhythm that scales with playback and fade-out, because Eclipse does not expose live audio FFT/spectrum data to mods. |
| **Style** | **Bars**, **Split**, **Dots**, **Segments**, **Wave**, or **Radial**. |
| **Color** | **Pink**, **Cyan**, **Gold**, **White**, **Red**, or **Violet**. |
| **Position** | **Bottom** or **Top** of the fight HUD. |
| **Size** | **Small**, **Medium**, or **Large**. |
| **Opacity** | `0.2` to `1.0`. |

## Compatibility

- Tutorial fights, map previews and the dojo keep the game's own music.
- The fade, volume slider and HUD visualizer do not touch saves.
- Character mods that ship their own fight music, such as Character Vergil, play at the same time. Set their music option to **Original game music** while you use these playlists.

## Install

Open **Mods → Install ZIP**, select the archive, and choose **Apply & Restart**.
