#!/usr/bin/env bash
# Generate this machine's SMBIOS values once and store them in smbios.env.
#
# smbios.env is git-ignored: serials must be unique to your machine, so never
# commit or share them. build.sh writes them into out/EFI/OC/config.plist.
#
# Run ./build.sh once first (it downloads macserial with OpenCore).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ENV="$HERE/smbios.env"
MODEL="MacBookPro15,4"

if [ -f "$ENV" ]; then
  echo "smbios.env already exists; delete it to generate new values." >&2
  exit 1
fi

U="$HERE/out/.download/OpenCore/Utilities/macserial"
case "$(uname -s)" in
  Linux)  MS="$U/macserial.linux" ;;
  Darwin) MS="$U/macserial" ;;
  *)      echo "Use macserial.exe or GenSMBIOS on this OS." >&2; exit 1 ;;
esac
[ -f "$MS" ] || { echo "Run ./build.sh first to download macserial." >&2; exit 1; }
chmod +x "$MS"

read -r SERIAL _ MLB < <("$MS" -m "$MODEL" -g -n 1 2>/dev/null | tail -1)
if command -v uuidgen >/dev/null; then UUID="$(uuidgen | tr a-z A-Z)"
else UUID="$(python3 -c 'import uuid;print(str(uuid.uuid4()).upper())')"; fi
# ROM: Dortania recommends the MAC address of a built-in NIC. A random,
# locally administered MAC also works; replace it later if iMessage complains.
ROM="$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n' | sed 's/^\(.\)./\12/' | tr a-f A-F)"

cat > "$ENV" <<EOV
MODEL=$MODEL
SERIAL=$SERIAL
MLB=$MLB
UUID=$UUID
ROM=$ROM
EOV
echo "Wrote $ENV:"; cat "$ENV"
echo
echo "Check the serial at https://checkcoverage.apple.com: it must NOT be valid."
echo "('Please enter a valid serial number' is what you want.) Then run ./build.sh."
