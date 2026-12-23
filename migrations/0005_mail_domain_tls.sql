CREATE TABLE IF NOT EXISTS mail_domain_tls (
    domain_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL,
    mail_hostname VARCHAR(253) NOT NULL,
    ownership_token VARCHAR(128) NOT NULL,
    ownership_verified_at DATETIME NULL,
    dns_verified_at DATETIME NULL,
    tls_status VARCHAR(24) NOT NULL DEFAULT 'pending_verification',
    job_id VARCHAR(64) NULL,
    job_started_at DATETIME NULL,
    next_attempt_at DATETIME NULL,
    attempt_count INT NOT NULL DEFAULT 0,
    last_error VARCHAR(512) NULL,
    certificate_path VARCHAR(512) NULL,
    private_key_path VARCHAR(512) NULL,
    issuer VARCHAR(128) NULL,
    expires_at DATETIME NULL,
    renewal_alerted_at DATETIME NULL,
    created_at DATETIME NOT NULL,
    updated_at DATETIME NOT NULL,
    PRIMARY KEY (domain_id),
    UNIQUE KEY uq_mail_domain_tls_hostname (mail_hostname),
    KEY ix_mail_domain_tls_queue (tls_status, next_attempt_at),
    KEY ix_mail_domain_tls_tenant (tenant_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS mail_tls_acme_account (
    account_key VARCHAR(32) NOT NULL,
    credentials_enc TEXT NOT NULL,
    updated_at DATETIME NOT NULL,
    PRIMARY KEY (account_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS mail_tls_notifications (
    id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL,
    domain_id VARCHAR(64) NOT NULL,
    notification_type VARCHAR(32) NOT NULL,
    message VARCHAR(512) NOT NULL,
    dedupe_key VARCHAR(120) NOT NULL,
    created_at DATETIME NOT NULL,
    read_at DATETIME NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_mail_tls_notification_dedupe (tenant_id, dedupe_key),
    KEY ix_mail_tls_notification_inbox (tenant_id, created_at),
    KEY ix_mail_tls_notification_domain (domain_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO mail_domain_tls
    (domain_id, tenant_id, mail_hostname, ownership_token, tls_status, created_at, updated_at)
SELECT d.id,
       d.tenant_id,
       CONCAT('mail.', LOWER(TRIM(TRAILING '.' FROM d.domain_name))),
       LOWER(HEX(RANDOM_BYTES(32))),
       'pending_verification',
       UTC_TIMESTAMP(),
       UTC_TIMESTAMP()
FROM domain d
LEFT JOIN mail_domain_tls mt ON mt.domain_id = d.id
WHERE mt.domain_id IS NULL
  AND CHAR_LENGTH(d.domain_name) <= 248;
