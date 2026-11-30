# rfetch: nodriver (Chrome) first, Camoufox (Firefox) fallback, for AI agents reading bot-protected pages.
# Every input is pinned and checksum-verified; versions are the ones that passed the bot-wall test rounds.
FROM python:3.12-slim-trixie@sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b

# Chrome .deb hash matches Google's signed apt index for this version.
ARG CHROME_VERSION=157.0.8103.38-1
ARG CHROME_SHA256=a62b277dc03da2cff50cc04589deb66f6875be339c066d46adb49b49eedb629d
# Camoufox's GeoIP database, pinned to a dated release (upstream default is "latest", unverified).
# ponytail: upstream keeps only its two newest weekly releases, so this pin 404s within weeks and a
# rebuild then needs a new tag + hash. The published image is unaffected; mirror the file if that bites.
ARG GEOIP_TAG=2026.11.18
ARG GEOIP_SHA256=b2b674d9616434b575e877eb4664ebcf322740e843cb8c9e9e8d725a43555625

ENV PYTHONDONTWRITEBYTECODE=1 PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_NO_CACHE_DIR=1 \
    XDG_CACHE_HOME=/opt/cache PATH=/opt/venv/bin:$PATH

# ponytail: Debian packages float within trixie (apt-signed, not version-pinned); snapshot.debian.org if bit-for-bit rebuilds matter.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl xvfb xauth fontconfig fonts-liberation fonts-noto-core \
      libgl1 libglib2.0-0 libgtk-3-0 libdbus-glib-1-2 libxt6 libasound2t64 libx11-xcb1 libpci3 libnss3 libxss1 libxtst6 \
 && curl -fsSL -o /tmp/chrome.deb "https://dl.google.com/linux/chrome/deb/pool/main/g/google-chrome-stable/google-chrome-stable_${CHROME_VERSION}_amd64.deb" \
 && echo "${CHROME_SHA256}  /tmp/chrome.deb" | sha256sum -c - \
 && apt-get install -y --no-install-recommends /tmp/chrome.deb \
 && rm -f /tmp/chrome.deb /etc/apt/sources.list.d/google-chrome* /etc/cron.daily/google-chrome \
 && rm -rf /var/lib/apt/lists/* && fc-cache -f

COPY requirements.txt /app/requirements.txt
RUN python -m venv /opt/venv && pip install --require-hashes --no-deps -r /app/requirements.txt

# camoufox 0.5.9 pins its browser (v158.0.1-beta.41) and verifies the download's sha256 itself.
# The fetch also pulls fpgen's fingerprint model unverified: checked below against the tested copy.
RUN python -m camoufox fetch \
 && curl -fsSL -o /tmp/geoip.zip "https://github.com/daijro/geoip-all-in-one/releases/download/${GEOIP_TAG}/geoip-aio-all.mmdb.zip" \
 && echo "${GEOIP_SHA256}  /tmp/geoip.zip" | sha256sum -c - \
 && mkdir -p /opt/cache/camoufox/geoip/mmdb && rm -f /opt/cache/camoufox/geoip/mmdb/* \
 && python -c "import zipfile,sys; z=zipfile.ZipFile('/tmp/geoip.zip'); n=[m for m in z.namelist() if m.endswith('.mmdb')]; assert len(n)==1, n; open(sys.argv[1],'wb').write(z.read(n[0]))" \
      "/opt/cache/camoufox/geoip/mmdb/geoip aio by daijro-combined.mmdb" \
 # Camoufox re-downloads "latest" once the file's mtime is a day old; a future mtime keeps the pinned copy (and works on a read-only fs).
 && touch -d 2038-01-01 "/opt/cache/camoufox/geoip/mmdb/geoip aio by daijro-combined.mmdb" \
 && printf 'name: GeoIP AIO by daijro\n' > /opt/cache/camoufox/geoip/config.yml \
 && rm -f /tmp/geoip.zip && apt-get purge -y curl && apt-get autoremove -y \
 && cd /opt/venv/lib/python3.12/site-packages/fpgen/data \
 && printf '%s\n' \
      "e1b0a7e60837c347f4b7d5dad4a20c356d521e0593e1bf4a8be39ea1e6a41ac4  fingerprint-network.json.zst" \
      "3da2cf0891a4a85ef6458f0fbdf9346acfcd04e5fd279a0ea22d7919e4eaf122  values.dat.zst" \
      "294decde5b6a1a52ed53d50a894130fa5c58f7cc804b78198f5c33f55b3ba66f  values.json.zst" | sha256sum -c - \

 && chmod -R a+rX /opt/cache

# Camoufox writes its font config into the cache on each launch; pre-write it so a read-only, non-root run finds it.
# Same function and arguments as camoufox.utils.get_env_vars for os="linux"; a mismatch fails test/run.sh loudly.
RUN python -c "import os; from camoufox.utils import _generate_fontconfig as g; from camoufox.pkgman import get_path; \
p = next(d for d in (get_path('fontconfig/linux'), get_path('fontconfigs/linux')) if os.path.exists(d + '/fonts.conf')); \
print(g(p, path=None, os_dir='linux'))" && chmod -R a+rX /opt/cache

COPY fetch.py rfetch.py /app/
RUN useradd -u 10001 -m rfetch
USER 10001
ENTRYPOINT ["python", "/app/rfetch.py"]
