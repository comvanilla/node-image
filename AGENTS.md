# AGENTS.md — node-image

Public repository: the build of a Node.js base image from the official binary, verified, on Debian 13 distroless,
built, tested, attested and published on GitHub Actions (`.github/workflows/build.yml`). Same model as
`comvanilla/nginx-image`.

- Changes only through pull requests; `main` is protected.
- The binary is pinned in `sources.lock` and verified before use (sha256 of the lock, and the PGP signature of the
  release's `SHASUMS256.txt`). A source that fails verification fails the build.
- The image carries the `node` binary and nothing else of the Node.js distribution: no npm, npx or corepack.
- Nothing secret here, and nothing about the applications or environments that use the image.
- Version bumps come from Renovate pull requests; never auto-merged.
- Code, file names and commit messages in English. Commits carry no agent co-author trailer.
