# Flutter development tasks for Tospino Agent.

run_device := if os() == "windows" { "windows" } else { if os() == "macos" { "macos" } else { "linux" } }
web_port := "8080"
app_version := shell("awk '/^version:/ {print $2; exit}' pubspec.yaml | cut -d+ -f1")

# List available recipes.
default:
    @just --list

# Install or refresh Flutter dependencies.
deps:
    flutter pub get

# Run the desktop app for the current host OS, or pass another Flutter device.
run device=run_device:
    flutter run -d {{ device }} --dart-define=APP_VERSION={{ app_version }}

# Run the Linux desktop app.
linux:
    flutter run -d linux --dart-define=APP_VERSION={{ app_version }}

# Run the macOS desktop app.
macos:
    flutter run -d macos --dart-define=APP_VERSION={{ app_version }}

# Run the Windows desktop app.
windows:
    flutter run -d windows --dart-define=APP_VERSION={{ app_version }}

# Install Debian/Ubuntu/Deepin Linux build dependencies.
linux-deps:
    sudo apt-get update
    sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev

# Run the app through Flutter's web server.
web port=web_port:
    flutter run -d web-server --wasm --no-deprecated-js-interop --web-hostname 0.0.0.0 --web-port {{ port }} --dart-define=APP_VERSION={{ app_version }}

# Format Dart source and tests.
format:
    dart format lib test

# Verify Dart formatting without modifying files.
format-check:
    dart format --output=none --set-exit-if-changed lib test

# Run Flutter static analysis.
analyze: deps
    flutter analyze --fatal-infos

# Run all Flutter tests.
test: deps
    flutter test

# Run the browser-only WebAssembly compatibility tests.
test-web: deps
    flutter test test/material_ingest_web_test.dart --platform chrome --wasm

# Run formatting, analysis, and tests.
check: format-check analyze test

# Build the desktop bundle for the current host OS.
build: deps
    flutter build {{ run_device }} --release --build-name={{ app_version }} --dart-define=APP_VERSION={{ app_version }}

# Build the Linux desktop bundle.
build-linux: deps
    flutter build linux --release --build-name={{ app_version }} --dart-define=APP_VERSION={{ app_version }}

# Build the macOS desktop bundle.
build-macos: deps
    flutter build macos --release --build-name={{ app_version }} --dart-define=APP_VERSION={{ app_version }}

# Build the Windows desktop bundle.
build-windows: deps
    flutter build windows --release --build-name={{ app_version }} --dart-define=APP_VERSION={{ app_version }}

# Build the production Web bundle.
build-web: deps
    flutter build web --wasm --web-content-hash --no-deprecated-js-interop --release --build-name={{ app_version }} --dart-define=APP_VERSION={{ app_version }}
    bash tool/verify_web_build.sh build/web

# Build and serve the production bundle locally.
preview port=web_port: build-web
    cd build/web && python3 -m http.server {{ port }}

# Run the full local CI pipeline.
ci: check build-web

# Show the installed Flutter environment.
doctor:
    flutter doctor -v

# Check for outdated dependencies.
outdated:
    flutter pub outdated

# Upgrade dependencies within the declared constraints.
upgrade:
    flutter pub upgrade

# Remove generated Flutter build artifacts.
clean:
    flutter clean
