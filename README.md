# Atlantis + Overmind Integration

Automatically analyze Terraform plans with Overmind risk assessment through Atlantis pull request workflows.

## Overview

This integration adds automated blast radius analysis and complete lifecycle tracking to your Atlantis Terraform workflow. Every time you run `atlantis plan`, the plan is automatically submitted to Overmind for analysis. When you run `atlantis apply`, the change is tracked from start to completion, giving you:

- **Blast radius** - What resources will be affected by this change
- **Risk assessment** - Potential security, compliance, or operational risks
- **Change impact** - Dependencies and downstream effects
- **Lifecycle tracking** - Full visibility from plan → apply → completion
- **Change history** - Historical record of all infrastructure changes
- **Recommendations** - Suggested mitigations and best practices

## Quick Start

### Prerequisites

- Atlantis server (self-hosted or cloud)
- Overmind account ([sign up](https://app.overmind.tech))
- Overmind CLI installed on Atlantis server
- Terraform 0.12 or later

### Setup

1. **Get your Overmind API key** from [app.overmind.tech/settings/api-keys](https://app.overmind.tech/settings/api-keys)

2. **Add the configuration to your repository:**

   ```bash
   # Copy atlantis.yaml to your repository root
   cp atlantis.yaml /path/to/your/repo/
   ```

3. **Set the environment variable** on your Atlantis server:

   ```bash
   export OVM_API_KEY="your-overmind-api-key"
   ```

4. **Test it:**

   - Create a PR with Terraform changes
   - Comment `atlantis plan` on the PR
   - View the analysis in [Overmind dashboard](https://app.overmind.tech)

### Local Testing (Optional)

Test the integration locally before deploying:

```bash
# Set your API key
export OVM_API_KEY="your-overmind-api-key"

# Quick test - just submits a plan
./quick-test.sh

# Full lifecycle test - simulates complete Atlantis workflow
./full-lifecycle-test.sh
```

The **quick test** creates a Terraform plan and submits it to Overmind.

The **full lifecycle test** simulates the complete Atlantis workflow:
1. `terraform init` + `terraform plan`
2. `overmind submit-plan` - creates change
3. `overmind start-change` - marks as running
4. `terraform apply` - applies changes
5. `overmind end-change` - marks as complete
6. `overmind get-change` - retrieves summary

## How It Works

### Complete Lifecycle Tracking

```
Developer creates PR with Terraform changes
              ↓
Comments "atlantis plan" on PR
              ↓
Atlantis executes Terraform plan
              ↓
Plan submitted to Overmind (submit-plan)
              ↓
Change URL returned, UUID extracted and saved
              ↓
Risk analysis available in Overmind dashboard
              ↓
Developer comments "atlantis apply"
              ↓
Change marked as starting (start-change)
              ↓
Terraform apply executes
              ↓
Change marked as complete (end-change)
              ↓
Final validation and summary retrieved
```

The integration provides full lifecycle tracking of infrastructure changes:

**Plan Phase:**
1. Executes `terraform plan`
2. Converts plan to JSON file (CLI requires a file, not stdin)
3. Submits JSON file to Overmind via `submit-plan`
4. Captures the change URL from stdout (e.g., `https://app.overmind.tech/changes/{uuid}/blast-radius`)
5. Extracts the UUID and saves it to `.overmind-change-id` file
6. Tags the change with repository and workspace info
7. Cleans up temporary JSON file

**Apply Phase:**
1. Reads saved Change ID from `.overmind-change-id`
2. Calls `start-change` to mark execution beginning
3. Executes `terraform apply`
4. Calls `end-change` to mark completion
5. Retrieves final change summary
6. Cleans up temporary files

> **Note:** The CLI outputs the change URL to stdout. It does not automatically post comments to PRs - view analysis in the Overmind dashboard or check Atlantis logs for the change URL.

## Configuration

### Repository-Specific Setup

The included `atlantis.yaml` configures Atlantis with complete lifecycle tracking. Key sections:

**Lifecycle-Tracked Workflow:**

```yaml
workflows:
  overmind-tracked:
    plan:
      steps:
      - init
      - plan
      - run: |
          # Convert plan to JSON (CLI requires a file, not stdin)
          terraform show -json $PLANFILE > .overmind-plan.json
          
          # Submit and capture the change URL from output
          CHANGE_URL=$(overmind changes submit-plan .overmind-plan.json \
            --ticket-link "$PULL_REQUEST_URL" \
            --tags "atlantis=true,repo=$BASE_REPO_NAME" \
            2>&1 | grep -oE 'https://[^ ]+' | head -1)
          
          rm -f .overmind-plan.json
          
          # Extract UUID from the URL (format: .../changes/{uuid}/blast-radius)
          CHANGE_ID=$(echo "$CHANGE_URL" | grep -oE '[0-9a-f-]{36}')
          
          if [ -n "$CHANGE_ID" ]; then
            echo "$CHANGE_ID" > .overmind-change-id
            echo "View at: $CHANGE_URL"
          fi
    
    apply:
      steps:
      - run: |
          if [ -f .overmind-change-id ]; then
            CHANGE_ID=$(cat .overmind-change-id)
            overmind changes start-change --uuid "$CHANGE_ID" || true
          fi
      - apply
      - run: |
          if [ -f .overmind-change-id ]; then
            CHANGE_ID=$(cat .overmind-change-id)
            overmind changes end-change --uuid "$CHANGE_ID" || true
            overmind changes get-change --uuid "$CHANGE_ID" --format markdown || true
            rm -f .overmind-change-id
          fi
```

The workflow saves the plan to a JSON file (required by the CLI), submits it, captures the change URL from the output, and extracts the UUID for the apply phase.

**Fallback Hook (for repositories without custom workflows):**

```yaml
repos:
- id: /.*/
  post_workflow_hooks:
    - run: |
        # Simple post-plan submission for basic integration
        if [ "$COMMAND_NAME" = "plan" ]; then
          terraform show -json "$PLANFILE" > .overmind-plan.json
          overmind changes submit-plan .overmind-plan.json \
            --ticket-link "$PULL_REQUEST_URL"
          rm -f .overmind-plan.json
        fi
```

### Server-Side Setup

For centralized configuration across multiple repositories, use `atlantis-server.yaml`:

```yaml
repos:
- id: github.com/your-org/your-repo
  post_workflow_hooks:
    - run: ./scripts/overmind-integration.sh
```

Place `scripts/overmind-integration.sh` on your Atlantis server and reference it in your server configuration.

## Valid CLI Flags

### `submit-plan` Command

| Flag | Description |
|------|-------------|
| `--ticket-link` | URL to the associated ticket/PR |
| `--tags` | Comma-separated key=value pairs (e.g., `repo=myrepo,env=prod`) |
| `--title` | Title for the change |
| `--description` | Description of the change |
| `--blast-radius-link-depth` | Depth for blast radius link analysis |
| `--blast-radius-max-items` | Maximum items in blast radius |
| `--blast-radius-max-time` | Maximum time for blast radius calculation |

> **Note:** 
> - `--format` and `--labels` flags are **not available** on `submit-plan`
> - The CLI requires a **file path** (not stdin) - piping with `-` is not supported
> - The change URL is printed to stdout on its own line

## Features

- **Complete Lifecycle Tracking** - Track changes from plan → apply → completion
- **Risk Analysis** - Every plan analyzed for blast radius and impact
- **Change Status Updates** - Real-time status in Overmind (planned, running, complete)
- **Automatic Tagging** - Plans tagged with repo, PR, and workspace info
- **Targeted Plans** - Supports `atlantis plan -- -target=resource.name`
- **Secure** - API key-based authentication
- **Detailed Insights** - View full analysis in Overmind dashboard with historical tracking

## Environment Variables

### Required

| Variable | Description |
|----------|-------------|
| `OVM_API_KEY` | Your Overmind API key |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `OVM_LOG_LEVEL` | Log level for Overmind CLI | `info` |

### Auto-Populated by Atlantis

These variables are automatically provided by Atlantis:

- `PLANFILE` - Path to the generated plan file
- `PULL_REQUEST_URL` - URL of the pull request
- `BASE_REPO_NAME` - Repository name
- `BASE_REPO_OWNER` - Repository owner
- `PULL_NUM` - Pull request number
- `WORKSPACE` - Terraform workspace name
- `COMMAND_NAME` - The Atlantis command being run (plan, apply, etc.)

## Targeted Plans

The integration supports Atlantis targeted plans:

```bash
# Analyze only specific resources
atlantis plan -- -target=aws_instance.web
```

Overmind will analyze only the targeted resources and their dependencies.

## Troubleshooting

### Hook Not Executing

Check Atlantis logs:
```bash
atlantis server --log-level debug
```

Verify `atlantis.yaml` is in repository root and committed.

### Plan Submission Fails

Verify API key is set:
```bash
echo $OVM_API_KEY
```

Test connectivity:
```bash
curl -I https://app.overmind.tech
```

Check Overmind CLI installation:
```bash
overmind --version
```

### No Analysis Appearing

The CLI outputs the change URL to stdout but doesn't automatically post comments to PRs. View analysis at:
- [Overmind Dashboard](https://app.overmind.tech)
- Check Atlantis logs for the change URL

### Apply Fails with "Change ID not found"

This occurs when the `.overmind-change-id` file is missing:

**Cause:** Plan and apply ran in different Atlantis workspaces, or file was manually deleted

**Solution:**
1. Run `atlantis plan` again to generate a new Change ID
2. Then run `atlantis apply`

**Prevention:** Ensure you're using the same workspace for plan and apply

### Could Not Extract Change ID

If you see "Could not extract Change ID from URL":

**Check:**
- The `submit-plan` command completed successfully
- The URL format matches expected pattern (contains a UUID)

**Common Issues:**
- Network connectivity to Overmind API
- Invalid API key
- Empty plan (no changes)

### Change Not Marked as Complete

If `end-change` fails:

**Check:**
```bash
# Verify change exists in Overmind
overmind changes get-change --uuid <CHANGE_ID>
```

**Common Issues:**
- Network connectivity to Overmind API
- Invalid or expired Change ID
- API key permissions

## Docker Setup (Development)

For local development and testing with Docker:

```bash
# 1. Set environment variables in .env file
cp .env.example .env
# Edit .env and add your OVM_API_KEY

# 2. Start Atlantis
docker compose up

# 3. Configure webhook in your GitHub repo
# URL: http://localhost:4141/events (or use ngrok for external access)
```

See `docker-compose.yml` for configuration details.

## Files

| File | Purpose |
|------|---------|
| `atlantis.yaml` | Repository-specific Atlantis configuration |
| `atlantis-server.yaml` | Example server-side configuration |
| `scripts/overmind-integration.sh` | Reusable integration hook script |
| `docker-compose.yml` | Docker setup for local testing |
| `quick-test.sh` | Quick plan submission test |
| `full-lifecycle-test.sh` | Full lifecycle test (plan → apply with all Overmind steps) |
| `main.tf` | Example Terraform configuration |

## Security Considerations

- **Never commit** your `.env` file or API keys
- Store `OVM_API_KEY` in a secure secrets manager in production
- Use read-only API keys when possible
- Rotate API keys regularly
- Review Overmind's [security documentation](https://docs.overmind.tech/security)

## Support

- **Documentation**: [docs.overmind.tech](https://docs.overmind.tech)
- **Atlantis Docs**: [www.runatlantis.io](https://www.runatlantis.io)
- **Issues**: Open an issue in this repository
- **Overmind Support**: support@overmind.tech

## License

This example repository is provided as-is for demonstration and integration purposes.

---

**Ready to get started?** Get your API key at [app.overmind.tech/settings/api-keys](https://app.overmind.tech/settings/api-keys)
