# Ability Foundry AAC Flutter Build System with FontAwesome Integration
# Professional build automation with automatic icon synchronization

.PHONY: help build build-release build-debug icons clean setup check-deps dev install test

# Default target
help:
	@echo "Ability Foundry AAC Build System"
	@echo "================================"
	@echo ""
	@echo "Available targets:"
	@echo "  build          - Build release APK with latest FontAwesome icons"
	@echo "  build-debug    - Build debug APK with icon sync"
	@echo "  build-release  - Build release APK with icon sync"
	@echo "  icons          - Fetch latest FontAwesome icons only"
	@echo "  clean          - Clean build artifacts and icon cache"
	@echo "  setup          - Initial project setup and dependencies"
	@echo "  check-deps     - Check required dependencies"
	@echo "  dev            - Start development server with hot reload"
	@echo "  install        - Install APK to connected device"
	@echo "  test           - Run all tests"
	@echo ""
	@echo "Environment variables:"
	@echo "  FORCE_ICON_UPDATE=1  - Force icon refresh regardless of cache"
	@echo "  SKIP_ICONS=1         - Skip icon fetching (build only)"

# Build targets with FontAwesome integration
build: build-release

build-release: check-deps
	@echo "🚀 Building release APK with FontAwesome sync..."
	@dart run tool/build_runner.dart build apk --release

build-debug: check-deps
	@echo "🚀 Building debug APK with FontAwesome sync..."
	@dart run tool/build_runner.dart build apk --debug

# iOS builds
build-ios: check-deps
	@echo "🚀 Building iOS with FontAwesome sync..."
	@dart run tool/build_runner.dart build ios

build-ios-release: check-deps
	@echo "🚀 Building iOS release with FontAwesome sync..."
	@dart run tool/build_runner.dart build ios --release

# FontAwesome icon management
icons: check-deps
	@echo "📥 Fetching latest FontAwesome icons..."
	@node scripts/fetch_fontawesome_metadata.js

# Development and testing
dev: check-deps
	@echo "🔥 Starting Flutter development server..."
	@flutter run --hot

test: check-deps
	@echo "🧪 Running Flutter tests..."
	@flutter test

# Maintenance targets
clean:
	@echo "🧹 Cleaning build artifacts and icon cache..."
	@flutter clean
	@rm -rf assets/icon_metadata.json
	@rm -rf assets/svgs/
	@echo "✅ Clean completed"

setup: check-deps
	@echo "⚙️ Setting up project dependencies..."
	@flutter pub get
	@echo "📥 Fetching initial FontAwesome icons..."
	@node scripts/fetch_fontawesome_metadata.js
	@echo "✅ Setup completed"

check-deps:
	@echo "🔍 Checking dependencies..."
	@command -v flutter >/dev/null 2>&1 || (echo "❌ Flutter not found. Please install Flutter SDK." && exit 1)
	@command -v dart >/dev/null 2>&1 || (echo "❌ Dart not found. Please install Dart SDK." && exit 1)
	@command -v node >/dev/null 2>&1 || (echo "❌ Node.js not found. Please install Node.js for FontAwesome integration." && exit 1)
	@echo "✅ All dependencies available"

# Installation and deployment
install: build-debug
	@echo "📱 Installing APK to connected device..."
	@flutter install

# Advanced build configurations
build-web: check-deps
	@echo "🌐 Building web version with FontAwesome sync..."
	@dart run tool/build_runner.dart build web

build-windows: check-deps
	@echo "🪟 Building Windows version with FontAwesome sync..."
	@dart run tool/build_runner.dart build windows

build-macos: check-deps
	@echo "🍎 Building macOS version with FontAwesome sync..."
	@dart run tool/build_runner.dart build macos

build-linux: check-deps
	@echo "🐧 Building Linux version with FontAwesome sync..."
	@dart run tool/build_runner.dart build linux

# CI/CD friendly targets
ci-build: check-deps
	@echo "🤖 CI Build with forced icon update..."
	@FORCE_ICON_UPDATE=1 dart run tool/build_runner.dart build apk --release

# Quick build without icon sync (for rapid iteration)
quick-build: check-deps
	@echo "⚡ Quick build without icon sync..."
	@SKIP_ICONS=1 dart run tool/build_runner.dart build apk --debug

# Direct flutter command with icon sync
flutter-build-ios: check-deps
	@echo "🍎 Building iOS with FontAwesome sync..."
	@dart run tool/build_runner.dart build ios

flutter-build-apk: check-deps
	@echo "🤖 Building APK with FontAwesome sync..."
	@dart run tool/build_runner.dart build apk --release

flutter-build-web: check-deps
	@echo "🌐 Building Web with FontAwesome sync..."
	@dart run tool/build_runner.dart build web