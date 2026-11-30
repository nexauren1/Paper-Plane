-- Remove the standalone Quiz feature and its data model.
-- Preserve any previously earned Quiz XP in the normal reward ledger so existing
-- pilot progression is not reduced when the feature is removed.
INSERT OR IGNORE INTO pilot_reward_claims(uid, mission_key, xp, claimed_at)
SELECT uid, 'legacy_quiz_xp', SUM(xp_awarded), MAX(created_at)
FROM quiz_attempts
GROUP BY uid
HAVING SUM(xp_awarded) > 0;

DROP TABLE IF EXISTS quiz_attempts;
