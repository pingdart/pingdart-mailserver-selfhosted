-- Workspace outbound sending limits used for frontend-managed plans.

ALTER TABLE workspace_subscriptions
    ADD COLUMN sends_per_minute INT UNSIGNED NULL AFTER plan_id;

UPDATE workspace_subscriptions
SET sends_per_minute = CASE
    WHEN LOWER(plan_id) IN ('enterprise', 'unlimited', 'custom') THEN NULL
    WHEN LOWER(plan_id) IN ('advance', 'advanced', 'growth', 'professional') THEN 500
    ELSE 200
END
WHERE sends_per_minute IS NULL;
