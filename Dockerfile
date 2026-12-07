# Multi-stage Dockerfile for RunAnalyzer (Flutter Web)
# Stage 1: Base Flutter SDK (runs natively on $BUILDPLATFORM; Flutter Web output is arch-independent)
FROM --platform=$BUILDPLATFORM ghcr.io/cirruslabs/flutter:stable AS flutter-base

USER root

WORKDIR /app

# Pre-cache Flutter dependencies
COPY pubspec.yaml ./
RUN flutter pub get

# Stage 2: Development & Test Environment (includes fonts for crisp golden PNG rendering)
FROM flutter-base AS dev-test

RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-roboto \
    fonts-dejavu-core \
    fontconfig \
    unzip \
    && rm -rf /var/lib/apt/lists/*

COPY . .

# Stage 3: Web Builder (Compiles arch-independent Flutter Web release bundle with cache-busted static assets)
FROM flutter-base AS web-builder

COPY . .
RUN flutter build web --release

ARG BUILD_VERSION=""
RUN chmod +x scripts/cache-bust-web.sh \
    && BUILD_VERSION="${BUILD_VERSION}" scripts/cache-bust-web.sh build/web

# Stage 4: Production Web Server (Multi-arch: linux/amd64 & linux/arm64)
FROM nginx:alpine AS prod-web

COPY nginx.conf /etc/nginx/nginx.conf
COPY --from=web-builder /app/build/web /usr/share/nginx/html

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
