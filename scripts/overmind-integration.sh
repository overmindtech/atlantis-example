#!/bin/bash
# Overmind Integration Hook for Atlantis
# This script submits Terraform plans to Overmind for blast radius analysis

set -e

# Debug logging
exec 1> >(tee -a /tmp/overmind-hook.log)
exec 2>&1
echo "=== Overmind Hook Started: $(date) ==="
echo "PLANFILE: $PLANFILE"
echo "PULL_REQUEST_URL: $PULL_REQUEST_URL"
echo "BASE_REPO_NAME: $BASE_REPO_NAME"
echo "WORKSPACE: $WORKSPACE"

# Only run for successful plans
if [ "${ATLANTIS_PLAN_EXIT_CODE:-0}" != "0" ]; then
  echo "Plan failed, skipping Overmind analysis"
  exit 0
fi

# Check for plan file
if [ ! -f "$PLANFILE" ]; then
  echo "No plan file found, skipping Overmind analysis"
  exit 0
fi

# Build tags including workspace and target info
TAGS="atlantis=true,repo=${BASE_REPO_NAME:-$REPO_NAME},workspace=${WORKSPACE:-default}"
if [ -n "$ATLANTIS_TERRAFORM_TARGET" ]; then
  TAGS="$TAGS,target=$ATLANTIS_TERRAFORM_TARGET"
  echo "Targeted plan detected: $ATLANTIS_TERRAFORM_TARGET"
fi

# Convert plan to JSON (CLI requires a file, not stdin)
echo "Converting plan to JSON..."
terraform show -json "$PLANFILE" > .overmind-plan.json

# Submit to Overmind and capture output
echo "Submitting plan to Overmind..."
OUTPUT=$(overmind changes submit-plan .overmind-plan.json \
  --ticket-link "$PULL_REQUEST_URL" \
  --tags "$TAGS" \
  2>&1)

# Clean up temp file
rm -f .overmind-plan.json

# Extract the clean URL (CLI prints it on its own line starting with https://)
CHANGE_URL=$(echo "$OUTPUT" | grep '^https://' | tail -1)

if [ -z "$CHANGE_URL" ]; then
  echo "⚠️  Warning: No URL captured from Overmind submit-plan"
  echo "Output was: $OUTPUT"
  exit 0
fi

echo "✅ Plan submitted to Overmind"
echo "View at: $CHANGE_URL"

# Extract UUID from the URL for lifecycle tracking
CHANGE_ID=$(echo "$CHANGE_URL" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}')

if [ -n "$CHANGE_ID" ]; then
  echo "Change ID: $CHANGE_ID"
  echo "$CHANGE_ID" > .overmind-change-id
  echo "Change ID saved for apply phase lifecycle tracking"
else
  echo "⚠️  Could not extract Change ID from URL - lifecycle tracking unavailable"
fi

echo "=== Overmind Hook Completed: $(date) ==="
