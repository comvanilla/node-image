# node-image

Node.js from the official binary of nodejs.org, verified, on Debian 13 distroless, running as uid/gid 65532. The image
carries the `node` binary alone: no shell, no package manager, no npm.

- `sources.lock`: the Node.js version, URL and sha256 (release keys of the Node.js project in `keys/`).
- `Dockerfile`: fetches and verifies on Debian 13, keeps only the binary and the three libraries it needs that the base
  lacks (`libstdc++`, `libgcc_s`, `libatomic`, with their package records). Target `release` (default) is the image to
  run; target `debug` is the same tree on the distroless debug base (busybox shell), published as `<tag>-debug`.
- `ci/test.sh <image> <debug-image>`: the proofs every build must pass.
- Releases: `images.env` (the image references by digest) and `SHA256SUMS`, attested by `build.yml` on `main`.
- `build.yml`: job `test` (every pull request and `main`, read-only token), job `refresh` (Renovate branches only,
  writes the refreshed sha256), job `release` (`main` only: GHCR, attestations, release). Actions pinned by SHA.
- `main` is protected: changes through pull requests, with the `test` check required.

Use it as the final stage of an application image, by digest:

```dockerfile
FROM ghcr.io/comvanilla/node:<tag>@sha256:<digest>
COPY --from=build --chown=65532:65532 /app /app
WORKDIR /app
CMD ["dist/main.js"]
```

The entrypoint is `/usr/local/bin/node`: `CMD` carries the script and its arguments. Build stages use the official
`node` image of the same version.

Verify a release: `gh attestation verify SHA256SUMS -R comvanilla/node-image --signer-workflow
comvanilla/node-image/.github/workflows/build.yml --source-ref refs/heads/main`.
