CREATE TABLE IF NOT EXISTS runs (
    id TEXT PRIMARY KEY,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    build TEXT NOT NULL,
    stage TEXT NOT NULL,
    local_run TEXT NOT NULL,
    game_version TEXT NOT NULL,
    data_hash TEXT NOT NULL,
    event_count INTEGER NOT NULL,
    ticks INTEGER NOT NULL,
    waves INTEGER NOT NULL,
    victory INTEGER,
    complete INTEGER NOT NULL,
    truncated INTEGER NOT NULL,
    log TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS runs_created_at ON runs(created_at);
