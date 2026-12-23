BEGIN;
ALTER TABLE tactical_account ADD COLUMN IF NOT EXISTS email varchar(254);
CREATE UNIQUE INDEX IF NOT EXISTS tactical_email_unique ON tactical_account (lower(email)) WHERE email IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS tactical_nickname_unique ON tactical_account (lower(nickname));
COMMIT;
