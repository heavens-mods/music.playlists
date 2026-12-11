#!/usr/bin/env bash
# Convert audio files (mp3, flac, m4a, wav, ...) to .ogg and add them to a playlist folder
# with the next free number, so Music Playlists picks them up automatically.
#
#   tools/add-tracks.sh fights ~/Music/song1.mp3 ~/Music/song2.flac
#   tools/add-tracks.sh all ~/Music/*.mp3
#
# Playlists: fights, bosses, finale, underworld, underworld_bosses, all
# Needs ffmpeg. Restart the game afterwards (Mods -> Apply & Restart).
set -euo pipefail

if [ "$#" -lt 2 ]; then
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
fi
playlist="$1"; shift
case "$playlist" in
    fights|bosses|finale|underworld|underworld_bosses|all) ;;
    *) echo "Unknown playlist '$playlist'." >&2; exit 1 ;;
esac
command -v ffmpeg >/dev/null || { echo "ffmpeg is required." >&2; exit 1; }

root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/assets/audio/$playlist"
mkdir -p "$dest"

next=1
while [ -e "$dest/$next.ogg" ] || [ -e "$dest/$next.wav" ]; do next=$((next + 1)); done

for file in "$@"; do
    if [ "$next" -gt 64 ]; then echo "Playlist is full (64 tracks)." >&2; exit 1; fi
    ffmpeg -v error -y -i "$file" -vn -c:a libvorbis -q:a 6 "$dest/$next.ogg"
    echo "$file -> assets/audio/$playlist/$next.ogg"
    next=$((next + 1))
    while [ -e "$dest/$next.ogg" ] || [ -e "$dest/$next.wav" ]; do next=$((next + 1)); done
done
