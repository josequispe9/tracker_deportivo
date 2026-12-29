import os
import tempfile
import subprocess
from io import BytesIO
from typing import List
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import staticmap
from PIL import Image, ImageDraw
from supabase import create_client
import uuid

app = FastAPI(title="Tracker Deportivo Video Service")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Supabase config from environment
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_SERVICE_KEY")

class TrackPoint(BaseModel):
    latitude: float
    longitude: float

class VideoRequest(BaseModel):
    track_points: List[TrackPoint]
    activity_type: str = "running"
    activity_id: str

class VideoResponse(BaseModel):
    video_url: str
    duration_seconds: float

@app.get("/health")
def health_check():
    return {"status": "ok"}

@app.post("/generate-video", response_model=VideoResponse)
async def generate_video(request: VideoRequest):
    if len(request.track_points) < 2:
        raise HTTPException(status_code=400, detail="Need at least 2 track points")

    if not SUPABASE_URL or not SUPABASE_KEY:
        raise HTTPException(status_code=500, detail="Supabase not configured")

    try:
        # Generate video frames
        frames = generate_frames(request.track_points, request.activity_type)

        # Compile video with FFmpeg
        video_path = compile_video(frames)

        # Upload to Supabase Storage
        video_url = upload_to_supabase(video_path, request.activity_id)

        # Cleanup
        os.remove(video_path)

        return VideoResponse(
            video_url=video_url,
            duration_seconds=len(frames) / 30.0  # 30 fps
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

def generate_frames(track_points: List[TrackPoint], activity_type: str) -> List[Image.Image]:
    """Generate frames showing the route being drawn progressively"""

    # Calculate bounds with padding
    lats = [p.latitude for p in track_points]
    lons = [p.longitude for p in track_points]
    min_lat, max_lat = min(lats), max(lats)
    min_lon, max_lon = min(lons), max(lons)

    # Add padding
    lat_pad = (max_lat - min_lat) * 0.15 or 0.001
    lon_pad = (max_lon - min_lon) * 0.15 or 0.001

    # Map settings
    width, height = 720, 1280  # Instagram story size

    # Activity colors
    colors = {
        "running": "#D4A84B",
        "hiking": "#8B9A6B",
    }
    line_color = colors.get(activity_type, "#D4A84B")

    frames = []
    total_points = len(track_points)

    # Generate ~90 frames (3 seconds at 30fps)
    num_frames = min(90, total_points)
    step = max(1, total_points // num_frames)

    for i in range(1, total_points + 1, step):
        # Create map
        m = staticmap.StaticMap(width, height, url_template="https://api.mapbox.com/styles/v1/mapbox/dark-v11/tiles/{z}/{x}/{y}@2x?access_token=" + os.getenv("MAPBOX_TOKEN", ""))

        # Draw route up to current point
        points_to_draw = track_points[:i]
        if len(points_to_draw) >= 2:
            coords = [(p.longitude, p.latitude) for p in points_to_draw]
            line = staticmap.Line(coords, line_color, 4)
            m.add_line(line)

        # Add start marker
        start = track_points[0]
        m.add_marker(staticmap.CircleMarker((start.longitude, start.latitude), "#8B9A6B", 12))

        # Add current position marker
        current = points_to_draw[-1]
        m.add_marker(staticmap.CircleMarker((current.longitude, current.latitude), "#4A90D9", 10))

        # Render frame
        try:
            img = m.render()
            frames.append(img)
        except Exception:
            # If map fails, create blank frame
            img = Image.new('RGB', (width, height), '#131311')
            frames.append(img)

    # Add a few static frames at the end
    for _ in range(15):
        frames.append(frames[-1].copy())

    return frames

def compile_video(frames: List[Image.Image]) -> str:
    """Compile frames into video using FFmpeg"""

    with tempfile.TemporaryDirectory() as tmpdir:
        # Save frames as images
        for i, frame in enumerate(frames):
            frame.save(os.path.join(tmpdir, f"frame_{i:04d}.png"))

        # Output video path
        output_path = tempfile.mktemp(suffix=".mp4")

        # Run FFmpeg
        cmd = [
            "ffmpeg", "-y",
            "-framerate", "30",
            "-i", os.path.join(tmpdir, "frame_%04d.png"),
            "-c:v", "libx264",
            "-pix_fmt", "yuv420p",
            "-preset", "fast",
            "-crf", "23",
            output_path
        ]

        subprocess.run(cmd, check=True, capture_output=True)

        return output_path

def upload_to_supabase(video_path: str, activity_id: str) -> str:
    """Upload video to Supabase Storage"""

    supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

    # Read video file
    with open(video_path, "rb") as f:
        video_data = f.read()

    # Upload to storage
    filename = f"videos/{activity_id}_{uuid.uuid4().hex[:8]}.mp4"

    supabase.storage.from_("activity-videos").upload(
        filename,
        video_data,
        {"content-type": "video/mp4"}
    )

    # Get public URL
    url = supabase.storage.from_("activity-videos").get_public_url(filename)

    return url

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=int(os.getenv("PORT", 8000)))
