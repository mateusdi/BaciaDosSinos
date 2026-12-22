BEGIN;
CREATE TABLE IF NOT EXISTS player (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    nickname text NOT NULL CHECK (length(trim(nickname)) BETWEEN 1 AND 32),
    level integer NOT NULL DEFAULT 1 CHECK (level > 0),
    experience bigint NOT NULL DEFAULT 0 CHECK (experience >= 0),
    status text NOT NULL DEFAULT 'active',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    last_login timestamptz
);
CREATE TABLE IF NOT EXISTS player_identity (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    player_id uuid NOT NULL REFERENCES player(id),
    provider text NOT NULL,
    provider_user_id text NOT NULL,
    email text,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(provider, provider_user_id)
);
CREATE INDEX IF NOT EXISTS identity_player_idx ON player_identity(player_id);
CREATE TABLE IF NOT EXISTS player_session (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    player_id uuid NOT NULL REFERENCES player(id),
    refresh_token_hash bytea NOT NULL UNIQUE,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL CHECK (expires_at > created_at),
    revoked_at timestamptz
);
CREATE INDEX IF NOT EXISTS session_player_idx ON player_session(player_id);
COMMIT;
