-- Forward-only onboarding compatibility changes for MySQL 8.0.
-- This file is manually applied; the application does not run SQL migrations.
-- It never changes domain_subscriptions legacy integer references or creates
-- billing records.

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'is_primary'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN is_primary TINYINT(1) NOT NULL DEFAULT 0',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'brand_name'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN brand_name VARCHAR(255) NULL',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'logo_url'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN logo_url VARCHAR(512) NULL',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'catch_all_enabled'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN catch_all_enabled TINYINT(1) NOT NULL DEFAULT 0',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'catch_all_mailbox'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN catch_all_mailbox VARCHAR(255) NULL',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @column_exists = (
    SELECT COUNT(*)
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'domain' AND COLUMN_NAME = 'updated_at'
);
SET @ddl = IF(@column_exists = 0,
    'ALTER TABLE domain ADD COLUMN updated_at DATETIME NULL',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

UPDATE domain
SET updated_at = COALESCE(updated_at, created_at, UTC_TIMESTAMP())
WHERE updated_at IS NULL;

ALTER TABLE domain
    MODIFY COLUMN updated_at DATETIME NOT NULL
        DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP;

-- Preserve the exact old numeric workspace-subscription IDs before changing
-- their storage type. This is deliberately separate from domain_subscriptions,
-- whose legacy domain_id/domain_admin_id mappings require data-level review.
CREATE TABLE IF NOT EXISTS workspace_subscription_id_map (
    legacy_id VARCHAR(64) NOT NULL,
    current_id VARCHAR(64) NOT NULL,
    mapped_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (legacy_id),
    UNIQUE KEY uq_workspace_subscription_id_map_current (current_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET @subscription_id_type = (
    SELECT DATA_TYPE
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'workspace_subscriptions'
      AND COLUMN_NAME = 'id'
    LIMIT 1
);
SET @ddl = IF(@subscription_id_type IN ('tinyint', 'smallint', 'mediumint', 'int', 'bigint'),
    'INSERT INTO workspace_subscription_id_map (legacy_id, current_id)
     SELECT CAST(id AS CHAR), CAST(id AS CHAR) FROM workspace_subscriptions
     ON DUPLICATE KEY UPDATE current_id = VALUES(current_id)',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @ddl = IF(@subscription_id_type IN ('tinyint', 'smallint', 'mediumint', 'int', 'bigint'),
    'ALTER TABLE workspace_subscriptions MODIFY COLUMN id VARCHAR(64) NOT NULL',
    'SELECT 1');
PREPARE migration_stmt FROM @ddl;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

CREATE TABLE IF NOT EXISTS domain_subscriptions (
    id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL,
    domain_name VARCHAR(253) NOT NULL,
    billing_status VARCHAR(32) NOT NULL DEFAULT 'active',
    expires_at DATETIME NOT NULL,
    grace_ends_at DATETIME NOT NULL,
    suspension_ends_at DATETIME NOT NULL,
    admin_hold TINYINT(1) NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_domain_subscriptions_domain (domain_name),
    KEY ix_domain_subscriptions_tenant (tenant_id),
    KEY ix_domain_subscriptions_status (billing_status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_activation_tokens (
    token_hash CHAR(64) NOT NULL,
    user_id VARCHAR(64) NOT NULL,
    expires_at DATETIME NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    consumed_at DATETIME NULL,
    PRIMARY KEY (token_hash),
    KEY ix_user_activation_tokens_user (user_id),
    KEY ix_user_activation_tokens_expiry (expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
