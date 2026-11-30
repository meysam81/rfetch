# rfetch

Reads a page that sits behind a bot wall (Cloudflare, DataDome) for an AI agent.
nodriver (real Chrome) goes first; Camoufox (patched Firefox) runs only when
nodriver lands on a wall. Prints the page HTML.

```bash
./rfetch https://example.com/ > page.html
```

The first call pulls `ghcr.io/meysam81/rfetch:1` (public, about 2 GB, `linux/amd64`
only). To build it yourself:

```bash
docker build -t ghcr.io/meysam81/rfetch:1 .
```

- stderr: `rfetch: nodriver`, `rfetch: camoufox` or `rfetch: blocked`
- exit: `0` page, `2` both browsers walled (nodriver's copy printed), `64` not an http(s) URL
- ~8 s per page via nodriver, ~20 s when it falls back to Camoufox

In the test rounds (27 protected sites, 3 repeats), nodriver reached 26 sites
and the nodriver-then-Camoufox chain got 98 of 102 protected loads. No setup
reached G2.

## Safety

Each call is a throwaway container: non-root, read-only root file system,
memory-only scratch space, all Linux capabilities dropped, no privilege
escalation, memory, CPU and process limits. Nothing persists between calls.

Every download is pinned and checked against a recorded sha256: the base image
(by digest), Chrome, the Python packages (`requirements.txt`, `--require-hashes`),
the Camoufox browser, its GeoIP database and its fingerprint model. A changed
upstream file fails the build. The one exception is Debian's own packages, which
apt verifies by signature but whose versions can move within trixie.

## Updating

Versions are the exact ones that passed testing. To bump: edit
`requirements.in` or the `ARG`s in `Dockerfile`, regenerate the lockfile
(`uv pip compile requirements.in --generate-hashes --python-version 3.12
--python-platform x86_64-manylinux_2_28 -o requirements.txt`), rebuild, then run
`test/run.sh` (CI runs it too, and publishes the image from `main`). It checks the fallback logic offline against fake walls. It does
not prove a new version still gets past real walls: spot-check a few protected
pages before relying on it.

## Knobs

- `TZ`: defaults to the host's timezone. Chrome reports it, and one that
  disagrees with your IP's location is a bot signal.
- `RFETCH_NETWORK`: Docker network (default `bridge`), for example a VPN container.
- `RFETCH_IMAGE`: image to run (default `ghcr.io/meysam81/rfetch:1`).
