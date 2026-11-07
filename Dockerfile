# Multi-stage Dockerfile for RunAnalyzer (Flutter Web)
# Stage 1: Build & Test Environment
FROM ghcr.io/cirruslabs/flutter:stable AS dev-test

USER root

# Install fonts and fontconfig for crisp golden screenshot rendering
RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-roboto \
    fonts-dejavu-core \
    fontconfig \
    unzip \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Pre-cache flutter dependencies
COPY pubspec.yaml ./
RUN flutter pub get

# Copy full source tree
COPY . .

# Stage 2: Web Builder (Compiles Flutter Web release bundle)
FROM dev-test AS web-builder
RUN flutter build web --release

# Stage 3: Production Web Server
FROM nginx:alpine AS prod-web

COPY nginx.conf /etc/nginx/nginx.conf
COPY --from=web-builder /app/build/web /usr/share/nginx/html

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
