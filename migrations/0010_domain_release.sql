ALTER TABLE user
    ADD COLUMN released_email VARCHAR(255) NULL AFTER email,
    ADD COLUMN is_domain_activation_pending TINYINT(1) NOT NULL DEFAULT 0 AFTER is_active;

CREATE TABLE IF NOT EXISTS domain_release_history (
    release_id VARCHAR(64) NOT NULL,
    saas_tenant_id VARCHAR(64) NOT NULL,
    rust_tenant_id VARCHAR(64) NOT NULL,
    domain_name VARCHAR(255) NOT NULL,
    prior_domain_id VARCHAR(64) NOT NULL,
    approved_by VARCHAR(100) NOT NULL,
    approval_reference VARCHAR(200) NOT NULL,
    released_at DATETIME NOT NULL,
    PRIMARY KEY (release_id),
    KEY ix_domain_release_history_domain (domain_name, released_at),
    KEY ix_domain_release_history_tenant (saas_tenant_id, released_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
