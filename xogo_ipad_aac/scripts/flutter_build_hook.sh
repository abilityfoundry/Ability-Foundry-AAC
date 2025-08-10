#!/bin/bash

# Flutter Build Hook with FontAwesome Integration
# This script automatically runs before any Flutter build to fetch latest icons

set -e  # Exit on any error

echo "🔧 Flutter Build Hook - FontAwesome Integration"
echo "=================================================="

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Check if we're in a Flutter project
if [ ! -f "$PROJECT_DIR/pubspec.yaml" ]; then
    echo "❌ Error: Not in a Flutter project directory"
    exit 1
fi

# Check if Node.js is available
if ! command -v node &> /dev/null; then
    echo "⚠️  Warning: Node.js not found. Skipping FontAwesome icon fetch."
    echo "   Install Node.js for automatic icon updates."
else
    echo "📥 Fetching latest FontAwesome icons..."
    
    # Change to project directory
    cd "$PROJECT_DIR"
    
    # Run the FontAwesome fetch script
    if [ -f "scripts/fetch_fontawesome_metadata.js" ]; then
        # Run with timeout to prevent hanging builds
        timeout 300s node scripts/fetch_fontawesome_metadata.js || {
            echo "⚠️  Warning: FontAwesome fetch failed or timed out. Continuing with cached icons."
        }
    else
        echo "⚠️  Warning: FontAwesome fetch script not found at scripts/fetch_fontawesome_metadata.js"
    fi
fi

echo "✅ Build hook completed - proceeding with Flutter build"