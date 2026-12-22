#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID == 0 ]]
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
dpkg --configure -a
apt-get update -o APT::Update::Error-Mode=any
apt-get install -y --no-install-recommends postgresql-16 postgresql-client-16
migration="$PWD/database/migrations/0001_players.sql"
cd /
home=/srv/brgame
if ! id brgame >/dev/null 2>&1; then
    useradd --system --create-home --home-dir "$home" --shell /usr/sbin/nologin brgame
fi
[[ $(getent passwd brgame | cut -d: -f6) == "$home" ]]
as_game() { runuser -u brgame -- env HOME="$home" "$@"; }
as_postgres() { (cd / && runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -p "$port" -d postgres "$@"); }
systemctl enable --now postgresql
config=/etc/postgresql/16/main/conf.d/90-brgame.conf
if [[ ! -e "$config" ]]; then
    cat > "$config" <<'EOF'
shared_buffers = 64MB
work_mem = 1MB
maintenance_work_mem = 32MB
max_connections = 25
EOF
    systemctl restart postgresql@16-main
else
    systemctl start postgresql@16-main
fi
port=$(pg_lsclusters -h | awk '$1==16 && $2=="main" {print $3}')
[[ -n $port ]]
as_postgres <<'SQL'
SELECT 'CREATE ROLE brgame LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE'
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname='brgame') \gexec
SELECT 'CREATE DATABASE brgame OWNER brgame'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname='brgame') \gexec
SQL
as_game psql -X -p "$port" -v ON_ERROR_STOP=1 -d brgame -f - < "$migration"
as_game psql -X -p "$port" -v ON_ERROR_STOP=1 -d brgame -c "BEGIN; INSERT INTO player(nickname) VALUES ('smoke_test') RETURNING id; ROLLBACK;"
echo "PostgreSQL verificado. Banco e usuário brgame, porta $port."
