#!/usr/bin/env bash
set -Eeuo pipefail

# Github Actions streaming environment: virtual screen + virtual soundcard.
# Stream key is read from a secret; NEVER write it into the repository or logs.
: "${YOUTUBE_STREAM_KEY:?Add YOUTUBE_STREAM_KEY under GitHub Actions secrets}"
WIDTH="${WIDTH:-720}"
HEIGHT="${HEIGHT:-1280}"
FPS="${FPS:-30}"
BITRATE="${BITRATE:-5500k}"
RUN_SECONDS="${RUN_SECONDS:-19800}" # 5h 30m, below Actions' 6h limit
PRESET="${PRESET:-veryfast}"
export DISPLAY=:99
export XDG_RUNTIME_DIR="${RUNNER_TEMP:-/tmp}/piano-runtime"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

if ! command -v ffmpeg >/dev/null; then echo 'ffmpeg missing' >&2; exit 1; fi
if ! command -v pactl >/dev/null; then echo 'pulseaudio-utils missing' >&2; exit 1; fi
if ! command -v Xvfb >/dev/null; then echo 'Xvfb missing' >&2; exit 1; fi

CHROME="$(command -v google-chrome-stable || command -v google-chrome || command -v chromium || command -v chromium-browser || true)"
if [[ -z "$CHROME" ]]; then echo 'Chromium / Chrome missing' >&2; exit 1; fi

cleanup() {
  echo 'Stopping audio, browser and virtual display...'
  [[ -n "${BROWSER_PID:-}" ]] && kill "$BROWSER_PID" 2>/dev/null || true
  [[ -n "${SERVER_PID:-}" ]] && kill "$SERVER_PID" 2>/dev/null || true
  [[ -n "${PULSE_PID:-}" ]] && kill "$PULSE_PID" 2>/dev/null || true
  [[ -n "${XVFB_PID:-}" ]] && kill "$XVFB_PID" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# Virtual display matches the desired output size exactly; no scaling needed.
Xvfb :99 -screen 0 "${WIDTH}x${HEIGHT}x24" -ac -nolisten tcp > /tmp/piano-xvfb.log 2>&1 &
XVFB_PID=$!

# PulseAudio null-sink monitor is the audio input for FFmpeg.
# On Chrome this catches all Web Audio output without speakers or microphones.
pulseaudio --daemonize=no --exit-idle-time=-1 --log-level=error > /tmp/piano-pulse.log 2>&1 &
PULSE_PID=$!
for i in $(seq 1 50); do
  if pactl info >/dev/null 2>&1 && xdpyinfo -display :99 >/dev/null 2>&1; then break; fi
  sleep .3
done
pactl info >/dev/null || { cat /tmp/piano-pulse.log >&2; exit 1; }
xdpyinfo -display :99 >/dev/null || { cat /tmp/piano-xvfb.log >&2; exit 1; }
pactl load-module module-null-sink sink_name=piano_sink rate=48000 channels=2 sink_properties=device.description=GenerativePiano >/dev/null
pactl set-default-sink piano_sink
# Prevent the default sink going idle and ensure Web Audio is directed to it.
pactl set-sink-mute piano_sink 0

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Serving from localhost also avoids some Chrome installations blocking file:// pages.
python3 -m http.server 8765 --bind 127.0.0.1 --directory "$ROOT" >/tmp/piano-http.log 2>&1 &
SERVER_PID=$!
for i in $(seq 1 30); do
  if curl -fsS -o /dev/null http://127.0.0.1:8765/; then break; fi
  sleep .2
done
PAGE="http://127.0.0.1:8765/?stream=1"
"$CHROME" \
  --no-sandbox --disable-dev-shm-usage --disable-gpu \
  --disable-extensions --disable-sync --no-first-run --no-default-browser-check \
  --autoplay-policy=no-user-gesture-required \
  --disable-background-timer-throttling --disable-renderer-backgrounding \
  --disable-backgrounding-occluded-windows \
  --force-device-scale-factor=1 --hide-scrollbars \
  --window-position=0,0 --window-size="${WIDTH},${HEIGHT}" \
  --kiosk --user-data-dir=/tmp/piano-chrome-profile \
  "$PAGE" >/tmp/piano-chrome.log 2>&1 &
BROWSER_PID=$!
# Give Chrome enough time to open the page and start the synthesizer.
sleep 5
if ! kill -0 "$BROWSER_PID" 2>/dev/null; then
  echo 'Chrome exited early:' >&2
  tail -n 40 /tmp/piano-chrome.log >&2
  exit 1
fi

echo "Streaming original piano music at ${WIDTH}x${HEIGHT}, ${FPS} FPS for up to ${RUN_SECONDS}s."
echo 'FFmpeg will send H.264 video and AAC stereo audio to YouTube over RTMPS.'
# Avoid printing any full command line that contains the secret key.
# -thread_queue_size allows minor capture jitter; -vsync cfr forces stable FPS.
# -t makes a single, bounded Actions run instead of a prohibited endless CI job.
ffmpeg -hide_banner -loglevel warning -stats \
  -thread_queue_size 512 -f x11grab -framerate "$FPS" -video_size "${WIDTH}x${HEIGHT}" -i :99.0+0,0 \
  -thread_queue_size 512 -f pulse -sample_rate 48000 -channels 2 -i piano_sink.monitor \
  -map 0:v:0 -map 1:a:0 -t "$RUN_SECONDS" \
  -c:v libx264 -preset "$PRESET" -tune zerolatency -pix_fmt yuv420p \
  -r "$FPS" -g "$(( FPS*2 ))" -keyint_min "$(( FPS*2 ))" -sc_threshold 0 \
  -b:v "$BITRATE" -maxrate "$BITRATE" -bufsize "$(( ${BITRATE%k} * 2 ))k" \
  -c:a aac -b:a 128k -ar 44100 -ac 2 \
  -af aresample=async=1:first_pts=0 \
  -f flv "rtmps://a.rtmps.youtube.com/live2/${YOUTUBE_STREAM_KEY}"