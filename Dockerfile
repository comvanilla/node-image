# syntax=docker/dockerfile:1
# Node.js from the official binary, verified (sha256 of sources.lock and the signed SHASUMS256.txt of the release).
# Fetch stage on Debian 13 (its packages are tools only); final stages on Debian 13 distroless without OpenSSL (Node
# carries its own), with only the node binary. Target `release` (default) has no shell; target `debug` is the same
# tree on the distroless debug base (busybox). Version: sources.lock.
ARG BUILDER=docker.io/library/debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
ARG BASE=gcr.io/distroless/base-nossl-debian13:nonroot@sha256:a6d287ece9070d33e24682f426e24c95f3ee30ca5a5ffc0826d6be87aba0441b
ARG BASE_DEBUG=gcr.io/distroless/base-nossl-debian13:debug-nonroot@sha256:139f1be87a8abe5365ea89793e5cddceb231c90b6688a97591ee4e6d3a555902

FROM ${BUILDER} AS build
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl gnupg gpgv xz-utils libstdc++6 libgcc-s1 libatomic1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY sources.lock ./
COPY keys/ keys/
COPY scripts/fetch-sources.sh scripts/
RUN scripts/fetch-sources.sh /src/dl
# Runtime tree: the binary alone (no npm, npx or corepack). libstdc++, libgcc_s and libatomic are not in the distroless base
# without OpenSSL: copy them with their package records, the way distroless records packages, so scanners still see
# their versions.
RUN set -eu; mkdir -p /out/usr/local/bin /out/usr/lib/x86_64-linux-gnu /out/var/lib/dpkg/status.d; \
    tar -xJf /src/dl/NODE.tar.xz -C /tmp --strip-components=1 --wildcards '*/bin/node'; \
    install -m 0755 /tmp/bin/node /out/usr/local/bin/node; \
    for pkg in libstdc++6 libgcc-s1 libatomic1; do \
      dpkg-query -s "$pkg" > "/out/var/lib/dpkg/status.d/$pkg"; \
      dpkg-query -L "$pkg" | grep -E '/lib/x86_64-linux-gnu/lib[^/]+\.so' | xargs -I{} cp -a {} /out/usr/lib/x86_64-linux-gnu/; \
    done

FROM ${BASE_DEBUG} AS debug
COPY --from=build /out/ /
USER 65532:65532
ENTRYPOINT ["/usr/local/bin/node"]

FROM ${BASE} AS release
COPY --from=build /out/ /
USER 65532:65532
ENTRYPOINT ["/usr/local/bin/node"]
