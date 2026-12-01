-- One save per sync code. The code itself is never stored, only its SHA-256.
CREATE TABLE IF NOT EXISTS saves (
    key TEXT PRIMARY KEY,
    version INTEGER NOT NULL,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    save TEXT NOT NULL
);
