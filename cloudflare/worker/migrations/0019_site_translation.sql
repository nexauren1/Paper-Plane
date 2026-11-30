-- Cached public-site translations and per-IP minute buckets for the public translation endpoint.
CREATE TABLE IF NOT EXISTS website_translation_cache (
  translation_key TEXT PRIMARY KEY,
  target_language TEXT NOT NULL,
  translated_text TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

CREATE INDEX IF NOT EXISTS idx_website_translation_cache_created
  ON website_translation_cache(created_at DESC);

CREATE TABLE IF NOT EXISTS website_translation_rate_limits (
  ip_hash TEXT NOT NULL,
  minute_bucket INTEGER NOT NULL,
  request_count INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (ip_hash, minute_bucket)
);

CREATE INDEX IF NOT EXISTS idx_website_translation_rate_limits_bucket
  ON website_translation_rate_limits(minute_bucket);
