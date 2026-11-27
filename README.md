# NOCTURNE — Endless Piano Stream 🎹

A lightweight **single-page website** with an animated vertical piano-roll and a
synthesized, always-changing piano performance. No MIDI downloads, audio files,
third-party libraries, paid APIs, or external music assets.

## 1. Preview the website

Open `index.html` in Chrome/Edge and click **Start the piano**. Host the repo
via GitHub Pages if you want a public website (Settings > Pages > Deploy from a
branch > `main` > `/root`). Web visitors need to tap once to enable sound;
that is a normal browser autoplay restriction.

## 2. Set up YouTube

1. In YouTube Studio, enable live streaming and create a public (or unlisted for testing) encoder live stream.
2. In **Live Control Room**, copy the **stream key**, not the watch URL.
3. Make sure YouTube is receiving a vertical `9:16` feed, and enable **auto-start** if available. If auto-start is disabled, manually click **Go Live** after the preview appears.
4. Do **NOT** commit, paste in `index.html`, or share your stream key.

## 3. Add the GitHub secret

In your repository: **Settings → Secrets and variables → Actions → New repository secret**

- Name: `YOUTUBE_STREAM_KEY` (or keep your existing `STREAM_KEY` secret)
- Value: your YouTube encoder stream key

The site and shell script are public-safe; only the private secret should contain
that stream key. Do not put it into the workflow YAML itself.

## Scheduled sessions in this existing repository

The original `live-harry-streams` schedule is preserved: **12:00 PM to 5:00 PM IST** and **5:00 PM to 10:00 PM IST** every day (subject to GitHub runner availability and scheduling delays). Both sessions use `smooth` quality unless started manually with `fullhd`. Scheduled jobs do **not** provide true 24/7 service.

The original GitHub secrets `STREAM_KEY`, `YOUTUBE_STREAM_KEY`, `YOUTUBE_KEY`, and `LIVE_KEY` are all supported; you only need one configured. If more than one exists, `STREAM_KEY` takes priority.

Existing repo files `stream.py`, `server.py`, assets and helper scripts are left in place, but the updated workflow streams via `stream.sh`.

## 4. Start your stream

1. Push `index.html`, `stream.sh`, `README.md`, and `.github/workflows/stream.yml` with the folder structure unchanged.
2. Open **Actions → Stream original piano to YouTube → Run workflow**.
3. Choose `smooth` (recommended) or `fullhd`, and 5–330 minutes.
4. Watch YouTube Studio's stream health and preview. To stop early, cancel the workflow run in GitHub Actions.

### Quality profiles

| Profile | Video | Frames/sec | H.264 video bitrate | Encoder |
|---|---|---|---|---|
| `smooth` | 720 × 1280 | 30 | 5.5 Mbps | `veryfast` |
| `fullhd` | 1080 × 1920 | 30 | 14 Mbps | `ultrafast` |

Both profiles also send AAC stereo audio at 128 kbps. Start with smooth; higher
resolution does not help if the runner cannot encode frames in real time.

If you see `speed=0.8x` or dropped frames in your stream logs, switch back to
`smooth` or use a faster machine. YouTube recommends a 2-second keyframe interval;
this project uses 60 frames at 30 fps.

### Important operational limits

- A GitHub-hosted Actions job cannot run for more than **6 hours**. This project
  intentionally caps streams at 330 minutes to allow setup overhead. It does not
  create an endless re-triggering loop.
- GitHub Actions is a CI service rather than a guaranteed video-hosting service.
  Prolonged broadcasting may be limited by your Actions quota, job termination,
  acceptable-use restrictions, or runner capacity. For genuine 24/7 broadcasting,
  run `stream.sh` on a machine you control (VPS or home PC) with the dependencies
  and environment variable installed.
- A vertical 9:16 YouTube live stream may be discoverable in the Shorts live
  feed, but there is no guaranteed placement or distribution.
- The music is produced from new generated note choices and mathematical
  waveforms; no commercial recordings or library tracks are included. This
  minimizes third-party music-rights risk but cannot guarantee YouTube never
  issues a mistaken copyright/Content ID claim, nor that a random pattern can
  never resemble someone else's composition.
- The music can continue indefinitely in an open browser; an Actions stream
  cannot continue beyond its configured duration.

### Files

- `index.html` — responsive vertical canvas, animated falling notes and piano,
  browser Web Audio synthesizer, note scheduler and sound output.
- `stream.sh` — Linux Xvfb screen, PulseAudio virtual sink and FFmpeg to RTMPS.
- `.github/workflows/stream.yml` — one-button, bounded GitHub Actions broadcast.

## Optional testing locally on Linux

```bash
sudo apt-get install ffmpeg xvfb x11-utils pulseaudio pulseaudio-utils chromium
export YOUTUBE_STREAM_KEY='YOUR_PRIVATE_STREAM_KEY'
WIDTH=720 HEIGHT=1280 FPS=30 RUN_SECONDS=120 ./stream.sh
```

The output stream requires YouTube live access. For local website preview, no
Linux tools, server, or key are needed.