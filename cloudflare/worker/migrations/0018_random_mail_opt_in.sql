-- Random mail must be an explicit choice made by each pilot.
-- Existing accounts are opted out until they enable this preference themselves.
UPDATE users SET accept_random_mail = 0 WHERE accept_random_mail <> 0;
