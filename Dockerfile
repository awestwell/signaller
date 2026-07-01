# Dockerfile for the Mira signalling server (mira-screen-share/signaller).
#
# Place this at the ROOT of your `signaller` checkout as `Dockerfile`, then:
#     docker build -t mira_signaller .
#     docker run --rm -p 8080:8080 mira_signaller

# ---- base: toolchain + musl target -----------------------------------------
FROM rust:1-alpine AS base
RUN apk add --no-cache musl-dev
RUN cargo install cargo-chef --locked
WORKDIR /app
ENV CARGO_TARGET=x86_64-unknown-linux-musl

# ---- planner: capture the dependency graph ---------------------------------
FROM base AS planner
COPY . .
RUN cargo chef prepare --recipe-path recipe.json

# ---- builder: cook deps (cached), then build the app -----------------------
FROM base AS builder
COPY --from=planner /app/recipe.json recipe.json
# This layer is cached and only re-runs when Cargo.toml / Cargo.lock change.
RUN cargo chef cook --release --target "$CARGO_TARGET" --recipe-path recipe.json
COPY . .
RUN cargo build --release --target "$CARGO_TARGET" --bin signaller \
    && cp "target/$CARGO_TARGET/release/signaller" /signaller

# ---- runtime: distroless static base ---------------------------------------
# cgr.dev/chainguard/static ships CA certs (SSL_CERT_FILE) + tzdata, nothing else.
FROM cgr.dev/chainguard/static:latest
COPY --from=builder /signaller /signaller
# The server binds a port for WebSocket signalling; adjust to your config.
EXPOSE 8080
ENTRYPOINT ["/signaller"]