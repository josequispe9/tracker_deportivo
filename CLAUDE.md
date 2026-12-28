# Tracker Deportivo

Personal sports activity tracker app for running, hiking, and trekking.

## Project Overview

A mobile app similar to Strava but focused on personal use (no social features). Key features:
- GPS tracking with high precision
- Photo/video capture during activities (geotagged)
- 2D/3D map visualization with beautiful rendering
- Generate shareable content for Instagram/social media
- Offline-first architecture
- External database for data analysis

## Tech Stack

- **Framework**: Flutter 3.x
- **State Management**: Riverpod with generators
- **Navigation**: GoRouter
- **Maps**: flutter_map (OpenStreetMap) - Mapbox for v2
- **GPS**: geolocator + flutter_background_geolocation
- **Local DB**: Isar
- **Media**: camera + photo_manager

## Project Structure

```
lib/
├── core/           # Shared utilities, theme, constants
├── features/       # Feature-based modules (activity, home, map, media)
├── data/           # Services, local DB, repositories
└── shared/         # Shared widgets
```

## Development Commands

```bash
# Generate code (freezed, isar, riverpod)
dart run build_runner build --delete-conflicting-outputs

# Run app
flutter run

# Run on specific device
flutter run -d <device_id>
```

## MVP Scope (v1)

- [x] Project structure
- [ ] GPS tracking (running, hiking, trekking)
- [ ] Photo capture during activity
- [ ] Local storage with Isar
- [ ] Basic map visualization
- [ ] Activity summary generation
- [ ] Android only

## Future Features (v2+)

- iOS support
- Cycling and swimming activities
- External sensors (Bluetooth LE)
- Mapbox 3D maps
- Cloud sync (Supabase)
- Video capture
- Advanced analytics

## Code Conventions

- Use Riverpod for state management
- Entities use Freezed for immutability
- Database collections have `Collection` suffix
- Screens are in `presentation/screens/`
- Business logic in `domain/usecases/`

## Testing

```bash
flutter test
```

## Building

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release
```
