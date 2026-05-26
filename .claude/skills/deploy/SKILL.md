---
name: deploy
description: Automate QA deployment - create branches and PR, or trigger workflow after PR merge
version: 3.2.0
---

# QA Deployment Automation Skill

Automates the QA deployment process in two modes:
1. **Create Mode**: Create branches and PR (uses GitHub MCP server)
2. **Trigger Mode**: Trigger workflow after PR is merged (uses gh CLI for workflows)

**Implementation**: This skill uses a hybrid approach:
- **GitHub MCP Server** for PR operations (create, read, status)
- **GitHub CLI (gh)** for workflow operations (trigger, list runs)

## Version History

**v3.2.0** (Current)
- ✅ Added intelligent change analysis and summarization
- ✅ LLM now reads git diffs and writes human-readable summaries
- ✅ PR descriptions include detailed change analysis by file
- ✅ Deployment summaries show what's being deployed
- 📝 Changes formatted as bullet points with specific details

**v3.1.0**
- ✅ Added tested Helper Functions Library with working sed patterns
- ✅ Added pre-flight checks: working directory clean validation
- ✅ Added error handling with automatic cleanup on failure
- ✅ Fixed URL parsing with verified sed patterns (no more regex failures)
- ✅ Added validation before making any repository changes
- 🎯 Optimized context usage by providing copy-paste ready code

**v3.0.0**
- Converted to use GitHub MCP server for PR operations
- Kept GitHub CLI for workflow operations (hybrid approach)

**v2.0.0**
- Original version using GitHub CLI for all operations

## Usage

### Mode 1: Create Branches and PR

```
/deploy <TICKET_ID> <VERSION> [OPTIONS]
```

