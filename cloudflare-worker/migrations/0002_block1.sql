-- Migration 0002: Block 1 enhancements (device_id + active archive flag)
-- Run once on an existing D1 database:
-- npx wrangler d1 execute newsprovider-db --remote --file=./migrations/0002_block1.sql

ALTER TABLE articles ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1;
CREATE INDEX IF NOT EXISTS idx_articles_active_score
  ON articles (is_active, score DESC, published_at DESC);

ALTER TABLE user_signals ADD COLUMN device_id TEXT NOT NULL DEFAULT 'default';
CREATE INDEX IF NOT EXISTS idx_user_signals_device
  ON user_signals (device_id, processed);
