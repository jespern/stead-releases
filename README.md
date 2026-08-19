# Stead transparency log

An append-only, public record of the exact browser cryptography runtime
([WebAssembly](https://webassembly.org/)) that [stead.cc](https://stead.cc)
serves for each release.

Stead does all of its client-side cryptography in a single wasm module. If a CDN,
a compromised build host, or a coerced operator ever served a *different* wasm to
some users, that tampered build could weaken or exfiltrate secrets while the site
looked identical. This log exists so that substitution is **detectable in the
open**: the bytes your browser loads must match a hash that was blessed here,
before deploy, tied to a specific source revision.

## What's in here

`RELEASES.jsonl` — one JSON object per line, appended per release, never rewritten:

```json
{"artifact":"stead_prime_wasm_bg.wasm","sha256":"<hex>","stead_ref":"<git commit of the stead repo>","toolchain":"1.96.1","wasm_bindgen":"0.2.126","built":"YYYY-MM-DD","reproducible":true}
```

Each append is a **signed git commit** (SSH). The signer's key is in
`allowed_signers`; verify the history with:

```sh
git verify-commit HEAD          # or: git log --show-signature
```

## Verify what's live right now

Needs only `curl` and `node`:

```sh
./verify.sh                     # fetches stead.cc's wasm, checks it against this log
```

A **PASS** means the served bytes equal a release recorded here. A **FAIL** means
the served bytes are not a blessed release — either a local/unreleased build, or a
substitution worth investigating.

## What a PASS proves — honestly

**Today (the stead source is not yet public):** a PASS proves the deployed wasm is
the release Stead blessed for a given source revision, recorded in an append-only
log, signed, and timestamped in public. That catches a CDN or build-host swap.

It does **not** yet prove that source revision is *benign* — you can confirm the
bytes match a blessing, but you cannot yet rebuild the source yourself to see what
those bytes do.

**Later (when the stead repo is public):** nothing in this log changes, but its
guarantee widens for free. Stead's wasm build is
[reproducible](https://reproducible-builds.org/) — identical source yields
identical bytes on any machine — so every hash already logged here becomes
independently rebuildable:

```sh
# in a public stead checkout:
web/scripts/verify-build.sh <stead_ref> <sha256 from this log>
```

At that point the chain is complete: *served bytes → blessed hash in this log →
rebuilt from reviewable source*, with no step requiring you to trust the operator.

## What this log is not

- It is not a claim that the trustee network is operated by independent parties
  (it is not, yet), nor that the release cryptography has been independently
  audited. See the stead repo's `docs/ASSURANCE.md` (row `DIST-1`).
- A public repository owned by the operator is not, by itself, unrewritable. The
  protections here are its public visibility, signed commit history, protected
  `main` (no force-push), and — decisively, later — reproducibility from public
  source.
