# Tracker Deportivo - Arquitectura

## Overview

App de tracking personal para running, hiking y trekking. Enfocada en:
- Registro preciso de actividades con GPS
- Cadencia (SPM) con acelerómetro
- Visualizacion en mapas 3D con Mapbox
- Generacion de video animado con ruta
- Sincronizacion con Supabase

## Stack Tecnico

| Componente | Tecnologia |
|------------|------------|
| Framework | Flutter 3.22.0 |
| State Management | Riverpod |
| Navigation | GoRouter |
| Maps | Mapbox GL (mapbox_maps_flutter 2.3.0) |
| GPS Tracking | geolocator |
| Cadence | sensors_plus (accelerometer) |
| Local DB | SQLite (sqflite) |
| Remote DB | Supabase PostgreSQL |
| Video | Node.js + Puppeteer + FFmpeg |

## Estructura de Carpetas

```
lib/
├── core/
│   ├── constants/
│   │   ├── secrets.dart         # Tokens (gitignored)
│   │   └── supabase_config.dart # Supabase setup
│   ├── theme/
│   │   ├── app_colors.dart      # Paleta de colores
│   │   └── app_theme.dart       # ThemeData
│   └── router/
│       └── app_router.dart      # GoRouter config
│
├── features/
│   ├── activity/
│   │   └── presentation/
│   │       ├── providers/
│   │       │   └── activity_provider.dart  # Estado de grabacion
│   │       └── screens/
│   │           ├── recording_screen.dart   # Pantalla principal
│   │           ├── share_summary_screen.dart
│   │           └── activity_summary_screen.dart
│   │
│   ├── history/
│   │   └── presentation/
│   │       └── screens/
│   │           ├── history_screen.dart      # Lista de actividades
│   │           └── activity_detail_screen.dart
│   │
│   └── home/
│       └── presentation/
│           └── screens/
│               └── home_screen.dart         # Pantalla inicial
│
└── data/
    └── services/
        ├── database_service.dart   # SQLite CRUD
        ├── location_service.dart   # GPS + TrackPoints
        ├── cadence_service.dart    # Deteccion de pasos
        ├── video_service.dart      # Render de video
        └── sync_service.dart       # Upload a Supabase
```

## Modelos de Datos (SQLite)

### ActivityRecord
```dart
class ActivityRecord {
  String id;
  String type;           // 'running', 'hiking'
  String? title;
  String? description;
  DateTime startTime;
  DateTime endTime;
  int durationSeconds;
  double distanceMeters;
  double? avgSpeed;
  double? maxAltitude;
  double? minAltitude;
  int? avgCadence;       // SPM promedio
}
```

### TrackPoint
```dart
class TrackPoint {
  String id;
  String activityId;
  double latitude;
  double longitude;
  double? altitude;
  double? speed;
  double? accuracy;
  double? heading;
  DateTime timestamp;
  int sequence;
}
```

### SplitRecord
```dart
class SplitRecord {
  String activityId;
  int kmNumber;         // 1, 2, 3...
  int timeSeconds;      // Tiempo del km
}
```

## Flujos Principales

### 1. Iniciar Actividad
```
Usuario selecciona tipo (Running/Hiking)
  → Crear ActivityRecord en SQLite
  → Iniciar LocationService (GPS)
  → Iniciar CadenceService (accelerometer)
  → Mostrar RecordingScreen con mapa
```

### 2. Durante la Actividad
```
GPS emite ubicaciones cada ~3 segundos
  → Agregar TrackPoint a SQLite
  → Calcular distancia, pace, splits
  → Actualizar UI (distancia, tiempo, pace)
  → Dibujar linea en mapa

Accelerometer detecta pasos
  → Calcular SPM en ventana de 10s
  → Agregar a lista para promedio final
```

### 3. Finalizar Actividad
```
Usuario toca "Finalizar"
  → Detener GPS y accelerometer
  → Calcular estadisticas finales
  → Guardar avgCadence en ActivityRecord
  → Mostrar ShareSummaryScreen
  → Opcion de generar video
```

### 4. Generar Video
```
Usuario toca "Generar Video"
  → Enviar track_points al server local
  → Server renderiza con Puppeteer (Mapbox 3D)
  → FFmpeg genera MP4
  → Devuelve URL del video
  → Usuario puede descargar/compartir
```

## Consideraciones

### GPS
- Frecuencia: cada 3 segundos
- Filtro de accuracy: descarta puntos con >50m de error
- Calculo de pace: promedio movil de ultimos 10 puntos

### Cadencia (SPM)
- Detecta picos en magnitud del accelerometer
- Umbral: 11.5 m/s²
- Minimo 250ms entre pasos
- Ventana de 10 segundos para calcular SPM

### Splits
- Se registra el tiempo cada kilometro
- Visualizacion con barras horizontales
- Verde = mas rapido que promedio
- Amarillo = mas lento que promedio

### Offline
- Toda la data se guarda en SQLite local
- GPS funciona sin internet (satelite)
- Solo los tiles del mapa necesitan conexion
- Sync a Supabase cuando hay conexion
