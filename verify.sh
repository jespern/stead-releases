#!/usr/bin/env bash
# Verify the wasm that stead.cc serves against this transparency log.
# Self-contained: needs only curl + node. See README.md for what a PASS proves.
#
#   ./verify.sh                       # check https://stead.cc against ./RELEASES.jsonl
#   ./verify.sh --site https://stead.cc
#   ./verify.sh --wasm ./local.wasm   # check a local file instead of the live site
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
site="${STEAD_SITE:-https://stead.cc}"
log="${STEAD_TRANSPARENCY_LOG:-$here/RELEASES.jsonl}"
local_wasm=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --site) site="$2"; shift 2 ;;
    --log) log="$2"; shift 2 ;;
    --wasm) local_wasm="$2"; shift 2 ;;
    -h|--help) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unexpected argument: $1" >&2; exit 2 ;;
  esac
done

sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"|awk '{print $1}'; else shasum -a 256 "$1"|awk '{print $1}'; fi; }

if [[ -n "$local_wasm" ]]; then
  [[ -f "$local_wasm" ]] || { echo "no such file: $local_wasm" >&2; exit 2; }
  digest="$(sha256 "$local_wasm")"
  echo ">> local wasm: $local_wasm"
else
  echo ">> discovering live wasm at $site"
  idx="$(curl -fsSL "$site/" | grep -oE '/assets/index[^"]+\.js' | head -1)"
  [[ -n "$idx" ]] || { echo "could not find app bundle at $site" >&2; exit 1; }
  wp="$(curl -fsSL "$site$idx" | grep -oE '/?assets/[A-Za-z0-9_.-]+\.wasm' | head -1)"
  [[ -n "$wp" ]] || { echo "could not find wasm asset in $site$idx" >&2; exit 1; }
  wp="/${wp#/}"
  tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
  curl -fsSL "$site$wp" -o "$tmp"
  digest="$(sha256 "$tmp")"
  echo ">> live wasm: $site$wp"
fi
echo ">> served sha256: $digest"

# Resolve the log to a local file path (fetch it if it's a URL).
if [[ "$log" == http*://* ]]; then
  logfile="$(mktemp)"; trap 'rm -f "${tmp:-}" "$logfile"' EXIT
  curl -fsSL "$log" -o "$logfile"
else
  logfile="$log"
fi

match="$(node - "$digest" "$logfile" <<'NODE'
const [, , target, logfile] = process.argv;
const lines = require('fs').readFileSync(logfile, 'utf8').split('\n').filter(Boolean);
for (const l of lines) { let e; try { e = JSON.parse(l); } catch { continue; }
  if (e.sha256 === target) { process.stdout.write(JSON.stringify(e)); break; } }
NODE
)"

if [[ -z "$match" ]]; then
  echo "FAIL: served wasm hash is NOT in the transparency log." >&2
  echo "  An unreleased/local build, or a substitution after the blessed release." >&2
  exit 1
fi
echo "PASS: served wasm matches a logged release:"
printf '%s\n' "$match" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const e=JSON.parse(s);console.log("  ref:         "+e.stead_ref);console.log("  reproducible:"+e.reproducible);console.log("  built:       "+e.built);if(e.note)console.log("  note:        "+e.note)})'
