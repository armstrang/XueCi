#!/usr/bin/env bash
# CI: put the chapter dialogue voices (v2.1) into mobile/android/voice_pack/src/main/assets/voice/ when the repository
# has a release asset named voice-pack-v3.zip (index.json + clips/*.webm, made by mobile/tool/make_voice.py --zip).
# PENDING-JOSH: Josh uploads that zip to a release by hand; until then this prints a note and the app speaks the
# dialogues with the phone's TTS. Never fails the build: every problem ends in a warning and an empty folder.
# Needs GH_TOKEN and GITHUB_REPOSITORY (set by Actions).
set -u
ASSET=voice-pack-v3.zip
DEST=mobile/android/voice_pack/src/main/assets/voice
SUMMARY=${GITHUB_STEP_SUMMARY:-/dev/stdout}
rm -rf "$DEST"
url=$(gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" \
  --jq "[.[].assets[] | select(.name==\"$ASSET\") | .url][0] // empty" 2>/dev/null) || url=""
if [ -z "$url" ]; then
  echo "Dialogue voices: no $ASSET release asset yet, the app uses the phone's voice" >> "$SUMMARY"
  exit 0
fi
tmp=$(mktemp -d)
if gh api -H "Accept: application/octet-stream" "$url" > "$tmp/$ASSET" 2>/dev/null \
  && mkdir -p "$DEST" && unzip -q "$tmp/$ASSET" -d "$DEST" \
  && [ -f "$DEST/index.json" ] && [ -d "$DEST/clips" ]; then
  echo "Dialogue voices: $(ls "$DEST/clips" | wc -l) clips, $(du -sm "$DEST" | cut -f1) MB" >> "$SUMMARY"
else
  echo "::warning title=Dialogue voices::$ASSET could not be fetched or has no index.json + clips/; building without it"
  rm -rf "$DEST"
fi
rm -rf "$tmp"
exit 0
