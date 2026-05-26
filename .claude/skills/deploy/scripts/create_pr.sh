#!/usr/bin/env bash
#
# Create Pull Request
#
# Creates a PR from feature branch to release branch
#
# Usage:
#   ./create_pr.sh TICKET_ID FEATURE_BRANCH RELEASE_BRANCH [--repo-path PATH]
#
# Example:
#   ./create_pr.sh DEB-12345 feature/DEB-12345 release/v1.2.0
#
# Returns:
#   JSON with PR details (URL, number, etc.)

set -euo pipefail

if [ $# -lt 3 ]; then
    echo "Usage: $0 TICKET_ID FEATURE_BRANCH RELEASE_BRANCH [--repo-path PATH]" >&2
    exit 1
fi

TICKET_ID="$1"
FEATURE_BRANCH="$2"
RELEASE_BRANCH="$3"
shift 3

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

# Change to repo directory
cd "$REPO_PATH"

# Create PR title and body
PR_TITLE="[$TICKET_ID] Merge to $RELEASE_BRANCH"
PR_BODY=$(cat <<EOF
## Deployment Request

**Ticket**: $TICKET_ID
**Target Release**: $RELEASE_BRANCH

## Changes

This PR merges the feature branch into the release branch for QA deployment.

---

🤖 Created by QA Deployment Agent
EOF
)

# Create PR using gh CLI
echo "Creating pull request: $FEATURE_BRANCH -> $RELEASE_BRANCH" >&2

# Capture both stdout and stderr, and check exit code properly
PR_OUTPUT=$(gh pr create \
    --base "$RELEASE_BRANCH" \
    --head "$FEATURE_BRANCH" \
    --title "$PR_TITLE" \
    --body "$PR_BODY" 2>&1)
PR_EXIT_CODE=$?

if [ $PR_EXIT_CODE -ne 0 ]; then
    echo "{\"error\": \"Failed to create PR: $PR_OUTPUT\"}" >&2
    exit 1
fi

# Extract URL from output (gh pr create returns the URL)
PR_URL="$PR_OUTPUT"

# Get PR details
PR_JSON=$(gh pr view "$PR_URL" --json number,url,state,title,headRefName,baseRefName)

# Extract PR number
PR_NUMBER=$(echo "$PR_JSON" | jq -r '.number')

# Return JSON with all details
cat <<EOF
{
  "ticket_id": "$TICKET_ID",
  "pr_number": $PR_NUMBER,
  "pr_url": "$PR_URL",
  "feature_branch": "$FEATURE_BRANCH",
  "release_branch": "$RELEASE_BRANCH",
  "state": "OPEN",
  "message": "Pull request created successfully. Merge this PR to proceed with deployment."
}
EOF
