-- =============================================================================
-- TRACKER DEPORTIVO - Database Schema
-- PostgreSQL (Supabase compatible)
-- =============================================================================

-- Enable PostGIS for geographic queries
CREATE EXTENSION IF NOT EXISTS postgis;

-- =============================================================================
-- USERS (si en el futuro querés multi-usuario)
-- =============================================================================
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT UNIQUE,
    display_name TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================================================
-- ACTIVITIES
-- =============================================================================
CREATE TABLE activities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,

    -- Basic info
    type TEXT NOT NULL CHECK (type IN ('running', 'hiking', 'trekking', 'cycling', 'swimming')),
    title TEXT,
    description TEXT,

    -- Timestamps
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ,
    duration_seconds INTEGER NOT NULL DEFAULT 0,

    -- Distance & Speed
    distance_meters DOUBLE PRECISION NOT NULL DEFAULT 0,
    avg_speed_mps DOUBLE PRECISION,  -- meters per second
    max_speed_mps DOUBLE PRECISION,
    avg_pace_spkm DOUBLE PRECISION,  -- seconds per kilometer

    -- Elevation
    elevation_gain DOUBLE PRECISION,
    elevation_loss DOUBLE PRECISION,
    max_altitude DOUBLE PRECISION,
    min_altitude DOUBLE PRECISION,

    -- Bounding box (for quick map queries)
    bounds_north DOUBLE PRECISION,
    bounds_south DOUBLE PRECISION,
    bounds_east DOUBLE PRECISION,
    bounds_west DOUBLE PRECISION,

    -- Status
    status TEXT NOT NULL DEFAULT 'completed' CHECK (status IN ('recording', 'paused', 'completed', 'discarded')),

    -- Sync info
    device_id TEXT,
    local_id TEXT,  -- UUID from device
    synced_at TIMESTAMPTZ,

    -- Metadata
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_activities_user_id ON activities(user_id);
CREATE INDEX idx_activities_type ON activities(type);
CREATE INDEX idx_activities_start_time ON activities(start_time DESC);
CREATE INDEX idx_activities_status ON activities(status);

-- =============================================================================
-- TRACK POINTS (GPS data)
-- =============================================================================
CREATE TABLE track_points (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,

    -- Location
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    altitude DOUBLE PRECISION,

    -- PostGIS point for spatial queries
    location GEOGRAPHY(POINT, 4326),

    -- Motion data
    speed DOUBLE PRECISION,          -- m/s
    heading DOUBLE PRECISION,        -- degrees
    accuracy DOUBLE PRECISION,       -- meters

    -- Timestamp
    timestamp TIMESTAMPTZ NOT NULL,

    -- Sequence for ordering
    sequence INTEGER NOT NULL
);

CREATE INDEX idx_track_points_activity_id ON track_points(activity_id);
CREATE INDEX idx_track_points_timestamp ON track_points(timestamp);
CREATE INDEX idx_track_points_location ON track_points USING GIST(location);

-- Trigger to auto-generate location from lat/lng
CREATE OR REPLACE FUNCTION set_track_point_location()
RETURNS TRIGGER AS $$
BEGIN
    NEW.location = ST_SetSRID(ST_MakePoint(NEW.longitude, NEW.latitude), 4326)::geography;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_set_track_point_location
    BEFORE INSERT OR UPDATE ON track_points
    FOR EACH ROW
    EXECUTE FUNCTION set_track_point_location();

