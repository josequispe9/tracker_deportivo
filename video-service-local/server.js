const express = require('express');
const puppeteer = require('puppeteer');
const cors = require('cors');
const { v4: uuidv4 } = require('uuid');
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const app = express();
app.use(cors());
app.use(express.json());

const MAPBOX_TOKEN = process.env.MAPBOX_TOKEN;
if (!MAPBOX_TOKEN) {
  console.error('MAPBOX_TOKEN environment variable required');
  process.exit(1);
}
const PORT = process.env.PORT || 3001;
const PUBLIC_URL = process.env.PUBLIC_URL || null;
const OUTPUT_DIR = path.join(__dirname, 'output');

if (!fs.existsSync(OUTPUT_DIR)) {
  fs.mkdirSync(OUTPUT_DIR, { recursive: true });
}

// Serve generated videos
app.use('/videos', express.static(OUTPUT_DIR));

app.get('/health', (req, res) => {
  res.json({ status: 'ok', renderer: '3d-local' });
});

app.post('/generate-video', async (req, res) => {
  const { track_points, activity_type, activity_id, duration_seconds, distance_meters } = req.body;

  if (!track_points || track_points.length < 2) {
    return res.status(400).json({ error: 'Need at least 2 track points' });
  }

  // Stats para el overlay
  const stats = {
    duration: duration_seconds || 0,
    distance: distance_meters || 0,
    type: activity_type || 'running'
  };

  const videoId = uuidv4().slice(0, 8);
  const framesDir = path.join(OUTPUT_DIR, `frames_${videoId}`);
  const videoPath = path.join(OUTPUT_DIR, `${activity_id}_${videoId}.mp4`);

  try {
    fs.mkdirSync(framesDir, { recursive: true });

    console.log(`Generating 3D video for ${track_points.length} points...`);

    // Generate frames with Puppeteer
    await generateFrames(track_points, activity_type, framesDir, MAPBOX_TOKEN, stats);

    // Compile video with FFmpeg
    console.log('Compiling video with FFmpeg...');
    execSync(
      `ffmpeg -y -framerate 30 -i "${framesDir}/frame_%04d.png" -c:v libx264 -pix_fmt yuv420p -preset fast -crf 23 "${videoPath}"`,
      { stdio: 'pipe' }
    );

    // Cleanup frames
    fs.rmSync(framesDir, { recursive: true, force: true });

    // Use PUBLIC_URL, or detect from request headers (ngrok sets x-forwarded-host)
    const baseUrl = PUBLIC_URL ||
      (req.headers['x-forwarded-proto'] && req.headers['x-forwarded-host']
        ? `${req.headers['x-forwarded-proto']}://${req.headers['x-forwarded-host']}`
        : `http://localhost:${PORT}`);

    const videoUrl = `${baseUrl}/videos/${path.basename(videoPath)}`;

    console.log(`Video generated: ${videoUrl}`);
    res.json({
      video_url: videoUrl,
      duration_seconds: 3.5,
      renderer: '3d-local'
    });

  } catch (error) {
    console.error('Error generating video:', error);
    fs.rmSync(framesDir, { recursive: true, force: true });
    res.status(500).json({ error: error.message });
  }
});

async function generateFrames(trackPoints, activityType, framesDir, mapboxToken, stats = {}) {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--disable-gpu']
  });

  const page = await browser.newPage();
  await page.setViewport({ width: 720, height: 1280 });

  // Calculate bounds
  const lats = trackPoints.map(p => p.latitude);
  const lons = trackPoints.map(p => p.longitude);
  const centerLat = (Math.min(...lats) + Math.max(...lats)) / 2;
  const centerLon = (Math.min(...lons) + Math.max(...lons)) / 2;

  // Activity colors
  const colors = {
    running: '#D4A84B',
    hiking: '#8B9A6B'
  };
  const lineColor = colors[activityType] || '#D4A84B';
  const activityIcon = activityType === 'hiking' ? '🥾' : '🏃';

  // Create HTML with Mapbox GL JS
  const html = generateMapHTML(trackPoints, centerLat, centerLon, lineColor, mapboxToken, stats, activityIcon);

  await page.setContent(html);

  // Wait for map to load
  await page.waitForFunction(() => window.mapLoaded === true, { timeout: 30000 });
  await page.waitForTimeout(1000);

  // Generate frames
  const totalFrames = 90; // 3 seconds at 30fps
  const pointsPerFrame = Math.max(1, Math.floor(trackPoints.length / totalFrames));

  for (let frame = 0; frame < totalFrames; frame++) {
    const pointIndex = Math.min(frame * pointsPerFrame, trackPoints.length - 1);
    const progress = (frame + 1) / totalFrames;

    // Update the route progress and stats
    await page.evaluate((idx, prog) => {
      window.updateRoute(idx);
      if (window.updateStats) window.updateStats(prog);
    }, pointIndex, progress);

    await page.waitForTimeout(50);

    // Capture frame
    const framePath = path.join(framesDir, `frame_${String(frame).padStart(4, '0')}.png`);
    await page.screenshot({ path: framePath });

    if (frame % 10 === 0) {
      console.log(`Frame ${frame}/${totalFrames}`);
    }
  }

  // Add static frames at the end
  for (let i = 0; i < 15; i++) {
    const framePath = path.join(framesDir, `frame_${String(totalFrames + i).padStart(4, '0')}.png`);
    await page.screenshot({ path: framePath });
  }

  await browser.close();
}

