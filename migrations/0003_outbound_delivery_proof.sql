-- Migration 0003: Outbound Delivery Proof
-- Permanent MySQL evidence of remote SMTP acceptance for crash recovery and deduplication

CREATE TABLE IF NOT EXISTS `outbound_delivery_proof` (
  `id` varchar(64) NOT NULL,
  `message_id` varchar(255) NOT NULL,
  `recipient` varchar(255) NOT NULL,
  `tenant_id` varchar(64) NOT NULL,
  `provider` varchar(64) NOT NULL,
  `remote_mx` varchar(255) NOT NULL,
  `smtp_response` text NOT NULL,
  `accepted_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `ix_delivery_proof_mid_rcpt` (`message_id`, `recipient`),
  KEY `ix_delivery_proof_tenant_id` (`tenant_id`),
  KEY `ix_delivery_proof_accepted_at` (`accepted_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Ensure email table has updated_at column for accurate lease-expiry and stale recovery tracking
ALTER TABLE `email` ADD COLUMN IF NOT EXISTS `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP;
