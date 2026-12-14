#!/bin/bash
# One-time setup for GitHub Codespaces: installs uv and writes a .env with fresh keys.
set -e
pip install --quiet uv
if [ ! -f .env ]; then
  cp .sample.env .env
  URL="https://${CODESPACE_NAME}-5000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}"
  APP_KEY=$(python -c "import secrets;print(secrets.token_hex(32))")
  PEPPER=$(python -c "import secrets;print(secrets.token_hex(32))")
  SALT=$(python -c "import secrets;print(secrets.token_hex(16))")
  sed -i "s#OPENALGO_PLACEHOLDER_APP_KEY_REGENERATE_BEFORE_USE#${APP_KEY}#" .env
  sed -i "s#OPENALGO_PLACEHOLDER_API_KEY_PEPPER_REGENERATE_BEFORE_USE#${PEPPER}#" .env
  sed -i "s#OPENALGO_PLACEHOLDER_FERNET_SALT_REGENERATE_BEFORE_USE#${SALT}#" .env
  sed -i "s#^HOST_SERVER = .*#HOST_SERVER = '${URL}'#" .env
  sed -i "s#^CORS_ALLOWED_ORIGINS = .*#CORS_ALLOWED_ORIGINS = '${URL}'#" .env
fi
uv sync || true
