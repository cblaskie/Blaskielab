# Blaskielab Tdarr Plex optimization

Production profiles for Tdarr 3.08.00 and NVIDIA Quadro P2000.

## Library setup

| Library | Source (confirm actual folder) | Flow | NVENC CQ |
| --- | --- | --- | --- |
| Movies | /media/movies | Blaskielab Movies | 20 |
| Television | /media/tv | Blaskielab Television | 22 |
| Anime | /media/anime | Blaskielab Anime | 20 |

Use /temp as transcode cache. Disable output folder; the flow replaces the source only after its validation steps. Install the three local JS plugins in /app/server/Tdarr/Plugins/Local and import the matching flows/*.json. Existing Movies flow can be renamed in place. Verify plugin source IDs and comparison/health-check outputs. Enable one GPU transcode worker initially, then two for daily operation; one CPU health-check worker, zero CPU transcode and GPU health-check workers. Allow GPU workers to do CPU tasks.

## Configuration persistence and migration

Compose persists server data, server configs, node configs and both log directories. Before deploying the changed mounts, stop processing, stop the existing containers (do not remove them), and copy the current container contents to the new host directories. Do not deploy empty configuration directories over live configuration. Preserve the current node API key and server authentication; never commit credentials. Execute on Vault:

```bash
(
set -e
docker stop tdarr-node tdarr
BASE=/mnt/user/appdata/tdarr
for d in server-configs server-logs node-logs; do
  mkdir -p "$BASE/$d"
  if [ -n "$(ls -A "$BASE/$d")" ]; then
    echo "Directory not empty: $BASE/$d; inspect before migration."
    exit 1
  fi
done
docker cp tdarr:/app/configs/. "$BASE/server-configs/"
docker cp tdarr:/app/logs/. "$BASE/server-logs/"
docker cp tdarr-node:/app/logs/. "$BASE/node-logs/"
chown -R 99:100 "$BASE/server-configs" "$BASE/server-logs" "$BASE/node-logs"
)
```

If copying fails, retain the old containers and resolve the error before deploying. Back up the server database and node configuration separately. After migration, deploy the updated stack in Komodo, verify API authentication and GPU access, and confirm flows and libraries remain present. Existing server and node data mount paths and image digests are unchanged.

## Media policy

| Profile | NVENC CQ | Minimum known input video bitrate |
| --- | --- | --- |
| Movies | 20 | 3.5 Mbps |
| Television | 22 | 2.5 Mbps |
| Anime | 20 | 2.5 Mbps |

Only explicitly BT.709 progressive 8-bit H.264 SDR video is eligible for encoding. Other compatible SDR video may be copied/remuxed; protected HDR or ambiguous color metadata is skipped. HEVC NVENC P6 VBR CQ, no B-frames, original dimensions and frame rate. MKV output. Normal original audio tracks retained; identified descriptive/commentary tracks are removed only if normal audio of the same known language remains; add missing AAC stereo and AC3 5.1 where applicable for selected default/first language (Japanese preferred for anime). No upmix. No automatic original-language detection, audio reordering yet. The compatibility tracks may increase file size; the flow intends to reject larger output and extreme shrinkage. Codec conversion is lossy, and size checks are not perceptual quality checks.

## Subtitle policy
Plugins remove ordinary language-tagged SRT, PGS, DVD and MovText streams lacking a forced flag or protective title. Forced and styled streams are protected; unknown-language ordinary streams are retained unless positively identified as SDH/CC. Accessibility identification uses disposition flags and title patterns; mislabeled tracks can evade detection. No subtitle burn-in filters are used. HDR/ambiguous video is skipped entirely, including accessibility cleanup. Incorrect metadata can hide forced dialogue or signs; subtitle safety is not guaranteed. Arrange and verify Bazarr replacement subtitles before running; the plugins do not check whether external files exist. For anime, verify ASS styling and signs/songs. Retain backups of source media where practical.


## Operations

Configure Bazarr language profiles for normal and forced English subtitles, not hearing-impaired subtitles. Disable embedded-subtitle detection if relying on external downloads. Verify replacements before processing; automatic external-subtitle gating is not implemented. Use SRT for Plex compatibility and avoid forcing subtitle burn-in in clients.

Movies flow completion was reported by the operator; full job logs and stream-level results were not independently reviewed. Television and Anime use the same flow structure with their respective local plugins. Verify a representative file from each library before unattended bulk processing. The 40–100% size gate can reject cleanup that increases output size or achieves unusually large compression. Check actual threshold settings and health-check mode in the UI. HDR and ambiguous color metadata remain protected. Original-language detection relies on available metadata rather than Radarr/Sonarr lookup.