**Parameters:**
- `TICKET_ID`: Deployment ticket (format: DEB-#####, e.g., DEB-12345)
- `VERSION`: Release version (format: vX.Y.Z, e.g., v1.2.0)

**Options:**
- `--repo-path <PATH>`: Path to repository (default: current directory)

**What it does:**
1. Finds the most recent existing release branch (by version number)
2. Creates new release branch `release/<VERSION>` from latest release
3. Creates feature branch `feature/<TICKET_ID>` from main/master
4. Creates PR: `feature/<TICKET_ID>` → `release/<VERSION>`
5. Returns PR URL for manual merge

**Examples:**
```
/deploy DEB-12345 v1.2.0
/deploy DEB-12345 v1.2.0 --repo-path ./my-repo
```

### Mode 2: Trigger Workflow After Merge

```
/deploy <PR_URL> [OPTIONS]
```

**Parameters:**
- `PR_URL`: GitHub PR URL (e.g., https://github.com/user/repo/pull/123)

**Options:**
- `--repo-path <PATH>`: Path to repository (default: current directory)
- `--workflow <NAME>`: Workflow file name (default: qa-deploy.yml)

**What it does:**
1. Checks if PR is merged
2. Extracts deployment parameters from PR (ticket ID, version, release branch)
3. Triggers GitHub Actions workflow
4. Returns workflow run URL

**Examples:**
```
/deploy https://github.com/user/repo/pull/123
/deploy https://github.com/user/repo/pull/123 --workflow qa-deploy.yml
```

### Check Prerequisites

```
/deploy check [--repo-path <PATH>]
```

Verifies that:
- GitHub MCP server is available
- GitHub CLI (gh) is installed (for workflow operations)
- GitHub CLI is authenticated
- Repository is accessible

**Example:**
```
/deploy check
```

## Workflow

### Mode 1: Create Branches and PR

When you run `/deploy DEB-12345 v1.2.0`, I will:

1. **Parse Parameters**: Extract ticket ID and version
2. **Validate Formats**:
   - ✅ Validate ticket ID format (DEB-#####)
   - ✅ Validate version format (vX.Y.Z)
3. **Find Latest Release**: Identify most recent release branch by version
4. **Create Release Branch**: `release/v1.2.0` from latest release
5. **Create Feature Branch**: `feature/DEB-12345` from main/master
6. **Push Branches**: Push both branches to remote
7. **Create PR**: Feature → Release
8. **Report Results**: Display PR URL and next steps

### Mode 2: Trigger After Merge

When you run `/deploy <PR_URL>`, I will:

1. **Parse PR URL**: Extract PR information
2. **Check PR Status**: Verify PR is merged
3. **Extract Parameters**: Get ticket ID, version, release branch from PR
4. **Trigger Workflow**: Run GitHub Actions workflow
5. **Report Results**: Display workflow run URL

## Helper Functions Library

Use these tested bash functions throughout the skill. These patterns are verified to work:

### Parse GitHub Remote URL

```bash
# Extract owner and repo from git remote URL
# Supports both HTTPS and SSH formats:
# - https://github.com/owner/repo.git
# - git@github.com:owner/repo.git

parse_github_remote() {
    local url="$1"
    local owner=$(echo "$url" | sed -E 's|.*github\.com[/:]([^/]+)/.*|\1|')
    local repo=$(echo "$url" | sed -E 's|.*github\.com[/:]([^/]+)/([^/.]+).*|\2|')
    echo "$owner"
    echo "$repo"
}

# Usage:
# read OWNER REPO < <(parse_github_remote "$REMOTE_URL")
# Or simpler:
OWNER=$(echo "$REMOTE_URL" | sed -E 's|.*github\.com[/:]([^/]+)/.*|\1|')
REPO=$(echo "$REMOTE_URL" | sed -E 's|.*github\.com[/:]([^/]+)/([^/.]+).*|\2|')
```

### Parse PR URL

```bash
# Extract owner, repo, and PR number from GitHub PR URL
# Format: https://github.com/owner/repo/pull/123

parse_pr_url() {
    local url="$1"
    local owner=$(echo "$url" | sed -E 's|.*github\.com/([^/]+)/.*|\1|')
    local repo=$(echo "$url" | sed -E 's|.*github\.com/[^/]+/([^/]+)/.*|\1|')
    local pr_number=$(echo "$url" | sed -E 's|.*/pull/([0-9]+).*|\1|')
    echo "$owner"
    echo "$repo"
    echo "$pr_number"
}

# Usage:
OWNER=$(echo "$PR_URL" | sed -E 's|.*github\.com/([^/]+)/.*|\1|')
REPO=$(echo "$PR_URL" | sed -E 's|.*github\.com/[^/]+/([^/]+)/.*|\1|')
PR_NUMBER=$(echo "$PR_URL" | sed -E 's|.*/pull/([0-9]+).*|\1|')
```

### Sort Release Branches by Semantic Version

```bash
# Find latest release branch by semantic version sort
# Input: List of branch names like "release/v1.0.0", "release/v2.1.0"
# Output: Latest version

find_latest_release() {
    local branches="$1"
    echo "$branches" | grep -E 'release/v[0-9]+\.[0-9]+\.[0-9]+' | \
        sed 's|release/||' | sort -V | tail -1
}

# Usage:
LATEST_VERSION=$(echo "$BRANCHES" | grep -E 'release/v[0-9]+\.[0-9]+\.[0-9]+' | \
    sed 's|release/||' | sort -V | tail -1)
LATEST_BRANCH="release/$LATEST_VERSION"
```

### Cleanup on Error

```bash
# Setup error handling with cleanup
# Call this at the start of Mode 1 (Create)

setup_error_handling() {
    local ticket_id="$1"
    local version="$2"
    
    cleanup_on_error() {
        echo ""
        echo "❌ Deployment failed, cleaning up branches..."
        
        # Delete remote branches if they were created
        git push origin --delete "feature/$ticket_id" 2>/dev/null && \
            echo "  ✅ Deleted remote feature/$ticket_id" || true
        git push origin --delete "release/$version" 2>/dev/null && \
            echo "  ✅ Deleted remote release/$version" || true
        
        # Delete local branches
        git branch -D "feature/$ticket_id" 2>/dev/null || true
        git branch -D "release/$version" 2>/dev/null || true
        
        # Return to main branch
        git checkout main 2>/dev/null || git checkout master 2>/dev/null || true
        
        echo ""
        echo "Cleanup complete. Please fix the error and try again."
    }
    
    trap cleanup_on_error ERR
}

# Usage: Call at the start of deployment
# setup_error_handling "$TICKET_ID" "$VERSION"
```

## Instructions for Claude

### Detecting Mode

First, detect which mode the user wants:

```python
# If first argument starts with "http" → Mode 2 (PR URL)
# If first argument matches "DEB-#####" → Mode 1 (Create)
# If first argument is "check" → Prerequisites check
```

### Mode 1: Create Branches and PR

#### Step 1: Parse Arguments

Extract parameters from user input:

```python
# Parse: /deploy DEB-12345 v1.2.0 --repo-path ./repo
# Extract: ticket_id, version, repo_path
```

Default values:
- `repo_path`: "." (current directory)

#### Step 2: Pre-flight Checks & Validation

**IMPORTANT: Validate everything before making any changes to the repository**

Run these checks in order:

```bash
# 1. Check working directory is clean (no uncommitted changes)
cd <repo_path>

if ! git diff-index --quiet HEAD -- 2>/dev/null; then
    echo "❌ Error: Repository has uncommitted changes"
    echo ""
    echo "Please commit or stash your changes before deployment:"
    echo "  git status"
    echo "  git add . && git commit -m 'Your message'"
    echo "  # or"
    echo "  git stash"
    exit 1
fi

# 2. Validate ticket format (DEB-#####)
if ! [[ "$ticket_id" =~ ^DEB-[0-9]{5}$ ]]; then
  echo "❌ Error: Invalid ticket ID format: '$ticket_id'"
  echo "Ticket ID must follow format DEB-##### with exactly 5 digits"
  echo "Example: DEB-12345"
  exit 1
fi

# 3. Validate version format (vX.Y.Z)
if ! [[ "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "❌ Error: Invalid version format: '$version'"
  echo "Version must follow format vX.Y.Z with 'v' prefix"
  echo "Example: v1.2.0"
  exit 1
fi

# 4. Setup error handling with cleanup
setup_error_handling "$ticket_id" "$version"
```

Display validation:

```
🚀 QA Deployment Agent - Create Mode
═══════════════════════════════════════

📋 Deployment Request
  Ticket ID:       DEB-12345
  Release Version: v1.2.0

🔍 Pre-flight checks...

  ✅ Working Directory Clean
  ✅ Ticket ID Format
  ✅ Version Format
  ✅ Error Handling Enabled
```

If any validation fails, show error and stop immediately before making changes.

#### Step 3: Find Latest Release

**Get repository owner and name from git remote:**

```bash
# Extract owner/repo from git remote URL using tested sed patterns
cd <repo_path>
REMOTE_URL=$(git remote get-url origin)

# Parse using helper functions (see Helper Functions Library above)
OWNER=$(echo "$REMOTE_URL" | sed -E 's|.*github\.com[/:]([^/]+)/.*|\1|')
REPO=$(echo "$REMOTE_URL" | sed -E 's|.*github\.com[/:]([^/]+)/([^/.]+).*|\2|')

if [ -z "$OWNER" ] || [ -z "$REPO" ]; then
    echo "❌ Error: Could not parse GitHub owner/repo from remote URL: $REMOTE_URL"
    exit 1
fi

echo "Repository: $OWNER/$REPO"
```

**Use GitHub MCP to list branches and find latest release:**

```
Call: mcp__github__list_branches
Parameters:
  - owner: <OWNER>
  - repo: <REPO>

# Parse the JSON response to extract release branches
# Filter for branches matching "release/v*" pattern
# Sort by semantic version to find the latest

# Example parsing:
BRANCHES=$(echo "$MCP_RESPONSE" | jq -r '.[].name' | grep '^release/v')
LATEST_VERSION=$(echo "$BRANCHES" | sed 's|release/||' | sort -V | tail -1)
LATEST_BRANCH="release/$LATEST_VERSION"

if [ -z "$LATEST_BRANCH" ]; then
    echo "❌ Error: No existing release branches found"
    echo ""
    echo "Create your first release branch manually:"
    echo "  git checkout -b release/v1.0.0"
    echo "  git push -u origin release/v1.0.0"
    exit 1
fi
```

Display:

```
🔍 Finding latest release branch...

  Found: release/v1.1.0
  Will create release/v1.2.0 from release/v1.1.0
```

#### Step 4: Create Branches

```bash
# Create release and feature branches
bash "$SKILL_DIR/scripts/create_branches.sh" <ticket_id> <version> --repo-path <repo_path>
```

Display progress:

```
🌿 Creating branches...

  ✅ Created release/v1.2.0 from release/v1.1.0
  ✅ Created feature/DEB-12345 from main
  ✅ Pushed branches to remote
```

#### Step 5: Analyze Changes and Create Pull Request

Add a commit to the feature branch before creating the PR to ensure that both branches are not identical:

```bash
cd <repo_path>
git checkout feature/<ticket_id>
echo "Deployment request for <ticket_id>" > .deployment-marker
git add .deployment-marker
git commit -m "[<ticket_id>] Prepare for deployment to <version>"
git push origin feature/<ticket_id>
```

**Analyze code changes:**

1. Get the diff between release branch and feature branch:
   ```bash
   git diff release/<version>...feature/<ticket_id> --stat
   git diff release/<version>...feature/<ticket_id> --name-only
   ```

2. **Review the actual changes** in each modified file:
   ```bash
   # For each changed file, examine the diff
   git diff release/<version>...feature/<ticket_id> -- <file_path>
   ```

3. **Write a human-readable summary** of what changed:
   - For each modified file, describe WHAT was changed and WHY
   - Include specific function names, class names, or components modified
   - Explain the purpose of new files
   - Note any deleted files
   - Format as bullet points by file

   Example format:
   ```
   - **src/api/auth.py**: Added JWT token validation in `authenticate_user()` function
   - **src/models/user.py**: Added `last_login` timestamp field to User model
   - **tests/test_auth.py**: Added unit tests for token expiration handling
   - **config/settings.py**: Updated session timeout from 30min to 60min
   ```

**Create PR using GitHub MCP with analyzed changes:**

```
Call: mcp__github__create_pull_request
Parameters:
  - owner: <extracted from remote>
  - repo: <extracted from remote>
  - title: "[<ticket_id>] Merge to release/<version>"
  - body: |
      ## Deployment Request
      
      **Ticket**: <ticket_id>
      **Target Release**: release/<version>
      
      ## Changes Summary
      
      <Your analyzed bullet-point summary of changes by file>
      
      ## Statistics
      
      - Files changed: <count>
      - Insertions: <count>
      - Deletions: <count>
      
      ---
      
      🤖 Created by QA Deployment Agent (via MCP)
  - head: feature/<ticket_id>
  - base: release/<version>
```

**Important**: Take the time to actually read and understand the git diff output. Write a clear, concise summary that a human reviewer can quickly understand without looking at the raw diff.

Display result:

```
📝 Creating pull request...

  ✅ PR Created: feature/DEB-12345 → release/v1.2.0

✨ Branches and PR created successfully!

📊 Summary
  Ticket ID:       DEB-12345
  Release Version: v1.2.0
  Feature Branch:  feature/DEB-12345
  Release Branch:  release/v1.2.0
  PR Number:       #123
  PR URL:          https://github.com/user/repo/pull/123

🔔 Next Steps:
  1. Review and merge the PR
  2. After merge, run: /deploy https://github.com/user/repo/pull/123
```

#### Step 6: Handle Errors

If branch creation fails:

```
❌ Error: Release branch 'release/v1.2.0' already exists

💡 This version may have already been deployed.
   Check existing branches: git branch -a | grep release
```

If no existing releases found:

```
❌ Error: No existing release branches found

💡 Create your first release branch manually:
   git checkout -b release/v1.0.0
   git push -u origin release/v1.0.0
```

### Mode 2: Trigger Workflow After Merge

#### Step 1: Parse PR URL

Extract PR URL from user input:

```python
# Parse: /deploy https://github.com/user/repo/pull/123 --workflow qa-deploy.yml
# Extract: pr_url, repo_path, workflow_name
```

Default values:
- `repo_path`: "." (current directory)
- `workflow_name`: "qa-deploy.yml"

#### Step 2: Check PR Status

**Parse PR URL to extract owner, repo, and PR number:**

```bash
# Extract from URL: https://github.com/owner/repo/pull/123
# Use tested sed patterns from Helper Functions Library

OWNER=$(echo "$PR_URL" | sed -E 's|.*github\.com/([^/]+)/.*|\1|')
REPO=$(echo "$PR_URL" | sed -E 's|.*github\.com/[^/]+/([^/]+)/.*|\1|')
PR_NUMBER=$(echo "$PR_URL" | sed -E 's|.*/pull/([0-9]+).*|\1|')

if [ -z "$OWNER" ] || [ -z "$REPO" ] || [ -z "$PR_NUMBER" ]; then
    echo "❌ Error: Invalid GitHub PR URL format"
    echo "Expected format: https://github.com/owner/repo/pull/123"
    exit 1
fi

echo "Parsed PR URL:"
echo "  Owner: $OWNER"
echo "  Repo: $REPO"
echo "  PR Number: $PR_NUMBER"
```

**Use GitHub MCP to get PR details:**

```
Call: mcp__github__pull_request_read
Parameters:
  - method: "get"
  - owner: <OWNER>
  - repo: <REPO>
  - pullNumber: <PR_NUMBER (as number, not string)>
```

**Extract deployment parameters from PR:**

```bash
# Parse ticket ID from PR title (format: [DEB-12345] ...)
TICKET_ID=$(echo "$PR_TITLE" | sed -E 's/.*\[([A-Z]+-[0-9]+)\].*/\1/')

# Parse version from base branch (format: release/vX.Y.Z)
VERSION=$(echo "$BASE_BRANCH" | sed -E 's|release/(v[0-9]+\.[0-9]+\.[0-9]+)|\1|')

RELEASE_BRANCH="$BASE_BRANCH"

if [ -z "$TICKET_ID" ] || [ -z "$VERSION" ]; then
    echo "❌ Error: Could not extract deployment parameters from PR"
    echo "  Title: $PR_TITLE"
    echo "  Base: $BASE_BRANCH"
    exit 1
fi
```

**Check if PR is merged:**
- Check if `merged` field is true in MCP response
- If not merged, stop immediately

Display:

```
🚀 QA Deployment Agent - Trigger Mode
═══════════════════════════════════════

📋 PR Details
  PR URL:    https://github.com/user/repo/pull/123
  PR Number: #123
  Status:    MERGED

🔍 Checking PR status...

  ✅ PR is merged
  ✅ Extracted ticket ID: DEB-12345
  ✅ Extracted version: v1.2.0
  ✅ Release branch: release/v1.2.0
```

If PR is not merged:

```
❌ PR is not merged yet

💡 Please merge the PR before triggering deployment.
   PR URL: https://github.com/user/repo/pull/123

Deployment aborted.
```

**Stop here if PR is not merged.**

#### Step 3: Analyze Changes and Trigger Workflow

**Analyze what's being deployed:**

```bash
cd <repo_path>

# Get the changes that are in the release branch
git fetch origin
git checkout <release_branch>

# Get diff from previous release or main
# Find what commits/changes are in this release
git log origin/main..<release_branch> --oneline --no-merges | head -10
```

**Review the changes:**

1. Look at the git diff or PR body from the previous step
2. If PR body already contains the changes summary, extract it
3. Otherwise, analyze the commits and create a brief summary

**Display changes before triggering:**

```
📝 Changes in this deployment:

<Bullet-point summary of changes from PR or commits>
```

**Trigger workflow:**

```bash
# Trigger workflow with extracted parameters
bash "$SKILL_DIR/scripts/trigger_workflow.sh" <ticket_id> <version> <release_branch> <repo_path> <workflow_name>
```

Display:

```
🎯 Triggering GitHub Actions workflow...

  Workflow: qa-deploy.yml
  Run ID:   8765432109
  URL:      https://github.com/org/repo/actions/runs/8765432109
  Status:   queued

✨ Deployment initiated successfully!

📊 Summary
  Ticket ID:       DEB-12345
  Release Version: v1.2.0
  Release Branch:  release/v1.2.0
  PR Number:       #123
  
📝 Deploying Changes:
  <Brief summary of what's being deployed>

🔗 Monitor deployment: https://github.com/org/repo/actions/runs/8765432109
```

#### Step 4: Handle Errors

If workflow triggering fails:

```
❌ Failed to Trigger Workflow

Error: <error_message>

💡 Troubleshooting:
  - Verify GitHub CLI is authenticated: gh auth status
  - Check workflow file exists: ls .github/workflows/qa-deploy.yml
  - Ensure you have write permissions to the repository
  - Verify workflow_dispatch trigger is enabled in the workflow file
```

### Prerequisites Check Mode

When user runs `/deploy check`:

**Check GitHub MCP Server:**
```
Try to call: mcp__github__get_me
If successful: MCP server is available and authenticated
If fails: MCP server not available or not authenticated
```

**Check GitHub CLI (for workflows):**
```bash
# Check if gh is installed
gh --version

# Check if gh is authenticated
gh auth status
```

**Check Repository Access:**
```bash
cd <repo_path>
git rev-parse --git-dir  # Verify it's a git repo
git remote get-url origin  # Verify remote exists
```

Display:

```
🔍 Running Prerequisites Check...

✅ GitHub MCP Server (for PR operations)
✅ GitHub CLI Availability (for workflow operations)
✅ GitHub Authentication
✅ Repository Access

✅ All prerequisites met!
```

## Error Handling

### GitHub MCP Server Not Available

```
❌ Error: GitHub MCP server not available

Please ensure GitHub MCP server is configured:
  1. Add GitHub MCP server to your Claude configuration
  2. Provide a GitHub personal access token
  3. Restart Claude Code

For PR operations, the GitHub MCP server must be available.
For workflow operations, GitHub CLI (gh) is still required.
```

### GitHub CLI Not Installed

```
❌ Error: GitHub CLI (gh) not found

Please install GitHub CLI (required for workflow operations):
  macOS:   brew install gh
  Linux:   See https://cli.github.com/manual/installation
  Windows: See https://cli.github.com/manual/installation
```

### Not Authenticated

```
❌ Error: GitHub CLI not authenticated

Please authenticate with GitHub:
  gh auth login

Follow the prompts to complete authentication.
```

### Invalid Ticket Format

```
❌ Error: Invalid ticket ID format: 'DEB-123'

Ticket ID must follow format DEB-##### with exactly 5 digits
Example: DEB-12345
```

### Invalid Version Format

```
❌ Error: Invalid version format: '1.2.0'

Version must follow format vX.Y.Z with 'v' prefix
Example: v1.2.0
```

### Branch Already Exists

```
❌ Error: Release branch 'release/v1.2.0' already exists

This version may have already been deployed.
Check existing branches: git branch -a | grep release
```

### No Existing Releases

```
❌ Error: No existing release branches found

Create your first release branch:
  git checkout -b release/v1.0.0
  git push -u origin release/v1.0.0
```

### PR Not Merged

```
❌ Error: PR is not merged yet

Please merge the PR before triggering deployment.
PR URL: https://github.com/user/repo/pull/123
```

## Helper Functions

### Extract Owner and Repo from Git Remote

Use this bash snippet to extract owner and repo from git remote URL:

```bash
cd <repo_path>
REMOTE_URL=$(git remote get-url origin)

# Extract owner/repo from URL
# Supports: https://github.com/owner/repo.git
#           git@github.com:owner/repo.git
if [[ "$REMOTE_URL" =~ github\.com[:/]([^/]+)/([^/\.]+) ]]; then
    OWNER="${BASH_REMATCH[1]}"
    REPO="${BASH_REMATCH[2]}"
else
    echo "Error: Could not parse GitHub owner/repo from remote URL: $REMOTE_URL"
    exit 1
fi
```

### Parse PR URL

Extract owner, repo, and PR number from GitHub PR URL:

```bash
# URL format: https://github.com/owner/repo/pull/123
if [[ "$PR_URL" =~ github\.com/([^/]+)/([^/]+)/pull/([0-9]+) ]]; then
    OWNER="${BASH_REMATCH[1]}"
    REPO="${BASH_REMATCH[2]}"
    PR_NUMBER="${BASH_REMATCH[3]}"
else
    echo "Error: Invalid GitHub PR URL format"
    exit 1
fi
```

### Sort Release Branches by Semantic Version

Use bash version sort to find latest release:

```bash
# Given a list of release branches like: release/v1.0.0, release/v1.1.0, release/v2.0.0
# Extract versions and sort
LATEST=$(echo "$BRANCHES" | grep -E 'release/v[0-9]+\.[0-9]+\.[0-9]+' | \
         sed 's|release/||' | sort -V | tail -1)
LATEST_BRANCH="release/$LATEST"
```

## Notes for Claude

- **Hybrid Implementation**: This skill uses GitHub MCP server for PR operations and GitHub CLI for workflow operations
- **Mode Detection**: Always check if first argument is a URL (Mode 2) or ticket ID (Mode 1)
- **Use Helper Functions**: Always use the tested sed patterns from the Helper Functions Library section. Do NOT attempt to use bash regex `[[ =~ ]]` for URL parsing - it fails. Use `sed -E` patterns instead.
- **Pre-flight Checks**: In Mode 1, always check working directory is clean BEFORE creating any branches
- **Error Handling**: Setup error handling with cleanup function at the start of Mode 1
- **Change Analysis**: CRITICAL - Always analyze the actual code changes and write human-readable summaries
  - Use `git diff` to see what changed in each file
  - Read the diffs and understand what was modified
  - Write bullet-point summaries by file explaining WHAT changed and WHY
  - Include specific function/class/component names
  - This summary goes in PR body and deployment summary
- **Mode 1**: 
  - Run pre-flight checks first (working dir clean, format validation)
  - Setup error handling with cleanup on failure
  - Use git commands for branch operations
  - Use `mcp__github__list_branches` to find latest release
  - **ANALYZE CHANGES**: Get git diff and write human-readable summary
  - Use `mcp__github__create_pull_request` with detailed change summary in body
  - Extract owner/repo using: `sed -E 's|.*github\.com[/:]([^/]+)/.*|\1|'`
- **Mode 2**: 
  - Parse PR URL using: `sed -E 's|.*/pull/([0-9]+).*|\1|'` for PR number
  - Use `mcp__github__pull_request_read` to check PR status and extract parameters
  - **EXTRACT CHANGES**: Get changes from PR body or analyze commits
  - Display what's being deployed before triggering workflow
  - Extract ticket/version using sed patterns, not bash regex
  - Use bash script with `gh workflow run` and `gh run list` for workflow operations
- **Error Messages**: Provide clear, actionable guidance with specific commands
- **PR URL**: Always return the PR URL in Mode 1 so user knows where to merge
- **Workflow URL**: Always return the workflow run URL in Mode 2 so user can monitor
- **Owner/Repo Extraction**: Always use sed patterns from Helper Functions - they are verified to work
- **Validation**: Mode 1 validates format AND working directory state, Mode 2 checks PR merge status
- **Cleanup on Failure**: If any step fails in Mode 1, error handling will automatically cleanup created branches
- **Context Efficiency**: Limit git diff output to reasonable size (use --stat, --name-only, or limit lines)

## Testing

### Test Mode 1 (Create Branches and PR)

```
/deploy DEB-12345 v1.2.0 --repo-path deployment_agent/sample-repo
```

Expected output:
- Creates release/v1.2.0 from latest release
- Creates feature/DEB-12345 from main
- Creates PR
- Returns PR URL

### Test Mode 2 (Trigger After Merge)

```
# First, merge the PR manually on GitHub
/deploy https://github.com/user/repo/pull/123 --repo-path deployment_agent/sample-repo
```

Expected output:
- Checks PR is merged
- Extracts deployment parameters
- Triggers workflow
- Returns workflow URL

### Test Prerequisites

```
/deploy check
```

Expected output:
- Checks GitHub CLI
- Checks authentication
- Checks repository access

### Test Error Cases

```
# Invalid ticket
/deploy DEB-123 v1.2.0

# Invalid version
/deploy DEB-12345 1.2.0

# PR not merged yet
/deploy https://github.com/user/repo/pull/123
```
