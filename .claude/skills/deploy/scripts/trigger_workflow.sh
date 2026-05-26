#!/usr/bin/env bash
#
# GitHub Actions Workflow Trigger Script
#
# Triggers a GitHub Actions workflow using the gh CLI and retrieves the run URL.
#
# Usage:
#   trigger_workflow.sh <ticket_id> <version> <branch> [repo_path] [workflow_name]
#
# Arguments:
#   ticket_id      - Deployment ticket ID (e.g., DEB-12345)
#   version        - Release version (e.g., v1.2.0)
#   branch         - Release branch (e.g., release/v1.2.0)
#   repo_path      - Path to repository (default: .)
#   workflow_name  - Workflow filename (default: qa-deploy.yml)
#
# Output:
#   JSON object with workflow run details
#

set -euo pipefail

# Parse arguments
TICKET_ID="${1:?Error: ticket_id is required}"
VERSION="${2:?Error: version is required}"
BRANCH="${3:?Error: branch is required}"
REPO_PATH="${4:-.}"
WORKFLOW_NAME="${5:-qa-deploy.yml}"

# Change to repository directory
cd "$REPO_PATH"

# Trigger the workflow
echo "Triggering workflow: $WORKFLOW_NAME" >&2
gh workflow run "$WORKFLOW_NAME" \
  -f ticket_id="$TICKET_ID" \
  -f version="$VERSION" \
  -f release_branch="$BRANCH" \
  -f environment_name="qa" \
  -f run_provision=true

# Wait a moment for GitHub to register the workflow run
sleep 2

# Get the latest workflow run
echo "Fetching workflow run details..." >&2
RUN_DATA=$(gh run list --workflow="$WORKFLOW_NAME" --limit=1 --json databaseId,url,status,createdAt)

# Parse the JSON output
RUN_ID=$(echo "$RUN_DATA" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data[0]['databaseId'] if data else 'unknown')")
RUN_URL=$(echo "$RUN_DATA" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data[0]['url'] if data else 'unknown')")
RUN_STATUS=$(echo "$RUN_DATA" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data[0]['status'] if data else 'unknown')")

# Output JSON result
cat <<EOF
{
  "workflow_name": "$WORKFLOW_NAME",
  "run_id": "$RUN_ID",
  "run_url": "$RUN_URL",
  "status": "$RUN_STATUS",
  "triggered_at": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "inputs": {
    "ticket_id": "$TICKET_ID",
    "version": "$VERSION",
    "release_branch": "$BRANCH",
    "environment_name": "qa",
    "run_provision": true
  }
}
EOF
