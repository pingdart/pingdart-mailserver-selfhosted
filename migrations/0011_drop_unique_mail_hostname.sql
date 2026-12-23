-- Allow multiple SaaS domains to share the centralized mail server hostname (e.g., mail.pingdart.com)
ALTER TABLE mail_domain_tls
    DROP INDEX uq_mail_domain_tls_hostname,
    ADD KEY ix_mail_domain_tls_hostname (mail_hostname);
