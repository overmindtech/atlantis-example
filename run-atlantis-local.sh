#!/bin/bash
# Run Atlantis locally with Overmind integration
# This script helps you test the full Atlantis + Overmind workflow

set -e

echo "🚀 Atlantis + Overmind Local Setup"
echo "==================================="
echo ""

# Check required tools
command -v docker >/dev/null 2>&1 || { echo "❌ Docker is required but not installed."; exit 1; }
command -v ngrok >/dev/null 2>&1 || { echo "❌ ngrok is required but not installed."; exit 1; }

# Check required environment variables
MISSING_VARS=()
[ -z "$GITHUB_TOKEN" ] && MISSING_VARS+=("GITHUB_TOKEN")
[ -z "$GITHUB_USER" ] && MISSING_VARS+=("GITHUB_USER")
[ -z "$OVM_API_KEY" ] && MISSING_VARS+=("OVM_API_KEY")

if [ ${#MISSING_VARS[@]} -gt 0 ]; then
    echo "❌ Missing required environment variables:"
    for var in "${MISSING_VARS[@]}"; do
        echo "   - $var"
    done
    echo ""
    echo "Set them with:"
    echo "  export GITHUB_TOKEN='ghp_...'      # GitHub Personal Access Token"
    echo "  export GITHUB_USER='your-username' # Your GitHub username"
    echo "  export OVM_API_KEY='ovm_api_...'   # Overmind API key"
    echo ""
    echo "To create a GitHub token:"
    echo "  1. Go to https://github.com/settings/tokens"
    echo "  2. Generate new token (classic)"
    echo "  3. Select scopes: repo, admin:repo_hook"
    exit 1
fi

# Generate webhook secret if not set
if [ -z "$WEBHOOK_SECRET" ]; then
    WEBHOOK_SECRET=$(openssl rand -hex 20)
    echo "📝 Generated webhook secret: $WEBHOOK_SECRET"
    export WEBHOOK_SECRET
fi

echo "✅ All required variables set"
echo ""

# Build the Docker image with Overmind CLI
echo "🐳 Building Atlantis + Overmind Docker image..."
docker compose build
echo ""

# Start ngrok in background
echo "🌐 Starting ngrok tunnel..."
ngrok http 4141 --log=stdout > /tmp/ngrok.log 2>&1 &
NGROK_PID=$!
sleep 3

# Get the ngrok URL
NGROK_URL=$(curl -s http://localhost:4040/api/tunnels | grep -o '"public_url":"https://[^"]*' | cut -d'"' -f4)

if [ -z "$NGROK_URL" ]; then
    echo "❌ Failed to get ngrok URL. Check /tmp/ngrok.log"
    kill $NGROK_PID 2>/dev/null
    exit 1
fi

echo "✅ ngrok tunnel: $NGROK_URL"
export ATLANTIS_URL="$NGROK_URL"
echo ""

echo "═══════════════════════════════════════════════════════════════"
echo "📋 WEBHOOK SETUP INSTRUCTIONS"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "Configure a GitHub Webhook for your test repository:"
echo ""
echo "  Payload URL:  ${NGROK_URL}/events"
echo "  Content type: application/json"
echo "  Secret:       $WEBHOOK_SECRET"
echo ""
echo "  Events to trigger:"
echo "    ☑ Pull requests"
echo "    ☑ Issue comments"
echo "    ☑ Push"
echo ""
echo "  Webhook settings URL:"
echo "  https://github.com/$GITHUB_USER/atlantis-example/settings/hooks/new"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "Press ENTER when webhook is configured..."
read -r

echo ""
echo "🚀 Starting Atlantis..."
echo ""
echo "Once running, you can:"
echo "  1. Create a PR with Terraform changes"
echo "  2. Comment 'atlantis plan' on the PR"
echo "  3. View the Overmind analysis in logs and dashboard"
echo "  4. Comment 'atlantis apply' to apply"
echo ""
echo "Press Ctrl+C to stop"
echo ""

# Cleanup function
cleanup() {
    echo ""
    echo "🧹 Cleaning up..."
    docker compose down 2>/dev/null
    kill $NGROK_PID 2>/dev/null
    echo "Done!"
}
trap cleanup EXIT

# Run Atlantis with Docker Compose
docker compose up
