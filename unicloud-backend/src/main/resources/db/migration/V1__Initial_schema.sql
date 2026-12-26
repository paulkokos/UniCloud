-- V1: initial UniCloud schema.
--
-- Based on the former sql/init.sql, with these differences:
-- - Flyway creates the schemas "unicloud" (default) and "audit"
--   (spring.flyway.schemas), so this script does not create them.
-- - No extensions: gen_random_uuid() is built into PostgreSQL 13+.
-- - Status, provider and operation columns are VARCHAR with a CHECK
--   constraint instead of PostgreSQL ENUM types. The JPA entities map these
--   enums as strings (@Enumerated(EnumType.STRING)), and a VARCHAR column
--   accepts the string that Hibernate sends.
-- - No seeded users and no GRANT ... TO PUBLIC. The tables belong to the
--   database user that runs the migration.

-- Users
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    status VARCHAR(30) DEFAULT 'PENDING_VERIFICATION'
        CHECK (status IN ('ACTIVE', 'INACTIVE', 'SUSPENDED', 'PENDING_VERIFICATION')),
    email_verified BOOLEAN DEFAULT FALSE,
    email_verification_token VARCHAR(255),
    password_reset_token VARCHAR(255),
    password_reset_expires TIMESTAMP,
    last_login TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    version INTEGER DEFAULT 0
);

-- Cloud accounts
CREATE TABLE cloud_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider VARCHAR(30) NOT NULL
        CHECK (provider IN ('GOOGLE_DRIVE', 'ONEDRIVE', 'ICLOUD')),
    provider_user_id VARCHAR(255) NOT NULL,
    provider_email VARCHAR(255),
    account_name VARCHAR(255),
    access_token TEXT,
    refresh_token TEXT,
    token_expires_at TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,
    total_quota BIGINT DEFAULT 0,
    used_quota BIGINT DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, provider, provider_user_id)
);

-- Files
CREATE TABLE files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    cloud_account_id UUID NOT NULL REFERENCES cloud_accounts(id) ON DELETE CASCADE,
    provider_file_id VARCHAR(500) NOT NULL,
    file_name VARCHAR(500) NOT NULL,
    file_path VARCHAR(1000),
    mime_type VARCHAR(100),
    file_size BIGINT NOT NULL DEFAULT 0,
    checksum VARCHAR(64),
    is_folder BOOLEAN DEFAULT FALSE,
    parent_folder_id UUID REFERENCES files(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    provider_created_at TIMESTAMP,
    provider_updated_at TIMESTAMP,
    UNIQUE (cloud_account_id, provider_file_id)
);

-- File operations audit log
CREATE TABLE audit.file_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id),
    file_id UUID REFERENCES files(id),
    operation VARCHAR(20) NOT NULL
        CHECK (operation IN ('UPLOAD', 'DOWNLOAD', 'DELETE', 'VIEW', 'SHARE')),
    provider VARCHAR(30) NOT NULL
        CHECK (provider IN ('GOOGLE_DRIVE', 'ONEDRIVE', 'ICLOUD')),
    file_name VARCHAR(500),
    file_size BIGINT,
    ip_address INET,
    user_agent TEXT,
    status VARCHAR(20) NOT NULL, -- SUCCESS, FAILED, PENDING
    error_message TEXT,
    duration_ms INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- User sessions
CREATE TABLE user_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    session_token VARCHAR(255) UNIQUE NOT NULL,
    refresh_token VARCHAR(255) UNIQUE,
    ip_address INET,
    user_agent TEXT,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_accessed TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Application settings
CREATE TABLE app_settings (
    key VARCHAR(100) PRIMARY KEY,
    value TEXT,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indexes (UNIQUE columns already have an index)
CREATE INDEX idx_users_status ON users(status);
CREATE INDEX idx_users_created_at ON users(created_at);

CREATE INDEX idx_cloud_accounts_user_id ON cloud_accounts(user_id);
CREATE INDEX idx_cloud_accounts_provider ON cloud_accounts(provider);
CREATE INDEX idx_cloud_accounts_is_active ON cloud_accounts(is_active);

CREATE INDEX idx_files_user_id ON files(user_id);
CREATE INDEX idx_files_cloud_account_id ON files(cloud_account_id);
CREATE INDEX idx_files_file_name ON files(file_name);
CREATE INDEX idx_files_parent_folder_id ON files(parent_folder_id);
CREATE INDEX idx_files_is_folder ON files(is_folder);
CREATE INDEX idx_files_created_at ON files(created_at);

CREATE INDEX idx_file_operations_user_id ON audit.file_operations(user_id);
CREATE INDEX idx_file_operations_operation ON audit.file_operations(operation);
CREATE INDEX idx_file_operations_provider ON audit.file_operations(provider);
CREATE INDEX idx_file_operations_created_at ON audit.file_operations(created_at);
CREATE INDEX idx_file_operations_status ON audit.file_operations(status);

CREATE INDEX idx_user_sessions_user_id ON user_sessions(user_id);
CREATE INDEX idx_user_sessions_expires_at ON user_sessions(expires_at);

-- Keep updated_at current on every UPDATE
CREATE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_cloud_accounts_updated_at BEFORE UPDATE ON cloud_accounts
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_files_updated_at BEFORE UPDATE ON files
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_app_settings_updated_at BEFORE UPDATE ON app_settings
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Default application settings (configuration values, no credentials)
INSERT INTO app_settings (key, value, description) VALUES
    ('max_file_size', '104857600', 'Maximum file size in bytes (100MB)'),
    ('max_files_per_user', '10000', 'Maximum number of files per user'),
    ('session_timeout', '86400', 'Session timeout in seconds (24 hours)'),
    ('email_verification_required', 'true', 'Whether email verification is required'),
    ('maintenance_mode', 'false', 'Whether application is in maintenance mode');

-- Function bodies use schema-qualified table names: they run with the
-- caller's search_path, not with the one used by the migration.

-- Delete expired sessions; returns the number of deleted rows
CREATE FUNCTION cleanup_expired_sessions()
RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    DELETE FROM unicloud.user_sessions WHERE expires_at < CURRENT_TIMESTAMP;
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Storage statistics per provider for one user
CREATE FUNCTION get_user_storage_stats(user_uuid UUID)
RETURNS TABLE(
    provider VARCHAR,
    total_files BIGINT,
    total_size BIGINT,
    used_quota BIGINT,
    total_quota BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        ca.provider,
        COUNT(f.id) AS total_files,
        COALESCE(SUM(f.file_size), 0)::BIGINT AS total_size,
        ca.used_quota,
        ca.total_quota
    FROM unicloud.cloud_accounts ca
    LEFT JOIN unicloud.files f ON ca.id = f.cloud_account_id
    WHERE ca.user_id = user_uuid AND ca.is_active = true
    GROUP BY ca.provider, ca.used_quota, ca.total_quota;
END;
$$ LANGUAGE plpgsql;