-- =============================================================================
-- ACTIVITY MEDIA (photos/videos)
-- =============================================================================
CREATE TABLE activity_media (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,

    -- Media info
    type TEXT NOT NULL CHECK (type IN ('photo', 'video')),
    file_path TEXT NOT NULL,         -- Path in storage bucket
    thumbnail_path TEXT,

    -- Location where media was captured
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    altitude DOUBLE PRECISION,
    location GEOGRAPHY(POINT, 4326),

    -- Metadata
    captured_at TIMESTAMPTZ NOT NULL,
    caption TEXT,
    duration_seconds INTEGER,        -- For videos
    file_size_bytes BIGINT,

    -- Sync info
    local_path TEXT,                 -- Original path on device
    uploaded_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_activity_media_activity_id ON activity_media(activity_id);
CREATE INDEX idx_activity_media_location ON activity_media USING GIST(location);

-- Same location trigger
CREATE TRIGGER trigger_set_media_location
    BEFORE INSERT OR UPDATE ON activity_media
    FOR EACH ROW
    EXECUTE FUNCTION set_track_point_location();

-- =============================================================================
-- ACTIVITY SPLITS (km/mile splits for analysis)
-- =============================================================================
CREATE TABLE activity_splits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,

    split_number INTEGER NOT NULL,       -- 1, 2, 3...
    distance_meters DOUBLE PRECISION NOT NULL,  -- Usually 1000 (1km)
    duration_seconds INTEGER NOT NULL,
    avg_pace_spkm DOUBLE PRECISION,
    elevation_change DOUBLE PRECISION,

    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_activity_splits_activity_id ON activity_splits(activity_id);

-- =============================================================================
-- VIEWS FOR ANALYTICS
-- =============================================================================

-- Weekly summary
CREATE VIEW weekly_summary AS
SELECT
    user_id,
    DATE_TRUNC('week', start_time) AS week_start,
    type,
    COUNT(*) AS activity_count,
    SUM(distance_meters) / 1000 AS total_distance_km,
    SUM(duration_seconds) / 3600.0 AS total_hours,
    AVG(distance_meters / NULLIF(duration_seconds, 0) * 3.6) AS avg_speed_kmh,
    SUM(elevation_gain) AS total_elevation_gain
FROM activities
WHERE status = 'completed'
GROUP BY user_id, DATE_TRUNC('week', start_time), type;

-- Monthly summary
CREATE VIEW monthly_summary AS
SELECT
    user_id,
    DATE_TRUNC('month', start_time) AS month_start,
    type,
    COUNT(*) AS activity_count,
    SUM(distance_meters) / 1000 AS total_distance_km,
    SUM(duration_seconds) / 3600.0 AS total_hours,
    SUM(elevation_gain) AS total_elevation_gain,
    MAX(distance_meters) / 1000 AS longest_activity_km,
    MAX(duration_seconds) / 60.0 AS longest_activity_min
FROM activities
WHERE status = 'completed'
GROUP BY user_id, DATE_TRUNC('month', start_time), type;

-- Personal records
CREATE VIEW personal_records AS
SELECT DISTINCT ON (user_id, type, record_type)
    user_id,
    type,
    record_type,
    activity_id,
    value,
    achieved_at
FROM (
    -- Longest distance
    SELECT
        user_id, type, 'longest_distance' AS record_type,
        id AS activity_id,
        distance_meters AS value,
        start_time AS achieved_at
    FROM activities WHERE status = 'completed'

    UNION ALL

    -- Longest duration
    SELECT
        user_id, type, 'longest_duration' AS record_type,
        id AS activity_id,
        duration_seconds::double precision AS value,
        start_time AS achieved_at
    FROM activities WHERE status = 'completed'

    UNION ALL

    -- Most elevation
    SELECT
        user_id, type, 'most_elevation' AS record_type,
        id AS activity_id,
        elevation_gain AS value,
        start_time AS achieved_at
    FROM activities WHERE status = 'completed' AND elevation_gain IS NOT NULL
) records
ORDER BY user_id, type, record_type, value DESC;

-- =============================================================================
-- FUNCTIONS FOR ANALYSIS
-- =============================================================================

-- Get activity track as GeoJSON LineString
CREATE OR REPLACE FUNCTION get_activity_track_geojson(p_activity_id UUID)
RETURNS JSON AS $$
SELECT json_build_object(
    'type', 'Feature',
    'properties', json_build_object(
        'activity_id', a.id,
        'type', a.type,
        'distance_km', a.distance_meters / 1000,
        'duration_min', a.duration_seconds / 60.0
    ),
    'geometry', ST_AsGeoJSON(
        ST_MakeLine(tp.location::geometry ORDER BY tp.sequence)
    )::json
)
FROM activities a
JOIN track_points tp ON tp.activity_id = a.id
WHERE a.id = p_activity_id
GROUP BY a.id;
$$ LANGUAGE sql;

-- Calculate pace zones for an activity
CREATE OR REPLACE FUNCTION get_pace_zones(p_activity_id UUID)
RETURNS TABLE(
    zone TEXT,
    time_seconds BIGINT,
    percentage NUMERIC
) AS $$
WITH pace_data AS (
    SELECT
        CASE
            WHEN speed IS NULL OR speed = 0 THEN 'stopped'
            WHEN 1000.0 / speed / 60 < 4 THEN 'sprint'      -- < 4:00/km
            WHEN 1000.0 / speed / 60 < 5 THEN 'fast'        -- 4:00-5:00/km
            WHEN 1000.0 / speed / 60 < 6 THEN 'moderate'    -- 5:00-6:00/km
            WHEN 1000.0 / speed / 60 < 7 THEN 'easy'        -- 6:00-7:00/km
            ELSE 'recovery'                                   -- > 7:00/km
        END AS zone,
        EXTRACT(EPOCH FROM (
            LEAD(timestamp) OVER (ORDER BY sequence) - timestamp
        ))::integer AS duration
    FROM track_points
    WHERE activity_id = p_activity_id
),
zone_totals AS (
    SELECT zone, SUM(duration) AS total_seconds
    FROM pace_data
    WHERE duration IS NOT NULL
    GROUP BY zone
),
grand_total AS (
    SELECT SUM(total_seconds) AS total FROM zone_totals
)
SELECT
    zt.zone,
    zt.total_seconds,
    ROUND((zt.total_seconds::numeric / gt.total) * 100, 1) AS percentage
FROM zone_totals zt, grand_total gt
ORDER BY
    CASE zt.zone
        WHEN 'sprint' THEN 1
        WHEN 'fast' THEN 2
        WHEN 'moderate' THEN 3
        WHEN 'easy' THEN 4
        WHEN 'recovery' THEN 5
        WHEN 'stopped' THEN 6
    END;
$$ LANGUAGE sql;
