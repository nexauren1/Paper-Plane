-- Allow direct Chat messages to be persisted while server-side moderation is retried.
-- Pending messages remain visible only to their sender; recipients see them after SAFE.
PRAGMA foreign_keys = OFF;

CREATE TABLE chat_messages_new (
  id TEXT PRIMARY KEY,
  conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_uid TEXT NOT NULL REFERENCES users(uid) ON DELETE CASCADE,
  message_text TEXT NOT NULL CHECK (length(message_text) BETWEEN 1 AND 1000),
  moderation_state TEXT NOT NULL DEFAULT 'SAFE'
    CHECK (moderation_state IN ('PENDING', 'SAFE', 'REVIEW', 'UNSAFE')),
  moderation_categories TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  message_language_tag TEXT NOT NULL DEFAULT 'pt',
  read_at TEXT
);

INSERT INTO chat_messages_new (
  id, conversation_id, sender_uid, message_text, moderation_state,
  created_at, message_language_tag, read_at
)
SELECT
  id, conversation_id, sender_uid, message_text, moderation_state,
  created_at, message_language_tag, read_at
FROM chat_messages;

CREATE TABLE chat_translations_new (
  message_id TEXT NOT NULL REFERENCES chat_messages_new(id) ON DELETE CASCADE,
  target_language TEXT NOT NULL,
  translated_text TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  PRIMARY KEY (message_id, target_language)
);

INSERT INTO chat_translations_new (
  message_id, target_language, translated_text, created_at
)
SELECT message_id, target_language, translated_text, created_at
FROM chat_translations;

DROP TABLE chat_translations;
DROP TABLE chat_messages;
ALTER TABLE chat_messages_new RENAME TO chat_messages;
ALTER TABLE chat_translations_new RENAME TO chat_translations;

CREATE INDEX idx_chat_messages_conversation_created
  ON chat_messages(conversation_id, created_at DESC);
CREATE INDEX idx_chat_messages_sender_created
  ON chat_messages(sender_uid, created_at DESC);
CREATE INDEX idx_chat_messages_read_receipts
  ON chat_messages(conversation_id, sender_uid, read_at, created_at DESC);
CREATE INDEX idx_chat_translations_message
  ON chat_translations(message_id, target_language);

PRAGMA foreign_keys = ON;
