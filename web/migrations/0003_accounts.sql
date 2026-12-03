-- Accounts are identified by email, so Google and email-link sign-ins with one address share a save.
CREATE TABLE IF NOT EXISTS accounts (
    id TEXT PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL,
    save_key TEXT
);
-- Tokens are never stored, only their SHA-256.
CREATE TABLE IF NOT EXISTS sessions (
    key TEXT PRIMARY KEY,
    account_id TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    expires_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS email_links (
    key TEXT PRIMARY KEY,
    email TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS email_links_email ON email_links(email, created_at);
