-- NewsProvider Cloudflare D1 Schema
-- Aligned with backend/models.py and lib/features/feed/domain/models/article.dart

CREATE TABLE IF NOT EXISTS articles (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  summary TEXT NOT NULL,
  content TEXT,
  url TEXT NOT NULL,
  image_url TEXT,
  published_at TEXT NOT NULL,
  source_name TEXT NOT NULL,
  source_icon_url TEXT,
  tags_json TEXT NOT NULL DEFAULT '[]',
  category TEXT NOT NULL DEFAULT 'general',
  is_hero INTEGER NOT NULL DEFAULT 0,
  is_breaking INTEGER NOT NULL DEFAULT 0,
  visual_quality REAL NOT NULL DEFAULT 0.0,
  has_valid_image INTEGER NOT NULL DEFAULT 0,
  image_extraction_level INTEGER NOT NULL DEFAULT 4,
  score REAL NOT NULL DEFAULT 0.0,
  semantic_similarity REAL NOT NULL DEFAULT 0.0,
  feed_bucket TEXT NOT NULL DEFAULT 'exploitation',
  discovered_by_query TEXT,
  updated_at TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1
);

CREATE INDEX IF NOT EXISTS idx_articles_score
  ON articles (score DESC, published_at DESC);

CREATE INDEX IF NOT EXISTS idx_articles_active_score
  ON articles (is_active, score DESC, published_at DESC);

CREATE INDEX IF NOT EXISTS idx_articles_category
  ON articles (category, score DESC);

CREATE TABLE IF NOT EXISTS user_signals (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  device_id TEXT NOT NULL DEFAULT 'default',
  signal_type TEXT NOT NULL DEFAULT 'interaction',
  article_id TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL DEFAULT '',
  summary TEXT NOT NULL DEFAULT '',
  event_type TEXT NOT NULL DEFAULT 'open',
  dwell_time_sec REAL NOT NULL DEFAULT 0.0,
  tags_json TEXT NOT NULL DEFAULT '[]',
  search_query TEXT,
  preferred_countries_json TEXT NOT NULL DEFAULT '[]',
  preferred_companies_json TEXT NOT NULL DEFAULT '[]',
  timestamp TEXT NOT NULL,
  processed INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_user_signals_processed
  ON user_signals (processed, timestamp ASC, id ASC);

CREATE INDEX IF NOT EXISTS idx_user_signals_device
  ON user_signals (device_id, processed);

CREATE TABLE IF NOT EXISTS feed_meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
