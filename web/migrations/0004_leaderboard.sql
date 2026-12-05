-- Signed-in players pick a public username for the leaderboard; it is unique ignoring case.
ALTER TABLE accounts ADD COLUMN username TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS accounts_username ON accounts(username COLLATE NOCASE);
-- Each save's leaderboard score, worked out from the save on every upload (web/score.mjs).
-- score_at is when the score last changed, so an earlier score ranks first in a tie.
ALTER TABLE saves ADD COLUMN score INTEGER;
ALTER TABLE saves ADD COLUMN stages INTEGER;
ALTER TABLE saves ADD COLUMN creatures INTEGER;
ALTER TABLE saves ADD COLUMN score_at INTEGER;
-- The scoring rules a score was worked out with; older ones are rescored when the leaderboard is read.
ALTER TABLE saves ADD COLUMN score_version INTEGER;
CREATE INDEX IF NOT EXISTS saves_score ON saves(score DESC, score_at);
