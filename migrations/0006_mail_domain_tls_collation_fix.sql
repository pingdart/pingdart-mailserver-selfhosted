-- Align collation of mail_domain_tls and mail_tls_notifications with domain table (utf8mb4_unicode_ci)
-- to prevent MySQL 8 Illegal mix of collations (HY000: 1267) on JOIN / subquery operations.

ALTER TABLE mail_domain_tls CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
ALTER TABLE mail_tls_notifications CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
