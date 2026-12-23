-- ============================================================
-- Migration: 0002_workspace_subscriptions
-- Purpose:   Create workspace-level subscription tracking table
--            required by billing_service::get_workspace_outbound_access().
--            Missing this table causes SMTP to reject all outbound
--            email with error 1146 (42S02).
-- Created:   2026-10-29
-- ============================================================

CREATE TABLE IF NOT EXISTS workspace_subscriptions (
    id              VARCHAR(64)     NOT NULL,
    workspace_id    VARCHAR(64)     NOT NULL,

    -- Plan identifier: 'free' | 'starter' | 'growth' | 'enterprise'
    plan_id         VARCHAR(64)     NOT NULL DEFAULT 'free',

    -- Subscription window (NULL for free / unmanaged plans)
    period_start    DATETIME(3)     NULL,
    period_end      DATETIME(3)     NULL,

    -- Stripe / payment provider reference (optional)
    stripe_sub_id   VARCHAR(255)    NULL,
    stripe_cus_id   VARCHAR(255)    NULL,

    -- Lifecycle
    status          ENUM('active','past_due','canceled','trialing','paused')
                                    NOT NULL DEFAULT 'active',
    canceled_at     DATETIME(3)     NULL,
    trial_end       DATETIME(3)     NULL,

    created_at      DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    updated_at      DATETIME(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
                                    ON UPDATE CURRENT_TIMESTAMP(3),

    PRIMARY KEY (id),
    UNIQUE  KEY uq_workspace_subscriptions_workspace (workspace_id),
    INDEX   ix_workspace_subscriptions_plan   (plan_id),
    INDEX   ix_workspace_subscriptions_status (status),
    INDEX   ix_workspace_subscriptions_period (period_end)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Workspace-level billing subscription records (MailForge)';

-- ============================================================
-- Seed: backfill every existing workspace with a free plan so
-- that get_workspace_outbound_access() returns a row immediately
-- after migration (preventing the "untracked" path from being
-- evaluated as a subscription miss on the SMTP server).
-- ============================================================
INSERT IGNORE INTO workspace_subscriptions (id, workspace_id, plan_id, status)
SELECT
    CONCAT('ws_sub_', t.id)   AS id,
    t.id                      AS workspace_id,
    'free'                    AS plan_id,
    'active'                  AS status
FROM tenant t;
