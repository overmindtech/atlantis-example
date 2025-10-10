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

# Submit to Overmind
echo ""
echo "🔄 Submitting plan to Overmind..."
terraform show -json test.tfplan | overmind changes submit-plan - \
  --ticket-link "https://github.com/overmindtech/atlantis-example/pull/test-$(date +%s)" \
  --tags "test=local,user=$USER"

echo ""
echo "✅ Done! View your analysis at: https://app.overmind.tech"
echo ""
echo "Clean up: rm test.tfplan"

