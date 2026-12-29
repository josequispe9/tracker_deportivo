#!/bin/bash
# Load environment variables from .env file and run Flutter

if [ -f .env ]; then
  export $(grep -v '^#' .env | xargs)
fi

flutter run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=MAPBOX_PUBLIC_TOKEN="$MAPBOX_PUBLIC_TOKEN" \
  "$@"
