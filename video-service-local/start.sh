#!/bin/bash

# Start local 3D video service with ngrok tunnel

echo "=== Tracker Deportivo - 3D Video Service Local ==="
echo ""

# Check MAPBOX_TOKEN - read from secrets.dart if not set
if [ -z "$MAPBOX_TOKEN" ]; then
    SECRETS_FILE="../lib/core/constants/secrets.dart"
    if [ -f "$SECRETS_FILE" ]; then
        MAPBOX_TOKEN=$(grep "mapboxPublicToken" "$SECRETS_FILE" | grep -o "pk\.[^'\"]*")
        if [ -n "$MAPBOX_TOKEN" ]; then
            echo "Using token from secrets.dart"
        fi
    fi
fi

if [ -z "$MAPBOX_TOKEN" ]; then
    echo "Error: MAPBOX_TOKEN not set and not found in secrets.dart"
    echo "Run: export MAPBOX_TOKEN=your_token"
    exit 1
fi

# Check dependencies
if ! command -v node &> /dev/null; then
    echo "Error: Node.js not installed"
    exit 1
fi

if ! command -v ffmpeg &> /dev/null; then
    echo "Error: FFmpeg not installed. Install with: sudo apt install ffmpeg"
    exit 1
fi

if ! command -v ngrok &> /dev/null; then
    echo "Warning: ngrok not installed. Install from https://ngrok.com/download"
    echo "Running in local-only mode..."
    LOCAL_ONLY=true
fi

# Install dependencies if needed
if [ ! -d "node_modules" ]; then
    echo "Installing dependencies..."
    npm install
fi

# Start server with MAPBOX_TOKEN
echo "Starting 3D video server on port 3001..."
MAPBOX_TOKEN="$MAPBOX_TOKEN" node server.js &
SERVER_PID=$!

sleep 2

if [ "$LOCAL_ONLY" != "true" ]; then
    echo "Starting ngrok tunnel..."
    ngrok http 3001 --log=stdout > /dev/null &
    NGROK_PID=$!

    sleep 3

    # Get ngrok URL
    NGROK_URL=$(curl -s http://localhost:4040/api/tunnels | grep -o '"public_url":"https://[^"]*' | cut -d'"' -f4)

    if [ -n "$NGROK_URL" ]; then
        echo ""
        echo "==================================="
        echo "3D Video Service ready!"
        echo "Local:  http://localhost:3001"
        echo "Public: $NGROK_URL"
        echo "==================================="
        echo ""
        echo "Update video_service.dart with this URL:"
        echo "  static const String _localUrl = '$NGROK_URL';"
        echo ""
    else
        echo "ngrok tunnel failed to start"
    fi
fi

echo "Press Ctrl+C to stop"

# Handle shutdown
trap "kill $SERVER_PID 2>/dev/null; kill $NGROK_PID 2>/dev/null; exit" SIGINT SIGTERM

wait $SERVER_PID
