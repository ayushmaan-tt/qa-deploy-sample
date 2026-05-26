#!/usr/bin/env bash
#
# Create Release and Feature Branches
#
# Creates a new release branch from the latest existing release branch
# and a feature branch from main/master
#
# Usage:
#   ./create_branches.sh TICKET_ID VERSION [--repo-path PATH]
#
# Example:
#   ./create_branches.sh DEB-12345 v1.2.0
#
# Returns:
#   JSON with created branch details

set -euo pipefail

if [ $# -lt 2 ]; then
    echo "Usage: $0 TICKET_ID VERSION [--repo-path PATH]" >&2
    exit 1
fi

TICKET_ID="$1"
VERSION="$2"
shift 2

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

# Find the main branch (main or master)
MAIN_BRANCH=""
if git show-ref --verify --quiet refs/heads/main; then
    MAIN_BRANCH="main"
elif git show-ref --verify --quiet refs/heads/master; then
    MAIN_BRANCH="master"
else
    echo "{\"error\": \"No main or master branch found\"}" >&2
    exit 1
fi

# Get the absolute repo path for output
REPO_ABS_PATH=$(pwd)

# Branch names
RELEASE_BRANCH="release/$VERSION"
FEATURE_BRANCH="feature/$TICKET_ID"

# Check if branches already exist
if git show-ref --verify --quiet "refs/heads/$RELEASE_BRANCH" || git show-ref --verify --quiet "refs/remotes/origin/$RELEASE_BRANCH"; then
    echo "{\"error\": \"Release branch '$RELEASE_BRANCH' already exists\"}" >&2
    exit 1
fi

if git show-ref --verify --quiet "refs/heads/$FEATURE_BRANCH" || git show-ref --verify --quiet "refs/remotes/origin/$FEATURE_BRANCH"; then
    echo "{\"error\": \"Feature branch '$FEATURE_BRANCH' already exists\"}" >&2
    exit 1
fi

# Find latest release branch
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LATEST_RELEASE_JSON=$("$SCRIPT_DIR/find_latest_release.sh" --repo-path "$REPO_PATH")

if [ $? -ne 0 ]; then
    echo "{\"error\": \"Failed to find latest release branch\"}" >&2
    exit 1
fi

LATEST_RELEASE_BRANCH=$(echo "$LATEST_RELEASE_JSON" | jq -r '.branch')

if [ "$LATEST_RELEASE_BRANCH" = "null" ]; then
    echo "{\"error\": \"No existing release branches found to use as source\"}" >&2
    exit 1
fi

# Fetch latest from remote
echo "Fetching latest changes from remote..." >&2
git fetch origin

# Create release branch from latest release
echo "Creating release branch: $RELEASE_BRANCH from $LATEST_RELEASE_BRANCH" >&2

# Determine if latest release is local or remote
if git show-ref --verify --quiet "refs/heads/$LATEST_RELEASE_BRANCH"; then
    git checkout -b "$RELEASE_BRANCH" "$LATEST_RELEASE_BRANCH"
else
    git checkout -b "$RELEASE_BRANCH" "origin/$LATEST_RELEASE_BRANCH"
fi

# Push release branch to remote
git push -u origin "$RELEASE_BRANCH"

RELEASE_SHA=$(git rev-parse HEAD)

# Create feature branch from main
echo "Creating feature branch: $FEATURE_BRANCH from $MAIN_BRANCH" >&2
git checkout "$MAIN_BRANCH"
git pull origin "$MAIN_BRANCH"
git checkout -b "$FEATURE_BRANCH"

# Push feature branch to remote
git push -u origin "$FEATURE_BRANCH"

FEATURE_SHA=$(git rev-parse HEAD)

# Return to original branch or main
git checkout "$MAIN_BRANCH" 2>/dev/null || true

# Return JSON
cat <<EOF
{
  "ticket_id": "$TICKET_ID",
  "version": "$VERSION",
  "release_branch": {
    "name": "$RELEASE_BRANCH",
    "source": "$LATEST_RELEASE_BRANCH",
    "sha": "$RELEASE_SHA"
  },
  "feature_branch": {
    "name": "$FEATURE_BRANCH",
    "source": "$MAIN_BRANCH",
    "sha": "$FEATURE_SHA"
  },
  "repo_path": "$REPO_ABS_PATH"
}
EOF
