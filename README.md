<h1 align="center">rfetch</h1>

<p align="center"><strong>Reads a page behind a bot wall for an AI agent: nodriver first, Camoufox as fallback, one locked-down container per call.</strong></p>

<p align="center">
  <a href="https://github.com/meysam81/rfetch/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/meysam81/rfetch/ci.yml?branch=main&label=CI&logo=githubactions&logoColor=white&style=flat-square"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/meysam81/rfetch?style=flat-square"></a>
  <br>
  <a href="#safety"><img alt="One throwaway container per call" src="https://img.shields.io/badge/runs-in%20a%20throwaway%20container-2ea44f?logo=docker&logoColor=white&style=flat-square"></a>
  <a href="#quick-start"><img alt="Architecture" src="https://img.shields.io/badge/arch-amd64-0db7ed?logo=docker&logoColor=white&style=flat-square"></a>
</p>

Reads a page that sits behind a bot wall (Cloudflare, DataDome) for an AI agent.
nodriver (real Chrome) goes first; Camoufox (patched Firefox) runs only when
nodriver lands on a wall. Prints the page HTML.

## Quick start

Needs Docker.

```bash
./rfetch https://example.com/ > page.html
```

The first call pulls `ghcr.io/meysam81/rfetch:1` (public, about 2 GB to download, `linux/amd64`
only). To build it yourself:

```bash
docker build -t ghcr.io/meysam81/rfetch:1 .
```

- stderr: `rfetch: nodriver`, `rfetch: camoufox` or `rfetch: blocked`
- exit: `0` page, `2` both browsers walled (nodriver's copy printed), `64` not an http(s) URL
- ~8 s per page via nodriver, 20 to 30 s when it falls back to Camoufox

In the test rounds (27 protected sites, 3 repeats), nodriver reached 26 sites
and the nodriver-then-Camoufox chain got 98 of 102 protected loads. No setup
reached G2.

## Safety

Each call is a throwaway container: non-root, read-only root file system,
memory-only scratch space, all Linux capabilities dropped, no privilege
escalation, memory, CPU and process limits. Nothing persists between calls. Each
browser is stopped after 110 seconds, so a call ends within about four minutes.

What the container is not denied: the network. It runs on Docker's default bridge network
(`RFETCH_NETWORK`), so it can reach any host your machine can, not only the page you asked for.
Chrome's own sandbox is switched off inside it (it needs user namespaces); the container is the
sandbox. The traffic that leaves your machine is the page request, whatever that page loads, and,
when the Camoufox fallback runs, a lookup of your public IP address at a public IP-echo service
(it uses it to match its location settings). The page HTML goes to stdout; the wrapper writes
nothing to disk.

Every download is pinned and checked against a recorded sha256: the base image
(by digest), Chrome, the Python packages (`requirements.txt`, `--require-hashes`),
the Camoufox browser, its GeoIP database and its fingerprint model. A changed
upstream file fails the build. The one exception is Debian's own packages, which
apt verifies by signature but whose versions can move within trixie.

## Responsible use

Use it on pages you are allowed to read, and respect the site's terms and robots rules. It fetches
one page per call and is not meant for crawling.

## Knobs

- `TZ`: defaults to the host's timezone. Chrome reports it, and one that
  disagrees with your IP's location is a bot signal.
- `RFETCH_NETWORK`: Docker network (default `bridge`), for example a VPN container.
- `RFETCH_IMAGE`: image to run (default `ghcr.io/meysam81/rfetch:1`).

Updating the pinned versions is described in [CONTRIBUTING.md](CONTRIBUTING.md). Please report
vulnerabilities privately, as [SECURITY.md](SECURITY.md) describes.

## License

[MIT](LICENSE).

---

If rfetch saved you from building this yourself, a [star](https://github.com/meysam81/rfetch) helps
other people find it.
