# Blaskielab Tdarr Plex optimization (experimental)
 
These are TEST templates, not production-ready. Target Tdarr 2.68.01 and Pascal Quadro P2000. No Compose changes or live deployment are included.

## Install and test
1. Disable automatic processing. Create an isolated test library containing disposable copies, never hardlinks, of representative media.
2. Import the matching JS file under plugins/ as a Local classic plugin using Tdarr's plugin editor. Its ID must match the flow reference.
3. Import the matching flows/*.json via Flows > Flow+ > Import JSON. Verify the classic plugin selection, every node version, input and output connection in the UI. The exact installed plugin schema and runtime have not been verified. If import fails, recreate the nodes in the UI using the JSON as a guide.
4. Verify hardware access with docker exec tdarr-node nvidia-smi. Use one GPU worker initially.
5. Review the full job report, stream metadata, duration, size, playback and subtitles before using production media. The final node replaces the input; test copies only.

## Policy
| Profile | NVENC CQ | Minimum known input video bitrate |
| --- | --- | --- |
| Movies | 20 | 3.5 Mbps |
| Television | 22 | 2.5 Mbps |
| Anime | 20 | 2.5 Mbps |

Only explicitly BT.709 progressive 8-bit H.264 SDR video is eligible for encoding. Other compatible SDR video may be copied/remuxed; protected HDR or ambiguous color metadata is skipped. HEVC NVENC P6 VBR CQ, no B-frames, original dimensions and frame rate. MKV output. All original audio tracks retained; add missing AAC stereo and AC3 5.1 where applicable for selected default/first language (Japanese preferred for anime). No upmix. No automatic original-language detection, commentary deletion or audio reordering yet. The compatibility tracks may increase file size; the flow intends to reject larger output and extreme shrinkage. Codec conversion is lossy, and size checks are not perceptual quality checks.

## Subtitle warning
Plugins remove ordinary language-tagged SRT, PGS, DVD and MovText streams lacking a forced flag or protective title. Forced, styled and unknown-language streams are retained when recognized. Incorrect metadata can hide forced dialogue or signs; subtitle safety is not guaranteed. Arrange and verify Bazarr replacement subtitles before running; the plugins do not check whether external files exist. For anime, verify ASS styling and signs/songs. Keep original files until reviewed.

## Validation and follow-up
Check duration and size ratio output handles and health-check settings against the installed version before any run. Validate original-language audio and subtitles manually, and test playback on actual Plex clients. Direct Play depends on client and bandwidth. Future work: Radarr/Sonarr original-language lookup with fail-safe preservation; verified Bazarr gating; per-language compatibility track policy; actual runtime tests; permanent server config mounts. No credentials belong in Git.
