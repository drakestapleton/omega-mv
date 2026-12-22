#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Render 60fps MP4 BFS replay video from verified PSV results using Pure Seeded OM-2 render_video.om.
# Zero C, zero Python. Requires rsvg-convert and ffmpeg on PATH.
# Usage:
#   sh render_video.sh --psv <file.psv> --trace <trace_ref.txt> --host-id <0|1|2|3>
#                      --out <out.mp4> [--work <dir>] [--four-way] [--frames <780>]
#                      [--key-mid <png>] [--key-end <png>]
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
PSV=""
TRACE=""
HOST_ID="0"
OUT_MP4=""
WORK="/tmp/maze-race-video"
FOUR_WAY=0
FRAMES=780
KEY_MID=""
KEY_END=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --psv) PSV="$2"; shift 2 ;;
    --trace) TRACE="$2"; shift 2 ;;
    --host-id) HOST_ID="$2"; shift 2 ;;
    --out) OUT_MP4="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    --four-way) FOUR_WAY=1; shift 1 ;;
    --frames) FRAMES="$2"; shift 2 ;;
    --key-mid) KEY_MID="$2"; shift 2 ;;
    --key-end) KEY_END="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

[ -n "$PSV" ] && [ -n "$TRACE" ] && [ -n "$OUT_MP4" ] || { echo "missing required --psv / --trace / --out" >&2; exit 2; }
command -v rsvg-convert >/dev/null 2>&1 || { echo "ERROR: rsvg-convert not found" >&2; exit 2; }
command -v ffmpeg >/dev/null 2>&1 || { echo "ERROR: ffmpeg not found" >&2; exit 2; }

rm -rf "$WORK/frames"
mkdir -p "$WORK/frames" "$(dirname "$OUT_MP4")"

BIN="$WORK/render_video"
sh "$DIR/build.sh" --src "$DIR/render_video.om" --out "$BIN"

# Extract rounded tenths-of-ms for Track A contenders from PSV
get_tenths() {
  name="$1"
  awk -F'|' -v n="$name" '$1==n && $3=="PASS"{printf "%d", int($5*10.0 + 0.5)}' "$PSV"
}

RUST_T="$(get_tenths rust_race)"
FORGE_T="$(get_tenths forge_race)"
OMEGA_T="$(get_tenths omega_maze)"
RATTLE_T="$(get_tenths rattle_race)"

[ -n "$RUST_T" ] && [ -n "$FORGE_T" ] && [ -n "$OMEGA_T" ] || { echo "ERROR: missing required Track A timings in $PSV" >&2; exit 1; }

if [ "$FOUR_WAY" -eq 1 ]; then
  [ -n "$RATTLE_T" ] || { echo "ERROR: --four-way requires PASS rattle_race in $PSV" >&2; exit 1; }
  NC=4
  MIN_T="$(printf '%s\n%s\n%s\n%s\n' "$RUST_T" "$FORGE_T" "$RATTLE_T" "$OMEGA_T" | sort -n | head -n 1)"
  W_R=$([ "$RUST_T" -eq "$MIN_T" ] && echo 1 || echo 0)
  W_F=$([ "$FORGE_T" -eq "$MIN_T" ] && echo 1 || echo 0)
  W_T=$([ "$RATTLE_T" -eq "$MIN_T" ] && echo 1 || echo 0)
  W_O=$([ "$OMEGA_T" -eq "$MIN_T" ] && echo 1 || echo 0)
else
  NC=3
  MIN_T="$(printf '%s\n%s\n%s\n' "$RUST_T" "$FORGE_T" "$OMEGA_T" | sort -n | head -n 1)"
  W_R=$([ "$RUST_T" -eq "$MIN_T" ] && echo 1 || echo 0)
  W_F=$([ "$FORGE_T" -eq "$MIN_T" ] && echo 1 || echo 0)
  W_O=$([ "$OMEGA_T" -eq "$MIN_T" ] && echo 1 || echo 0)
fi

INFILE="$WORK/render_input.txt"
{
  echo "$NC $FRAMES $HOST_ID"
  echo "0 $RUST_T 100 $W_R"
  echo "1 $FORGE_T 100 $W_F"
  if [ "$FOUR_WAY" -eq 1 ]; then
    echo "3 $RATTLE_T 0 $W_T"
  fi
  echo "2 $OMEGA_T 100 $W_O"
  cat "$DIR/race.txt"
  cat "$TRACE"
} > "$INFILE"

echo "Generating $FRAMES SVG frames via Pure Seeded OM-2 render_video..."
(cd "$WORK/frames" && "$BIN" < "$INFILE")

echo "Rasterizing SVGs to PNG via rsvg-convert..."
(cd "$WORK/frames" && ls frame_*.svg | xargs -P 8 -I{} sh -c 'rsvg-convert -w 1920 -h 1080 "$1" -o "${1%.svg}.png"' _ {})

echo "Encoding 60fps MP4 via ffmpeg..."
if ffmpeg -version >/dev/null 2>&1; then
  ffmpeg -y -loglevel error -framerate 60 -i "$WORK/frames/frame_%04d.png" \
    -c:v libx264 -pix_fmt yuv420p -crf 16 -movflags +faststart "$OUT_MP4"
elif ssh -o ConnectTimeout=5 spark 'ffmpeg -version >/dev/null 2>&1' 2>/dev/null; then
  echo "Local ffmpeg unavailable; encoding via spark:/usr/bin/ffmpeg..."
  rdir="/tmp/maze_ffmpeg_$$"
  ssh spark "mkdir -p $rdir/frames"
  COPYFILE_DISABLE=1 tar --no-xattrs -cf - -C "$WORK/frames" $(cd "$WORK/frames" && ls frame_*.png) | ssh spark "tar --warning=no-unknown-keyword -xf - -C $rdir/frames && ffmpeg -y -loglevel error -framerate 60 -i $rdir/frames/frame_%04d.png -c:v libx264 -pix_fmt yuv420p -crf 16 -movflags +faststart $rdir/out.mp4"
  scp -q "spark:$rdir/out.mp4" "$OUT_MP4"
  ssh spark "rm -rf $rdir"
else
  echo "ERROR: neither local ffmpeg nor spark ffmpeg available" >&2
  exit 2
fi

if [ -n "$KEY_MID" ]; then
  mkdir -p "$(dirname "$KEY_MID")"
  cp "$WORK/frames/frame_0420.png" "$KEY_MID"
fi
if [ -n "$KEY_END" ]; then
  mkdir -p "$(dirname "$KEY_END")"
  last_idx=$(printf '%04d' $((FRAMES - 1)))
  cp "$WORK/frames/frame_${last_idx}.png" "$KEY_END"
fi

ls -lh "$OUT_MP4"
echo "VIDEO DONE: $OUT_MP4"
