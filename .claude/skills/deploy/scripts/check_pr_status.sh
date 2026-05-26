#!/usr/bin/env bash
#
# Check Pull Request Status
#
# Checks if a PR is merged and extracts deployment parameters
#
# Usage:
#   ./check_pr_status.sh PR_URL [--repo-path PATH]
#
# Example:
#   ./check_pr_status.sh https://github.com/user/repo/pull/123
#
# Returns:
#   JSON with PR status and deployment parameters

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "Usage: $0 PR_URL [--repo-path PATH]" >&2
    exit 1
fi

PR_URL="$1"
shift

REPO_PATH="."

# Parse optional arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --repo-path)
            REPO_PATH="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

# Change to repo directory if specified
if [ "$REPO_PATH" != "." ]; then
    cd "$REPO_PATH"
fi

# Get PR details using gh CLI
echo "Checking PR status: $PR_URL" >&2

PR_JSON=$(gh pr view "$PR_URL" --json number,url,state,title,headRefName,baseRefName,mergedAt 2>&1)
PR_EXIT_CODE=$?

if [ $PR_EXIT_CODE -ne 0 ]; then
    echo "{\"error\": \"Failed to fetch PR details: $PR_JSON\"}" >&2
    exit 1
fi

# Extract fields
PR_NUMBER=$(echo "$PR_JSON" | jq -r '.number')
PR_STATE=$(echo "$PR_JSON" | jq -r '.state')
MERGED_AT=$(echo "$PR_JSON" | jq -r '.mergedAt')
FEATURE_BRANCH=$(echo "$PR_JSON" | jq -r '.headRefName')
RELEASE_BRANCH=$(echo "$PR_JSON" | jq -r '.baseRefName')
PR_TITLE=$(echo "$PR_JSON" | jq -r '.title')

# Extract ticket ID from PR title (format: [DEB-12345] ...)
TICKET_ID=""
if [[ "$PR_TITLE" =~ \[([A-Z]+-[0-9]+)\] ]]; then
    TICKET_ID="${BASH_REMATCH[1]}"
fi

# Extract version from release branch (format: release/vX.Y.Z)
VERSION=""
if [[ "$RELEASE_BRANCH" =~ release/(v[0-9]+\.[0-9]+\.[0-9]+) ]]; then
    VERSION="${BASH_REMATCH[1]}"
fi

# Check if PR is merged (mergedAt is not null)
if [ "$MERGED_AT" != "null" ] && [ -n "$MERGED_AT" ]; then
    cat <<EOF
{
  "pr_number": $PR_NUMBER,
  "pr_url": "$PR_URL",
  "state": "$PR_STATE",
  "merged": true,
  "merged_at": "$MERGED_AT",
  "ticket_id": "$TICKET_ID",
  "version": "$VERSION",
  "feature_branch": "$FEATURE_BRANCH",
  "release_branch": "$RELEASE_BRANCH",
  "ready_for_deployment": true,
  "message": "PR is merged. Ready to trigger deployment workflow."
}
EOF
else
    cat <<EOF
{
  "pr_number": $PR_NUMBER,
  "pr_url": "$PR_URL",
  "state": "$PR_STATE",
  "merged": false,
  "ticket_id": "$TICKET_ID",
  "version": "$VERSION",
  "feature_branch": "$FEATURE_BRANCH",
  "release_branch": "$RELEASE_BRANCH",
  "ready_for_deployment": false,
  "message": "PR is not yet merged. Please merge the PR before triggering deployment.",
  "error": "PR must be merged before deployment can proceed"
}
EOF
    exit 1
fi
