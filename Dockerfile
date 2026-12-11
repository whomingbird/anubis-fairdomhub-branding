# Builds the FAIRDOMHub-branded Anubis entirely inside Docker, so the host
# needs nothing but Git and Docker:
#
#   docker build -t anubis-fairdomhub:latest .

FROM node:22-bookworm AS build

# Go toolchain (go.mod needs 1.27.3 or later).
COPY --from=golang:1.27-bookworm /usr/local/go /usr/local/go

# Compression tools used by web/build.sh.
RUN apt-get update \
    && apt-get install -y --no-install-recommends brotli zstd \
    && rm -rf /var/lib/apt/lists/*

# Rust, for the WebAssembly proof-of-work modules.
RUN curl -sSf https://sh.rustup.rs \
    | sh -s -- -y --profile minimal --target wasm32-unknown-unknown

ENV PATH=/usr/local/go/bin:/root/.cargo/bin:/src/node_modules/.bin:$PATH

WORKDIR /src
COPY . .

# --ignore-scripts skips the git hook setup, which is not needed for a build.
RUN npm ci --ignore-scripts
RUN npm run assets

ARG VERSION=v1.29.0-fairdomhub
RUN CGO_ENABLED=0 go build -buildvcs=false \
    -ldflags "-s -w -X github.com/TecharoHQ/anubis.Version=${VERSION}" \
    -o /out/anubis ./cmd/anubis

FROM cgr.dev/chainguard/static
COPY --from=build /out/anubis /usr/local/bin/anubis
USER 1000
EXPOSE 8923
ENTRYPOINT ["/usr/local/bin/anubis"]
