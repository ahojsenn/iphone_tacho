#!/bin/zsh
# Baut die App, signiert sie über den eigenen Schlüsselbund (siehe tools/setup-signing.sh)
# und installiert und startet sie auf dem angeschlossenen iPhone.
# Aufruf: tools/deploy.sh [Geräte-ID]   (ohne ID: das erste verbundene iPhone oder iPad)
set -euo pipefail
cd "$(dirname "$0")/.."

KC="$HOME/Library/Keychains/tacho-signing.keychain-db"
security unlock-keychain -p "$(cat "$HOME/.config/tacho-signing/keychain-password")" "$KC"

DEVICE="${1:-$(xcrun devicectl list devices 2>/dev/null | awk '/iPhone|iPad/ && /connected|available/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/ || $i ~ /^[0-9a-f]{40}$/) {print $i; exit}}')}"
[[ -n "$DEVICE" ]] || { echo "Kein iPhone/iPad gefunden (xcrun devicectl list devices)."; exit 1; }
DD="${TMPDIR:-/tmp}/tacho-build"

xcodebuild -project Tacho.xcodeproj -scheme Tacho -configuration Debug \
  -destination "id=$DEVICE" -derivedDataPath "$DD" -allowProvisioningUpdates \
  OTHER_CODE_SIGN_FLAGS="--keychain $KC" build > "$DD.log" 2>&1 \
  || { grep -E "error" "$DD.log"; echo "Build fehlgeschlagen, Log: $DD.log"; exit 1; }
echo "Build ok."
APP="$DD/Build/Products/Debug-iphoneos/Tacho.app"

xcrun devicectl device install app --device "$DEVICE" "$APP"
xcrun devicectl device process launch --device "$DEVICE" com.ahojsenn.Tacho || \
  echo "Start fehlgeschlagen. Beim ersten Mal am iPhone: Einstellungen → Allgemein → VPN & Geräteverwaltung → Entwickler-App vertrauen."
