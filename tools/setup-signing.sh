#!/bin/zsh
# Einmalig in einer Shell MIT Terminal ausführen (SSH oder Terminal.app), nicht über Claude Codes "!".
# Legt einen eigenen Schlüsselbund nur zum Signieren an und kopiert das Apple-Development-Zertifikat
# samt Schlüssel hinein. Dessen Passwort wird zufällig erzeugt und liegt nur lesbar für dich in
# ~/.config/tacho-signing/keychain-password, damit tools/deploy.sh ohne Rückfrage signieren kann.
set -euo pipefail

CONF="$HOME/.config/tacho-signing"
KC="$HOME/Library/Keychains/tacho-signing.keychain-db"
LOGIN="$HOME/Library/Keychains/login.keychain-db"
P12="$(mktemp -d)/dev.p12"
trap 'rm -rf "$(dirname "$P12")"' EXIT

mkdir -p "$CONF"; chmod 700 "$CONF"
if [[ ! -s "$CONF/keychain-password" ]]; then
  (umask 077; openssl rand -hex 16 > "$CONF/keychain-password")
fi
KCPW="$(cat "$CONF/keychain-password")"
P12PW="$(openssl rand -hex 16)"

echo "1/4 Login-Schlüsselbund entsperren (Mac-Passwort):"
security unlock-keychain "$LOGIN"

echo "2/4 Zertifikat und Schlüssel exportieren (ggf. am Mac 'Erlauben' klicken):"
security export -k "$LOGIN" -t identities -f pkcs12 -P "$P12PW" -o "$P12"

echo "3/4 Eigenen Schlüsselbund anlegen und importieren"
[[ -f "$KC" ]] || security create-keychain -p "$KCPW" "$KC"
security unlock-keychain -p "$KCPW" "$KC"
security set-keychain-settings "$KC"                # sperrt sich nicht automatisch
security import "$P12" -k "$KC" -P "$P12PW" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KCPW" "$KC" >/dev/null

echo "4/4 Schlüsselbund in die Suchliste aufnehmen"
existing=("${(@f)$(security list-keychains -d user | tr -d ' "')}")
[[ " ${existing[*]} " == *" $KC "* ]] || security list-keychains -d user -s "$KC" "${existing[@]}"

echo "Fertig. Gefundene Signier-Identitäten im neuen Schlüsselbund:"
security find-identity -v -p codesigning "$KC"