function generateMapHTML(trackPoints, centerLat, centerLon, lineColor, mapboxToken, stats = {}, activityIcon = '🏃') {
  const pointsJSON = JSON.stringify(trackPoints);
  const totalDuration = stats.duration || 0;
  const totalDistance = stats.distance || 0;

  return `
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <script src="https://api.mapbox.com/mapbox-gl-js/v3.0.1/mapbox-gl.js"></script>
  <link href="https://api.mapbox.com/mapbox-gl-js/v3.0.1/mapbox-gl.css" rel="stylesheet">
  <style>
    @import url('https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700&display=swap');
    body { margin: 0; padding: 0; font-family: 'Inter', sans-serif; }
    #map { width: 720px; height: 1280px; }

    #stats-overlay {
      position: absolute;
      bottom: 40px;
      left: 20px;
      right: 20px;
      background: rgba(0, 0, 0, 0.75);
      backdrop-filter: blur(10px);
      border-radius: 16px;
      padding: 20px;
      color: white;
    }

    .stats-header {
      display: flex;
      align-items: center;
      margin-bottom: 16px;
      padding-bottom: 12px;
      border-bottom: 1px solid rgba(255,255,255,0.2);
    }

    .activity-icon {
      font-size: 28px;
      margin-right: 12px;
    }

    .activity-type {
      font-size: 14px;
      text-transform: uppercase;
      letter-spacing: 2px;
      color: ${lineColor};
      font-weight: 600;
    }

    .stats-row {
      display: flex;
      justify-content: space-between;
    }

    .stat {
      text-align: center;
      flex: 1;
    }

    .stat-value {
      font-size: 32px;
      font-weight: 700;
      font-variant-numeric: tabular-nums;
    }

    .stat-label {
      font-size: 11px;
      text-transform: uppercase;
      letter-spacing: 1px;
      color: rgba(255,255,255,0.6);
      margin-top: 4px;
    }

    .stat-divider {
      width: 1px;
      background: rgba(255,255,255,0.2);
      margin: 0 10px;
    }

    #branding {
      position: absolute;
      top: 30px;
      left: 20px;
      right: 20px;
      display: flex;
      align-items: center;
    }

    .brand-dot {
      width: 10px;
      height: 10px;
      background: ${lineColor};
      border-radius: 50%;
      margin-right: 10px;
    }

    .brand-text {
      color: white;
      font-size: 12px;
      letter-spacing: 2px;
      text-transform: uppercase;
      text-shadow: 0 2px 4px rgba(0,0,0,0.5);
    }
  </style>
</head>
<body>
  <div id="map"></div>

  <div id="branding">
    <div class="brand-dot"></div>
    <span class="brand-text">Tracker Deportivo</span>
  </div>

  <div id="stats-overlay">
    <div class="stats-header">
      <span class="activity-icon">${activityIcon}</span>
      <span class="activity-type">${stats.type || 'running'}</span>
    </div>
    <div class="stats-row">
      <div class="stat">
        <div class="stat-value" id="distance">0.00</div>
        <div class="stat-label">KM</div>
      </div>
      <div class="stat-divider"></div>
      <div class="stat">
        <div class="stat-value" id="duration">00:00</div>
        <div class="stat-label">TIEMPO</div>
      </div>
      <div class="stat-divider"></div>
      <div class="stat">
        <div class="stat-value" id="pace">--:--</div>
        <div class="stat-label">/KM</div>
      </div>
    </div>
  </div>

  <script>
    mapboxgl.accessToken = '${mapboxToken}';

    const trackPoints = ${pointsJSON};
    const totalDuration = ${totalDuration};
    const totalDistance = ${totalDistance};
    let currentIndex = 0;
    window.mapLoaded = false;

    // Update stats overlay
    window.updateStats = function(progress) {
      const currentDist = (totalDistance * progress) / 1000;
      const currentTime = Math.floor(totalDuration * progress);

      // Distance
      document.getElementById('distance').textContent = currentDist.toFixed(2);

      // Duration
      const mins = Math.floor(currentTime / 60);
      const secs = currentTime % 60;
      document.getElementById('duration').textContent =
        mins.toString().padStart(2, '0') + ':' + secs.toString().padStart(2, '0');

      // Pace
      if (currentDist > 0.01) {
        const paceMinutes = (currentTime / 60) / currentDist;
        const paceMins = Math.floor(paceMinutes);
        const paceSecs = Math.round((paceMinutes - paceMins) * 60);
        document.getElementById('pace').textContent =
          paceMins + ':' + paceSecs.toString().padStart(2, '0');
      }
    };

    const map = new mapboxgl.Map({
      container: 'map',
      style: 'mapbox://styles/mapbox/outdoors-v12',
      center: [${centerLon}, ${centerLat}],
      zoom: 15,
      pitch: 60,
      bearing: 0,
      antialias: true
    });

    map.on('load', () => {
      // Add terrain
      map.addSource('mapbox-dem', {
        type: 'raster-dem',
        url: 'mapbox://mapbox.mapbox-terrain-dem-v1',
        tileSize: 512,
        maxzoom: 14
      });
      map.setTerrain({ source: 'mapbox-dem', exaggeration: 1.5 });

      // Add sky
      map.addLayer({
        id: 'sky',
        type: 'sky',
        paint: {
          'sky-type': 'atmosphere',
          'sky-atmosphere-sun': [0.0, 90.0],
          'sky-atmosphere-sun-intensity': 15
        }
      });

      // Add route source
      map.addSource('route', {
        type: 'geojson',
        data: {
          type: 'Feature',
          properties: {},
          geometry: {
            type: 'LineString',
            coordinates: []
          }
        }
      });

      // Add route layer
      map.addLayer({
        id: 'route',
        type: 'line',
        source: 'route',
        layout: {
          'line-join': 'round',
          'line-cap': 'round'
        },
        paint: {
          'line-color': '${lineColor}',
          'line-width': 5
        }
      });

      // Add start marker source
      map.addSource('start-point', {
        type: 'geojson',
        data: {
          type: 'Feature',
          geometry: {
            type: 'Point',
            coordinates: [trackPoints[0].longitude, trackPoints[0].latitude]
          }
        }
      });

      map.addLayer({
        id: 'start-point',
        type: 'circle',
        source: 'start-point',
        paint: {
          'circle-radius': 8,
          'circle-color': '#8B9A6B',
          'circle-stroke-width': 2,
          'circle-stroke-color': '#ffffff'
        }
      });

      // Add current position source
      map.addSource('current-point', {
        type: 'geojson',
        data: {
          type: 'Feature',
          geometry: {
            type: 'Point',
            coordinates: [trackPoints[0].longitude, trackPoints[0].latitude]
          }
        }
      });

      map.addLayer({
        id: 'current-point',
        type: 'circle',
        source: 'current-point',
        paint: {
          'circle-radius': 10,
          'circle-color': '#4A90D9',
          'circle-stroke-width': 3,
          'circle-stroke-color': '#ffffff'
        }
      });

      window.mapLoaded = true;
    });

    window.updateRoute = function(toIndex) {
      if (toIndex <= currentIndex) return;
      currentIndex = toIndex;

      const coords = trackPoints.slice(0, currentIndex + 1).map(p => [p.longitude, p.latitude]);

      map.getSource('route').setData({
        type: 'Feature',
        properties: {},
        geometry: {
          type: 'LineString',
          coordinates: coords
        }
      });

      const current = trackPoints[currentIndex];
      map.getSource('current-point').setData({
        type: 'Feature',
        geometry: {
          type: 'Point',
          coordinates: [current.longitude, current.latitude]
        }
      });

      // Smooth camera follow
      map.easeTo({
        center: [current.longitude, current.latitude],
        duration: 100
      });
    };
  </script>
</body>
</html>
`;
}

app.listen(PORT, () => {
  console.log(`3D Video Service running on http://localhost:${PORT}`);
  console.log(`Health check: http://localhost:${PORT}/health`);
});
