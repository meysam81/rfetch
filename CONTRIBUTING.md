# Contributing

Bug reports and fixes are welcome.

## Updating the pinned versions

Versions are the exact ones that passed testing. To bump: edit
`requirements.in` or the `ARG`s in `Dockerfile`, regenerate the lockfile
(`uv pip compile requirements.in --generate-hashes --python-version 3.12
--python-platform x86_64-manylinux_2_28 -o requirements.txt`), rebuild, then run
`test/run.sh` (CI runs it too, and publishes the image from `main`). It checks the fallback logic against fake walls served inside the container (it still needs
internet for Camoufox's public IP lookup). It does
not prove a new version still gets past real walls: spot-check a few protected
pages before relying on it.
