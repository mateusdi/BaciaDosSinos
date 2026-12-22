#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID == 0 ]]
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
dpkg --configure -a
apt-get update -o APT::Update::Error-Mode=any
apt-get install -y --no-install-recommends build-essential pkg-config libssl-dev libpq-dev postgresql-16 postgresql-client-16 rustup git ca-certificates
home=/srv/brgame
if ! id brgame >/dev/null 2>&1; then
    useradd --system --create-home --home-dir "$home" --shell /usr/sbin/nologin brgame
fi
[[ $(getent passwd brgame | cut -d: -f6) == "$home" ]]
install -d -o brgame -g brgame -m 750 "$home/project"
tar -cf - Cargo.toml .cargo/config.toml game-server/Cargo.toml game-server/src/main.rs database/migrations/0001_players.sql PROJECT.md .gitignore |
    runuser -u brgame -- tar -xf - -C "$home/project"
cd "$home/project"
as_game() { runuser -u brgame -- env HOME="$home" "$@"; }
as_postgres() { (cd / && runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -p "$port" -d postgres "$@"); }
systemctl enable --now postgresql
systemctl start postgresql@16-main
port=$(pg_lsclusters -h | awk '$1==16 && $2=="main" {print $3}')
[[ -n $port ]]
as_postgres <<'SQL'
SELECT 'CREATE ROLE brgame LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE'
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname='brgame') \gexec
SELECT 'CREATE DATABASE brgame OWNER brgame'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname='brgame') \gexec
SQL
as_game psql -X -p "$port" -v ON_ERROR_STOP=1 -d brgame -f database/migrations/0001_players.sql     -c "BEGIN; INSERT INTO player(nickname) VALUES ('smoke_test') RETURNING id; ROLLBACK;"
as_game rustup set profile minimal
as_game rustup default stable
as_game rustup component add rustfmt clippy
as_game rustc --version
as_game cargo fmt --check
as_game cargo clippy --workspace -- -D warnings
as_game cargo run -p game-server
echo "OK — Rust e PostgreSQL verificados. Banco brgame, usuário brgame, porta $port, projeto $PWD"
