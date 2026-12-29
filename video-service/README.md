# Video Service - Tracker Deportivo

Microservicio para generar videos animados de rutas GPS.

## Deploy en Railway

1. Crear cuenta en [railway.app](https://railway.app)
2. Crear nuevo proyecto desde GitHub
3. Seleccionar la carpeta `video-service`
4. Agregar variables de entorno:
   - `SUPABASE_URL` - URL de tu proyecto Supabase
   - `SUPABASE_SERVICE_KEY` - Service role key (no la anon key)
   - `MAPBOX_TOKEN` - Tu token público de Mapbox

5. Railway detecta el Dockerfile y hace deploy automático

## Crear bucket en Supabase

Ejecutar en SQL Editor de Supabase:

```sql
-- Crear bucket para videos
INSERT INTO storage.buckets (id, name, public)
VALUES ('activity-videos', 'activity-videos', true);

-- Permitir lectura pública
CREATE POLICY "Public read access"
ON storage.objects FOR SELECT
USING (bucket_id = 'activity-videos');

-- Permitir escritura desde el service role
CREATE POLICY "Service write access"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id = 'activity-videos');
```

## Endpoints

### GET /health
Health check

### POST /generate-video
Genera video animado de la ruta.

Request:
```json
{
  "track_points": [
    {"latitude": -34.6037, "longitude": -58.3816},
    {"latitude": -34.6038, "longitude": -58.3817}
  ],
  "activity_type": "running",
  "activity_id": "uuid-de-la-actividad"
}
```

Response:
```json
{
  "video_url": "https://xxx.supabase.co/storage/v1/object/public/activity-videos/...",
  "duration_seconds": 3.5
}
```

## Desarrollo local

```bash
cd video-service
pip install -r requirements.txt
export SUPABASE_URL=...
export SUPABASE_SERVICE_KEY=...
export MAPBOX_TOKEN=...
python main.py
```
