#!/usr/bin/env bash
# Check the image's fallback logic against fake walls served on the container's loopback; never loads a protected site.
# Needs internet only because Camoufox looks up its public IP (ipecho.net) to match its GeoIP location. Non-zero exit on any mismatch.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd); err=$(mktemp); fail=0
docker rm -f rfetch-fake >/dev/null 2>&1
docker run -d --name rfetch-fake --read-only --cap-drop ALL -v "$here/fake.py:/fake.py:ro" \
  --entrypoint python "${RFETCH_IMAGE:-ghcr.io/meysam81/rfetch:1}" /fake.py >/dev/null || exit 1
trap 'docker rm -f rfetch-fake >/dev/null; rm -f "$err"' EXIT
sleep 2

check() { # url, expected stderr line, expected exit code, expected text in stdout
  local s=$SECONDS out code
  out=$(RFETCH_NETWORK=container:rfetch-fake "$here/../rfetch" "$1" 2>"$err"); code=$?
  if [[ $code == "$3" && $(tail -1 "$err") == "$2" && $out == *"$4"* ]]; then r=ok; else r=FAIL; fail=1; fi
  echo "$r $1 -> exit $code, $(tail -1 "$err") in $((SECONDS - s))s"
}
check http://127.0.0.1:8098/ok   "rfetch: nodriver" 0 REALCONTENT
check http://127.0.0.1:8098/dd   "rfetch: camoufox" 0 REALCONTENT
check http://127.0.0.1:8098/cf   "rfetch: camoufox" 0 REALCONTENT
check http://127.0.0.1:8098/both "rfetch: blocked"  2 captcha-delivery
check file:///etc/passwd         "usage: rfetch http(s)://URL" 64 ""
exit $fail
