FROM rust:1.100-alpine3.23 AS build
WORKDIR /build
COPY Cargo.toml Cargo.lock ./
RUN mkdir src && echo 'fn main() {}' > src/main.rs && cargo build --release --locked && rm -r src
COPY src src
RUN touch src/main.rs && cargo build --release --locked

FROM alpine:3.25
RUN apk add --no-cache tzdata
COPY --from=build /build/target/release/automations /usr/bin/automations
CMD ["/usr/bin/automations"]
