#!/bin/bash
# Quick local test - Submit a Terraform plan to Overmind

set -e

if [ -z "$OVM_API_KEY" ]; then
    echo "❌ OVM_API_KEY not set"
    echo "Run: export OVM_API_KEY='your-api-key'"
    exit 1
fi

echo "🚀 Atlantis + Overmind Local Test"
echo "=================================="
echo ""

# Initialize if needed
if [ ! -d ".terraform" ]; then
    echo "📦 Initializing Terraform..."
    terraform init > /dev/null
fi

# Create plan
echo "📋 Creating Terraform plan..."
terraform plan -out=test.tfplan

# Convert plan to JSON (CLI requires a file, not stdin)
echo ""
echo "🔄 Converting plan to JSON..."
terraform show -json test.tfplan > test.tfplan.json

# Submit to Overmind
echo "🔄 Submitting plan to Overmind..."
OUTPUT=$(overmind changes submit-plan test.tfplan.json \
  --ticket-link "https://github.com/overmindtech/atlantis-example/pull/test-$(date +%s)" \
  --tags "test=local,user=$USER" \
  2>&1)

# The CLI prints the clean URL on the last line
CHANGE_URL=$(echo "$OUTPUT" | grep '^https://' | tail -1)

echo ""
if [ -n "$CHANGE_URL" ]; then
    echo "✅ Plan submitted successfully!"
    echo "View your analysis at: $CHANGE_URL"
    
    # Extract and display the Change ID
    CHANGE_ID=$(echo "$CHANGE_URL" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}')
    if [ -n "$CHANGE_ID" ]; then
        echo "Change ID: $CHANGE_ID"
    fi
else
    echo "⚠️  Warning: Could not capture change URL"
    echo "Output was:"
    echo "$OUTPUT"
fi

echo ""
echo "Clean up: rm test.tfplan test.tfplan.json"
