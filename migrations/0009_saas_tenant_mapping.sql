ALTER TABLE tenant
    ADD COLUMN saas_tenant_id VARCHAR(64) NULL AFTER organization_id,
    ADD UNIQUE KEY uq_tenant_saas_tenant_id (saas_tenant_id);
