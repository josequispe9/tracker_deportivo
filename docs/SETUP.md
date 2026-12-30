# Setup Guide

## Prerequisites

1. **Flutter SDK 3.22+**
   ```bash
   sudo snap install flutter --classic
   flutter doctor
   ```

2. **Android Studio**
   ```bash
   sudo snap install android-studio --classic
   ```
   - Install Flutter plugin (Settings → Plugins → Flutter)

3. **Node.js 18+** (para video service)
   ```bash
   sudo apt install nodejs npm
   ```

4. **FFmpeg** (para video service)
   ```bash
   sudo apt install ffmpeg
   ```

5. **Accept licenses**
   ```bash
   flutter doctor --android-licenses
   ```

## Project Setup

### 1. Clonar y obtener dependencias

```bash
cd /home/josequispe/Desktop/github/tracker_deportivo
flutter pub get
```

### 2. Configurar secrets

Crear `lib/core/constants/secrets.dart`:
```dart
class Secrets {
  static const mapboxPublicToken = 'pk.eyJ1...';  // Tu token publico
  static const supabaseUrl = 'https://oyqyuvcmdmthqskbgofc.supabase.co';
  static const supabaseAnonKey = 'eyJ...';  // Tu anon key
}
```

### 3. Configurar Mapbox para Android

Crear `android/gradle.properties`:
```properties
MAPBOX_DOWNLOADS_TOKEN=sk.eyJ1...  # Tu token secreto de Mapbox
```

Crear `android/app/src/main/res/values/strings.xml`:
```xml
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="mapbox_access_token">pk.eyJ1...</string>
</resources>
```

### 4. Verificar setup

```bash
flutter doctor
flutter analyze
```

## Running the App

### Development (conectado)

```bash
flutter run
```

### Release (para testing desconectado)

```bash
flutter build apk --release
flutter install
```

## Video Service Setup

### 1. Instalar dependencias

```bash
cd video-service-local
npm install
```

### 2. Configurar Mapbox token

Editar `video-service-local/server.js` y agregar tu token de Mapbox.

### 3. Correr el server

```bash
node server.js
```

Server corre en `http://localhost:3000`

### 4. Exponer con ngrok

```bash
ngrok http 3000
```

Copiar la URL (ej: `https://abc123.ngrok-free.dev`) y actualizar en:
`lib/data/services/video_service.dart`

## Android Permissions

Ya configuradas en `AndroidManifest.xml`:
- ACCESS_FINE_LOCATION
- ACCESS_COARSE_LOCATION
- FOREGROUND_SERVICE
- FOREGROUND_SERVICE_LOCATION
- WAKE_LOCK
- INTERNET

## Troubleshooting

### "No connected devices"
```bash
adb devices  # Verificar conexion USB
flutter devices
```

### Build errors
```bash
flutter clean
flutter pub get
flutter run
```

### Video service no conecta
1. Verificar que el server este corriendo (`node server.js`)
2. Verificar ngrok URL actualizada en `video_service.dart`
3. Verificar que el telefono tenga internet

### Mapa no carga
1. Verificar token de Mapbox en `strings.xml`
2. Verificar MAPBOX_DOWNLOADS_TOKEN en `gradle.properties`
3. Limpiar y recompilar: `flutter clean && flutter run`
