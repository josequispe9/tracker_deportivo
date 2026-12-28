# Stack Completo - Tracker Deportivo

## Arquitectura General

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              DISPOSITIVO                                     │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                         Flutter App                                    │  │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │  │
│  │  │   Home      │  │  Recording  │  │   Detail    │  │    Map      │  │  │
│  │  │   Screen    │  │   Screen    │  │   Screen    │  │   Screen    │  │  │
│  │  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘  │  │
│  │         │                │                │                │          │  │
│  │         └────────────────┴────────────────┴────────────────┘          │  │
│  │                                   │                                    │  │
│  │                          ┌────────▼────────┐                          │  │
│  │                          │    Riverpod     │                          │  │
│  │                          │  State Mgmt     │                          │  │
│  │                          └────────┬────────┘                          │  │
│  │         ┌─────────────────────────┼─────────────────────────┐         │  │
│  │         │                         │                         │         │  │
│  │  ┌──────▼──────┐          ┌───────▼───────┐         ┌───────▼──────┐ │  │
│  │  │   Isar DB   │          │ GPS Service   │         │ Camera Svc   │ │  │
│  │  │  (Offline)  │          │ (Background)  │         │              │ │  │
│  │  └──────┬──────┘          └───────────────┘         └──────────────┘ │  │
│  │         │                                                             │  │
│  └─────────┼─────────────────────────────────────────────────────────────┘  │
│            │                                                                 │
└────────────┼─────────────────────────────────────────────────────────────────┘
             │
             │  Sync cuando hay conexión
             ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              SUPABASE (Cloud)                                │
│                                                                              │
│  ┌────────────────┐    ┌────────────────┐    ┌────────────────┐            │
│  │   PostgreSQL   │    │    Storage     │    │   Edge Funcs   │            │
│  │   + PostGIS    │    │  (Fotos/Video) │    │  (Opcional)    │            │
│  │                │    │                │    │                │            │
│  │  • activities  │    │  • /photos     │    │  • Generar     │            │
│  │  • track_points│    │  • /videos     │    │    thumbnails  │            │
│  │  • media       │    │  • /thumbnails │    │  • Procesar    │            │
│  │  • splits      │    │                │    │    GPX         │            │
│  └────────────────┘    └────────────────┘    └────────────────┘            │
│                                                                              │
└──────────────────────────────────┬───────────────────────────────────────────┘
                                   │
                                   │  SQL directo / API
                                   ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                           ANÁLISIS (Tu PC)                                   │
│                                                                              │
│  ┌────────────────┐    ┌────────────────┐    ┌────────────────┐            │
│  │    Python      │    │   Jupyter      │    │   Metabase/    │            │
│  │   + pandas     │    │   Notebooks    │    │   Grafana      │            │
│  │   + geopandas  │    │                │    │                │            │
│  └────────────────┘    └────────────────┘    └────────────────┘            │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Stack por Capa

### 1. App Móvil (Flutter)

| Componente | Librería | Propósito |
|------------|----------|-----------|
| Framework | Flutter 3.x | Cross-platform UI |
| State | flutter_riverpod | Estado reactivo |
| Navigation | go_router | Deep linking, routes |
| Maps | flutter_map | OSM tiles, track rendering |
| GPS | geolocator | Ubicación foreground |
| GPS Background | flutter_background_geolocation | Tracking sin matar batería |
| DB Local | Isar | NoSQL embebido, rápido |
| Camera | camera | Captura foto/video |
| Media | photo_manager | Acceso a galería |
| Storage | path_provider | Rutas de archivos |
| Code Gen | freezed, json_serializable | Modelos inmutables |

### 2. Backend (Supabase)

| Componente | Servicio | Propósito |
|------------|----------|-----------|
| Database | PostgreSQL 15 | Datos estructurados |
| Geo | PostGIS | Queries espaciales |
| Storage | Supabase Storage | Fotos y videos (S3 compatible) |
| Auth | Supabase Auth | Login (futuro) |
| Realtime | Supabase Realtime | Sync en vivo (futuro) |
| Functions | Edge Functions | Procesamiento server-side |

### 3. Análisis de Datos

| Herramienta | Uso |
|-------------|-----|
| Python + pandas | Análisis programático |
| geopandas + folium | Visualización geoespacial |
| Jupyter | Notebooks interactivos |
| Metabase / Grafana | Dashboards (opcional) |
| DBeaver | Cliente SQL visual |

## Generación de Contenido para Redes

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Activity   │────▶│   Renderer   │────▶│    Output    │
│    Data      │     │   Service    │     │              │
└──────────────┘     └──────────────┘     └──────────────┘
                            │
              ┌─────────────┼─────────────┐
              ▼             ▼             ▼
       ┌───────────┐ ┌───────────┐ ┌───────────┐
       │  Imagen   │ │   Video   │ │   Story   │
       │  Estática │ │  Animado  │ │  Format   │
       │           │ │           │ │  (9:16)   │
       └───────────┘ └───────────┘ └───────────┘
```

**Opciones de implementación:**

| Tipo | Librería Flutter | Alternativa |
|------|------------------|-------------|
| Imagen estática | CustomPainter + screenshot | Supabase Edge Function |
| Video animado | ffmpeg_kit_flutter | Remotion (server) |
| Mapa con track | flutter_map → imagen | Mapbox Static API |

## Flujo de Datos

```
1. DURANTE ACTIVIDAD
   GPS → TrackPoint → Isar (local) → UI update
   
2. AL FINALIZAR
   Activity + TrackPoints + Media → Isar
   
3. CON CONEXIÓN (async)
   Isar → Supabase PostgreSQL
   Fotos/Videos → Supabase Storage
   
4. ANÁLISIS
   PostgreSQL ← Python/SQL queries
```

## Costos Estimados

### Supabase Free Tier (suficiente para uso personal)
- 500 MB database
- 1 GB storage
- 2 GB bandwidth
- 50,000 monthly active users

### Si escalás (Pro $25/month)
- 8 GB database
- 100 GB storage
- 250 GB bandwidth

### Mapas
- OpenStreetMap: **Gratis** (flutter_map)
- Mapbox: 50,000 map loads/month gratis, después $0.60/1000

## Setup Supabase

1. Crear cuenta en [supabase.com](https://supabase.com)
2. Crear nuevo proyecto
3. Ir a SQL Editor → Ejecutar `database_schema.sql`
4. Ir a Storage → Crear buckets `photos` y `videos`
5. Copiar URL y anon key para la app

## Variables de Entorno (App)

```dart
// lib/core/constants/env.dart
class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xxx.supabase.co',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJ...',
  );
}
```

Correr con:
```bash
flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
```
