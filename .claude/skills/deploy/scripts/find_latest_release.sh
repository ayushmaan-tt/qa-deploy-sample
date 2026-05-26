#!/usr/bin/env bash
#
# Find Latest Release Branch
#
# Finds the most recent release branch by version number (semantic versioning)
#
# Usage:
#   ./find_latest_release.sh [--repo-path PATH]
#
# Returns:
#   JSON with latest release branch name and version

set -euo pipefail

REPO_PATH="."

# Parse arguments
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

# Get all release branches (local + remote)
BRANCHES=$(git branch -a | grep -E 'release/v[0-9]+\.[0-9]+\.[0-9]+' | sed 's|remotes/origin/||' | sed 's|^[* ]*||' | sort -u)

if [ -z "$BRANCHES" ]; then
    echo "{\"error\": \"No release branches found\", \"branch\": null, \"version\": null}" >&2
    exit 1
fi

# Extract versions and find the latest
LATEST_VERSION=""
LATEST_BRANCH=""

while IFS= read -r branch; do
    # Extract version from branch name (release/vX.Y.Z)
    version=$(echo "$branch" | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+')

    if [ -z "$LATEST_VERSION" ]; then
        LATEST_VERSION="$version"
        LATEST_BRANCH="$branch"
    else
        # Compare versions using sort -V (version sort)
        if [ "$(printf '%s\n' "$version" "$LATEST_VERSION" | sort -V | tail -1)" = "$version" ]; then
            LATEST_VERSION="$version"
            LATEST_BRANCH="$branch"
        fi
    fi
done <<< "$BRANCHES"

# Return JSON
cat <<EOF
{
  "branch": "$LATEST_BRANCH",
  "version": "$LATEST_VERSION",
  "all_releases": [
$(echo "$BRANCHES" | sed 's/^/    "/' | sed 's/$/"/' | paste -sd ',' -)
  ]
}
EOF
