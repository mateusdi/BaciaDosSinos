BEGIN;
CREATE TABLE IF NOT EXISTS tactical_account (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 nickname varchar(24) NOT NULL,
 identity_key text UNIQUE NOT NULL,
 password_hash text,
 kills bigint NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS tactical_leaders ON tactical_account(kills DESC, nickname);
COMMIT;
