-- The daily defense: each signed-in player's best score for a UTC day (web/daily.mjs).
-- `at` is when that best was set, so an earlier score ranks first in a tie.
CREATE TABLE IF NOT EXISTS daily_scores (
    day TEXT NOT NULL,
    account_id TEXT NOT NULL,
    score INTEGER NOT NULL,
    waves INTEGER NOT NULL,
    victory INTEGER NOT NULL,
    at INTEGER NOT NULL,
    PRIMARY KEY (day, account_id)
);
CREATE INDEX IF NOT EXISTS daily_scores_rank ON daily_scores(day, score DESC, at);
