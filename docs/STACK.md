# Stack Completo - Tracker Deportivo

## Arquitectura General

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              DISPOSITIVO                                     │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                         Flutter App                                    │  │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │  │
│  │  │   Home      │  │  Recording  │  │   History   │  │   Detail    │  │  │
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
│  │  │  SQLite DB  │          │ GPS Service   │         │ Cadence Svc  │ │  │
│  │  │  (sqflite)  │          │ (geolocator)  │         │(accelerometer│ │  │
│  │  └──────┬──────┘          └───────────────┘         └──────────────┘ │  │
│  │         │                                                             │  │
│  └─────────┼─────────────────────────────────────────────────────────────┘  │
│            │                                                                 │
└────────────┼─────────────────────────────────────────────────────────────────┘
             │
             │  Sync cuando hay conexion
             ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              SUPABASE (Cloud)                                │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │                        PostgreSQL                                   │    │
│  │                                                                     │    │
│  │   • activities (id, type, duration, distance, cadence, etc)        │    │
│  │   • track_points (lat, lon, altitude, speed, timestamp)            │    │
│  │   • splits (km_number, time_seconds)                               │    │
│  │                                                                     │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│                        VIDEO SERVICE (Local)                                 │
│                                                                              │
│  ┌────────────────┐    ┌────────────────┐    ┌────────────────┐            │
│  │   Node.js      │    │    Puppeteer   │    │    FFmpeg      │            │
│  │   Express      │───▶│   + Mapbox GL  │───▶│   MP4 render   │            │
│  │                │    │   3D animation │    │                │            │
│  └────────────────┘    └────────────────┘    └────────────────┘            │
│         ▲                                                                    │
│         │ ngrok tunnel                                                       │
└─────────┼───────────────────────────────────────────────────────────────────┘
          │
    App envia track_points
```

## Stack por Capa

### 1. App Movil (Flutter)

| Componente | Libreria | Proposito |
|------------|----------|-----------|
| Framework | Flutter 3.22.0 | UI cross-platform |
| State | flutter_riverpod | Estado reactivo |
| Navigation | go_router | Rutas |
| Maps | mapbox_maps_flutter 2.3.0 | Mapas 3D |
| GPS | geolocator 11.0.0 | Ubicacion |
| Cadence | sensors_plus 4.0.0 | Accelerometro |
| DB Local | sqflite 2.3.0 | SQLite |
| Backend | supabase_flutter 2.5.0 | Cloud sync |
| HTTP | http 1.1.0 | Requests |
| Storage | path_provider 2.1.0 | Archivos |
| Wakelock | wakelock_plus 1.1.0 | Pantalla activa |
| Gallery | saver_gallery 3.0.6 | Guardar media |

### 2. Backend (Supabase)

| Componente | Servicio | Proposito |
|------------|----------|-----------|
| Database | PostgreSQL | Datos estructurados |
| Project ID | oyqyuvcmdmthqskbgofc | Identificador |

### 3. Video Service (Local)

| Componente | Uso |
|-------------|-----|
| Node.js + Express | Server HTTP |
| Puppeteer | Renderizar mapa animado |
| Mapbox GL JS | Mapa 3D en browser |
| FFmpeg | Generar MP4 |
| ngrok | Tunnel publico |

## Flujo de Generacion de Video

```
1. App envia POST /generate-video
   {
     track_points: [{lat, lon}, ...],
     activity_type: "running",
     duration_seconds: 1800,
     distance_meters: 5000
   }

2. Server genera HTML con Mapbox
   - Dibuja linea animada
   - Muestra stats (distancia, tiempo, pace)
   - Camara sigue la ruta en 3D

3. Puppeteer graba frames (30 FPS)

4. FFmpeg combina frames en MP4

5. Server devuelve URL del video
```

## Costos

### Supabase Free Tier
- 500 MB database
- 1 GB storage
- 2 GB bandwidth

### Mapbox
- 50,000 map loads/mes gratis
- Video service usa token en server local

### Video Service
- Corre en tu PC (gratis)
- Requiere Chrome/Chromium para Puppeteer
