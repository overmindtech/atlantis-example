#!/bin/bash
set -e

# Debug logging
exec 1> >(tee -a /tmp/overmind-hook.log)
exec 2>&1
echo "=== Overmind Hook Started: $(date) ==="
echo "PLANFILE: $PLANFILE"
echo "PULL_REQUEST_URL: $PULL_REQUEST_URL"
echo "REPO_NAME: $REPO_NAME"
echo "WORKSPACE: $WORKSPACE"
echo "ATLANTIS_PLAN_EXIT_CODE: $ATLANTIS_PLAN_EXIT_CODE"

# Only run for successful plans
if [ "$ATLANTIS_PLAN_EXIT_CODE" != "0" ]; then
  echo "Plan failed, skipping Overmind analysis"
  exit 0
fi

# Check for plan file
if [ ! -f "$PLANFILE" ]; then
  echo "No plan file found, skipping Overmind analysis"
  exit 0
fi

# Convert plan to JSON
echo "Converting plan to JSON..."
terraform show -json $PLANFILE > tfplan.json

# Build tags including workspace and target info
TAGS="atlantis=true,repo=$REPO_NAME,workspace=$WORKSPACE"
if [ ! -z "$ATLANTIS_TERRAFORM_TARGET" ]; then
  TAGS="$TAGS,target=$ATLANTIS_TERRAFORM_TARGET"
  echo "Targeted plan detected: $ATLANTIS_TERRAFORM_TARGET"
fi

# Submit to Overmind
echo "Submitting plan to Overmind..."
overmind changes submit-plan tfplan.json \
  --ticket-link "$PULL_REQUEST_URL" \
  --tags "$TAGS"

# Retrieve and format results
echo "Retrieving Overmind analysis..."
overmind changes get-change --format markdown > overmind-results.md

# Post results based on VCS type
echo "Posting results to VCS..."
case "$VCS_TYPE" in
  github)
    if command -v gh &> /dev/null; then
      gh pr comment $PULL_NUM --body-file overmind-results.md
      echo "Posted results to GitHub PR #$PULL_NUM"
    else
      echo "GitHub CLI not found, skipping PR comment"
      cat overmind-results.md
    fi
    ;;
  gitlab)
    echo "GitLab integration not implemented yet"
    cat overmind-results.md
    ;;
  bitbucket)
    echo "Bitbucket integration not implemented yet"
    cat overmind-results.md
    ;;
  *)
    echo "Unknown VCS type: $VCS_TYPE"
    cat overmind-results.md
    ;;
esac

echo "=== Overmind Hook Completed: $(date) ==="
