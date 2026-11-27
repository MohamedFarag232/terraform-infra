#!/usr/bin/env bash
# ==============================================================================
# init-rds-databases.sh
# ==============================================================================
# Safe, idempotent initialization of logical databases and least-privilege
# application roles on Amazon RDS PostgreSQL 16.
#
# Run this script FROM THE BASTION HOST via AWS SSM Session Manager.
# Master credentials are read from Secrets Manager at runtime.
# Application credentials are generated only if not already present (or when
# --rotate is explicitly passed) and stored in their own Secrets Manager secrets.
# ==============================================================================

set -euo pipefail

ROTATE=false
if [[ "${1:-}" == "--rotate" ]]; then
  ROTATE=true
  shift
fi

MASTER_SECRET_ARN="${1:?Usage: $0 [--rotate] <master-secret-arn> <inventory-secret-arn> <notification-secret-arn> [aws-region]}"
INVENTORY_SECRET_ARN="${2:?Missing inventory-secret-arn}"
NOTIFICATION_SECRET_ARN="${3:?Missing notification-secret-arn}"
AWS_REGION="${4:-us-east-1}"

umask 077

echo "Fetching RDS master credentials from Secrets Manager..."
SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "$MASTER_SECRET_ARN" \
  --region "$AWS_REGION" \
  --query SecretString \
  --output text)

RDS_HOST=$(printf '%s' "$SECRET_JSON" | jq -r '.host')
RDS_PORT=$(printf '%s' "$SECRET_JSON" | jq -r '.port')
MASTER_USER=$(printf '%s' "$SECRET_JSON" | jq -r '.username')

# Use temporary .pgpass file and verify-full TLS against RDS global CA bundle
PGPASS_FILE=$(mktemp)
RDS_CA_FILE="${RDS_CA_BUNDLE:-/tmp/rds-global-bundle.pem}"
trap 'rm -f "$PGPASS_FILE"' EXIT
if [[ ! -s "$RDS_CA_FILE" ]]; then
  echo "Downloading AWS RDS global CA bundle for verify-full TLS..."
  curl -fsSL "https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem" -o "$RDS_CA_FILE"
fi
MASTER_PASS=$(printf '%s' "$SECRET_JSON" | jq -r '.password')
printf '%s:%s:*:%s:%s\n' "$RDS_HOST" "$RDS_PORT" "$MASTER_USER" "$MASTER_PASS" > "$PGPASS_FILE"
unset SECRET_JSON MASTER_PASS
export PGPASSFILE="$PGPASS_FILE"
export PGSSLMODE="verify-full"
export PGSSLROOTCERT="$RDS_CA_FILE"
export PGCONNECT_TIMEOUT="10"

generate_password() {
  openssl rand -base64 36 | tr -dc 'A-Za-z0-9' | head -c 32
}

secret_has_value() {
  local secret_arn="$1"
  aws secretsmanager get-secret-value \
    --secret-id "$secret_arn" \
    --region "$AWS_REGION" \
    --query SecretString \
    --output text >/dev/null 2>&1
}

ensure_app_role_and_secret() {
  local role_name="$1"
  local db_name="$2"
  local secret_arn="$3"

  local role_exists
  role_exists=$(psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d postgres -tAc "SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = '${role_name}'")

  local need_secret_write=false
  local app_pass=""

  if [[ "$role_exists" != "1" ]] || [[ "$ROTATE" == "true" ]] || ! secret_has_value "$secret_arn"; then
    app_pass=$(generate_password)
    need_secret_write=true
  fi

  if [[ "$role_exists" != "1" ]]; then
    echo "Creating PostgreSQL role ${role_name}..."
    psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d postgres -v ON_ERROR_STOP=1 \
      -v role_name="$role_name" -v app_pass="$app_pass" <<'SQL'
SELECT format('CREATE ROLE %I WITH LOGIN PASSWORD %L', :'role_name', :'app_pass') \gexec
SQL
  elif [[ "$ROTATE" == "true" ]]; then
    echo "Rotating password for PostgreSQL role ${role_name}..."
    psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d postgres -v ON_ERROR_STOP=1 \
      -v role_name="$role_name" -v app_pass="$app_pass" <<'SQL'
SELECT format('ALTER ROLE %I WITH PASSWORD %L', :'role_name', :'app_pass') \gexec
SQL
  else
    echo "Role ${role_name} and its secret already exist; skipping password rotation."
  fi

  if [[ "$need_secret_write" == "true" ]]; then
    local payload_file
    payload_file=$(mktemp)
    jq -n \
      --arg username "$role_name" \
      --arg password "$app_pass" \
      --arg engine "postgres" \
      --arg host "$RDS_HOST" \
      --argjson port "$RDS_PORT" \
      --arg dbname "$db_name" \
      '{username: $username, password: $password, engine: $engine, host: $host, port: $port, dbname: $dbname}' > "$payload_file"

    aws secretsmanager put-secret-value \
      --secret-id "$secret_arn" \
      --region "$AWS_REGION" \
      --secret-string "file://${payload_file}" >/dev/null

    rm -f "$payload_file"
    unset app_pass
    echo "Stored credentials for ${role_name} in Secrets Manager."
  fi
}

echo "Connecting to RDS at ${RDS_HOST}:${RDS_PORT} (SSL required)..."

# 1. Ensure roles and Secrets Manager entries exist without unintended rotation
ensure_app_role_and_secret "inventory_app" "inventory_db" "$INVENTORY_SECRET_ARN"
ensure_app_role_and_secret "notification_app" "notification_db" "$NOTIFICATION_SECRET_ARN"

# 2. Create logical databases idempotently
for DB_NAME in inventory_db notification_db; do
  EXISTS=$(psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'")
  if [[ "$EXISTS" != "1" ]]; then
    echo "Creating database ${DB_NAME}..."
    psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d postgres -c "CREATE DATABASE ${DB_NAME};"
  else
    echo "Database ${DB_NAME} already exists."
  fi
done

# 3. Isolate permissions and block cross-database access
psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d inventory_db -v ON_ERROR_STOP=1 <<'SQL'
REVOKE ALL ON DATABASE inventory_db FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE inventory_db FROM notification_app;
GRANT ALL PRIVILEGES ON DATABASE inventory_db TO inventory_app;
ALTER DATABASE inventory_db OWNER TO inventory_app;
GRANT ALL ON SCHEMA public TO inventory_app;
SQL

psql -h "$RDS_HOST" -p "$RDS_PORT" -U "$MASTER_USER" -d notification_db -v ON_ERROR_STOP=1 <<'SQL'
REVOKE ALL ON DATABASE notification_db FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE notification_db FROM inventory_app;
GRANT ALL PRIVILEGES ON DATABASE notification_db TO notification_app;
ALTER DATABASE notification_db OWNER TO notification_app;
GRANT ALL ON SCHEMA public TO notification_app;
SQL

echo "RDS logical databases, isolated roles, and Secrets Manager secrets verified."
