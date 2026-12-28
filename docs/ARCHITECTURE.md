# Tracker Deportivo - Arquitectura

## Overview

App de tracking personal para running, hiking y trekking. Enfocada en:
- Registro preciso de actividades con GPS
- Captura de fotos/videos geoetiquetados
- Visualización en mapas 2D/3D
- Generación de contenido para compartir en redes
- Funcionamiento offline-first

## Stack Técnico

| Componente | Tecnología |
|------------|------------|
| Framework | Flutter 3.x |
| State Management | Riverpod + Generators |
| Navigation | GoRouter |
| Maps | flutter_map (OpenStreetMap) |
| GPS Tracking | geolocator + flutter_background_geolocation |
| Local DB | Isar |
| Media | camera + photo_manager |

## Estructura de Carpetas

```
lib/
├── core/                    # Código compartido
│   ├── constants/           # Constantes de la app
│   ├── theme/               # Tema y estilos
│   ├── utils/               # Utilidades generales
│   └── extensions/          # Extensions de Dart
│
├── features/                # Features por dominio
│   ├── activity/            # Feature principal de actividades
│   │   ├── data/
│   │   │   ├── datasources/ # Fuentes de datos (local/remote)
│   │   │   ├── models/      # DTOs y modelos de datos
│   │   │   └── repositories/# Implementación de repos
│   │   ├── domain/
│   │   │   ├── entities/    # Entidades de negocio
│   │   │   └── usecases/    # Casos de uso
│   │   └── presentation/
│   │       ├── providers/   # Riverpod providers
│   │       ├── screens/     # Pantallas
│   │       └── widgets/     # Widgets específicos
│   │
│   ├── home/                # Home/Dashboard
│   ├── map/                 # Visualización de mapas
│   └── media/               # Gestión de fotos/videos
│
├── data/                    # Servicios globales
│   ├── local/               # Configuración DB local
│   └── services/            # Servicios (GPS, permisos, etc)
│
└── shared/                  # Widgets compartidos
    └── widgets/
```

## Modelos de Datos

### Activity
```dart
class Activity {
  String id;
  ActivityType type;        // running, hiking, trekking
  DateTime startTime;
  DateTime? endTime;
  Duration duration;
  double distanceMeters;
  double? elevationGain;
  List<TrackPoint> trackPoints;
  List<ActivityMedia> media;
  String? description;
  ActivityStatus status;    // recording, paused, completed
}
```

### TrackPoint
```dart
class TrackPoint {
  String id;
  double latitude;
  double longitude;
  double? altitude;
  double? speed;
  double? accuracy;
  DateTime timestamp;
}
```

### ActivityMedia
```dart
class ActivityMedia {
  String id;
  MediaType type;           // photo, video
  String filePath;
  double latitude;
  double longitude;
  DateTime capturedAt;
  String? caption;
}
```

## Flujos Principales

### 1. Iniciar Actividad
```
Usuario toca "Start"
  → Solicitar permisos (GPS, cámara)
  → Crear Activity en estado "recording"
  → Iniciar servicio de GPS en background
  → Mostrar pantalla de tracking en vivo
```

### 2. Durante la Actividad
```
GPS Service emite ubicaciones
  → Agregar TrackPoint a Activity
  → Actualizar UI (distancia, tiempo, velocidad)
  → Guardar en DB local periódicamente

Usuario toma foto/video
  → Capturar media
  → Crear ActivityMedia con coordenadas actuales
  → Asociar a Activity
```

### 3. Finalizar Actividad
```
Usuario toca "Stop"
  → Detener GPS Service
  → Calcular estadísticas finales
  → Marcar Activity como "completed"
  → Mostrar resumen
  → Ofrecer generar contenido para compartir
```

## Consideraciones de Performance

### GPS Tracking
- Usar `flutter_background_geolocation` para tracking preciso en background
- Configurar distanceFilter y desiredAccuracy según tipo de actividad
- Running: alta frecuencia (5-10m)
- Hiking/Trekking: media frecuencia (15-25m)

### Batería
- Desactivar features no esenciales durante recording
- Usar colores oscuros en UI de tracking
- Comprimir datos antes de guardar

### Offline
- Toda la data se guarda primero en Isar (local)
- Tiles de mapa cacheados
- Sync con backend cuando hay conexión (futuro)

## Mapas

### Opción 1: flutter_map (Recomendada para MVP)
- Gratis, open source
- Usa tiles de OpenStreetMap
- Fácil de cachear para offline
- Sin 3D nativo (se puede simular con elevación)

### Opción 2: Mapbox GL (Para v2)
- Mapas 3D reales
- Mejor renderizado
- Requiere API key (capa gratis generosa)
- Más complejo de configurar

## Backend (Futuro)

Para análisis de datos posterior:
- **Supabase**: PostgreSQL + Storage + Auth
- Esquema sugerido en `/docs/database_schema.sql`
