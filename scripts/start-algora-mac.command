#!/bin/bash
# Algora one-click start for macOS.
# Double-click this file (or run: bash start-algora-mac.command).
# It installs what it needs into ~/Algora, starts Algora, and prints a public https link.
set -e
BASE="$HOME/Algora"
APP="$BASE/app"
BIN="$BASE/bin"
mkdir -p "$BASE" "$BIN"
cd "$BASE"
export PATH="$BIN:$HOME/.local/bin:$PATH"
# macOS uses port 5000 for AirPlay Receiver, so Algora runs on 5050
PORT=5050

ARCH=$(uname -m); [ "$ARCH" = "x86_64" ] && CF_ARCH=amd64 || CF_ARCH=arm64

echo "== 1/5 Getting the latest Algora code"
curl -fsSL -o algora.zip https://codeload.github.com/Masttrader777/algora1/zip/refs/heads/main
rm -rf algora1-main && unzip -q algora.zip && rm algora.zip
mkdir -p "$APP"
# Keep your .env and database across updates
rsync -a --exclude ".env" --exclude "db/" algora1-main/ "$APP/"
[ -d "$APP/db" ] || cp -R algora1-main/db "$APP/db" 2>/dev/null || mkdir -p "$APP/db"
rm -rf algora1-main

echo "== 2/5 Installing uv (Python manager) if needed"
command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"

echo "== 3/5 Installing Cloudflare tunnel if needed"
if [ ! -x "$BIN/cloudflared" ]; then
  curl -fsSL -o cf.tgz "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-darwin-$CF_ARCH.tgz"
  tar -xzf cf.tgz -C "$BIN" && rm cf.tgz && chmod +x "$BIN/cloudflared"
fi

echo "== 4/5 Opening the public tunnel"
pkill -f "cloudflared tunnel --url http://localhost:$PORT" 2>/dev/null || true
"$BIN/cloudflared" tunnel --url http://localhost:$PORT > "$BASE/tunnel.log" 2>&1 &
URL=""
for i in $(seq 1 60); do
  URL=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$BASE/tunnel.log" | head -1)
  [ -n "$URL" ] && break; sleep 1
done
if [ -z "$URL" ]; then
  echo "   Public link not available right now (see $BASE/tunnel.log). Starting Algora on this Mac only."
  pkill -f "cloudflared tunnel --url http://localhost:$PORT" 2>/dev/null || true
  URL="http://127.0.0.1:$PORT"
fi

echo "== 5/5 Starting Algora"
cd "$APP"
# Intel Macs: cryptography 50 has no Intel wheel, so use 48.0.1 (has a universal2 wheel)
if [ "$ARCH" = "x86_64" ]; then
  sed -i '' 's/"cryptography==50.0.1"/"cryptography==48.0.1"/' pyproject.toml
  sed -i '' 's/^cryptography==50.0.1/cryptography==48.0.1/' requirements.txt 2>/dev/null || true
fi
if [ ! -f .env ]; then
  cp .sample.env .env
  K1=$(python3 -c "import secrets;print(secrets.token_hex(32))")
  K2=$(python3 -c "import secrets;print(secrets.token_hex(32))")
  K3=$(python3 -c "import secrets;print(secrets.token_hex(16))")
  sed -i '' "s#OPENALGO_PLACEHOLDER_APP_KEY_REGENERATE_BEFORE_USE#$K1#" .env
  sed -i '' "s#OPENALGO_PLACEHOLDER_API_KEY_PEPPER_REGENERATE_BEFORE_USE#$K2#" .env
  sed -i '' "s#OPENALGO_PLACEHOLDER_FERNET_SALT_REGENERATE_BEFORE_USE#$K3#" .env
fi
sed -i '' "s#^FLASK_PORT=.*#FLASK_PORT='$PORT'#" .env
sed -i '' "s#^REDIRECT_URL = .*#REDIRECT_URL = 'http://127.0.0.1:$PORT/<broker>/callback'#" .env
# The tunnel link changes each run, so refresh it in .env
sed -i '' "s#^HOST_SERVER = .*#HOST_SERVER = '$URL'#" .env
sed -i '' "s#^CORS_ALLOWED_ORIGINS = .*#CORS_ALLOWED_ORIGINS = '$URL,http://127.0.0.1:$PORT'#" .env

echo ""
echo "  Algora on this Mac:   http://127.0.0.1:$PORT"
echo "  Algora public link:   $URL"
echo "  (first start installs Python packages and can take a few minutes)"
echo "  Keep this window open. Close it to stop Algora."
echo ""
# Open the browser only once Algora is actually answering
(for i in $(seq 1 600); do curl -s -o /dev/null http://127.0.0.1:$PORT && { open "http://127.0.0.1:$PORT"; break; }; sleep 2; done) &
# When started via "curl ... | bash", stdin is the pipe, and the web server refuses to
# start without a real terminal, so attach the terminal explicitly.
if [ -r /dev/tty ]; then
  uv run app.py < /dev/tty
else
  uv run app.py
fi
