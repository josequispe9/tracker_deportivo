# Tracker Deportivo

Personal sports activity tracker app for running, hiking, and trekking.

## Project Overview

A mobile app similar to Strava but focused on personal use (no social features). Key features:
- GPS tracking with high precision
- Real-time pace, distance, and cadence (SPM)
- 3D map visualization with Mapbox
- Video generation with animated route
- Split tracking per kilometer
- Cloud sync with Supabase
- Android only (for now)

## Tech Stack

- **Framework**: Flutter 3.22.0
- **State Management**: Riverpod
- **Navigation**: GoRouter + Navigator.push
- **Maps**: Mapbox GL (mapbox_maps_flutter 2.3.0)
- **GPS**: geolocator
- **Cadence**: sensors_plus (accelerometer)
- **Local DB**: SQLite (sqflite)
- **Remote DB**: Supabase
- **Video**: Local Node.js server (Puppeteer + FFmpeg)

## Project Structure

```
lib/
├── core/
│   ├── constants/        # Secrets, Supabase config
│   ├── theme/            # App colors and theme
│   └── router/           # GoRouter config
├── features/
│   ├── activity/
│   │   └── presentation/
│   │       ├── providers/   # Activity state (Riverpod)
│   │       └── screens/     # Recording, Summary, Share
│   ├── history/
│   │   └── presentation/
│   │       └── screens/     # History list, Detail
│   └── home/
│       └── presentation/
│           └── screens/     # Home screen
└── data/
    └── services/
        ├── database_service.dart   # SQLite operations
        ├── location_service.dart   # GPS tracking
        ├── cadence_service.dart    # Accelerometer SPM
        ├── video_service.dart      # Video generation
        └── sync_service.dart       # Supabase sync
```

## Development Commands

```bash
# Run app (dev mode)
flutter run

# Build release APK (for testing disconnected)
flutter build apk --release && flutter install

# Check for errors
flutter analyze
```

## Video Service (Local)

The 3D video renderer runs locally:

```bash
cd video-service-local
npm install
node server.js
```

Then expose with ngrok:
```bash
ngrok http 3000
```

Update the URL in `lib/data/services/video_service.dart`.

## Environment Setup

1. Create `lib/core/constants/secrets.dart` (gitignored):
```dart
class Secrets {
  static const mapboxPublicToken = 'pk.xxx';
  static const supabaseUrl = 'https://xxx.supabase.co';
  static const supabaseAnonKey = 'eyJ...';
}
```

2. Create `android/gradle.properties` with:
```
MAPBOX_DOWNLOADS_TOKEN=sk.xxx
```

3. Create `android/app/src/main/res/values/strings.xml` with Mapbox public token.

## Database

**Local**: SQLite with tables `activities`, `track_points`, `splits`
**Remote**: Supabase PostgreSQL (project: oyqyuvcmdmthqskbgofc)

## Code Conventions

- State management with Riverpod providers
- Screens in `presentation/screens/`
- Services in `data/services/`
- No Freezed/code generation
- Dark theme with military/tactical aesthetic

## Building

```bash
# Android APK (release)
flutter build apk --release

# Install on device
flutter install
```
