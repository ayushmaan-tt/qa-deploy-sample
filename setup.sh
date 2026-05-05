#!/usr/bin/env bash
#
# Sample Repository Setup Script
#
# This script initializes a sample QA deployment repository on GitHub for testing
# the deployment automation agent.
#
# Usage:
#   ./setup.sh
#

set -euo pipefail

echo "🚀 QA Deployment Sample Repository Setup"
echo "=========================================="
echo ""

# Check if gh CLI is installed
if ! command -v gh &> /dev/null; then
    echo "❌ Error: GitHub CLI (gh) is not installed"
    echo ""
    echo "Please install it first:"
    echo "  macOS:   brew install gh"
    echo "  Linux:   See https://cli.github.com/manual/installation"
    echo "  Windows: See https://cli.github.com/manual/installation"
    exit 1
fi

# Check if gh is authenticated
if ! gh auth status &> /dev/null; then
    echo "❌ Error: GitHub CLI is not authenticated"
    echo ""
    echo "Please authenticate first:"
    echo "  gh auth login"
    exit 1
fi

# Prompt for GitHub username
echo "📝 Enter your GitHub username:"
read -r GITHUB_USER

if [ -z "$GITHUB_USER" ]; then
    echo "❌ Error: GitHub username is required"
    exit 1
fi

REPO_NAME="qa-deploy-sample"

echo ""
echo "Will create repository: $GITHUB_USER/$REPO_NAME"
echo ""
echo "This will:"
echo "  1. Initialize git repository"
echo "  2. Create release branches (release/v1.0.0, release/v1.1.0)"
echo "  3. Create GitHub repository '$REPO_NAME'"
echo "  4. Push all branches to GitHub"
echo ""
read -p "Continue? (yes/no): " -r CONFIRM

if [[ ! $CONFIRM =~ ^[Yy](es)?$ ]]; then
    echo "Setup cancelled."
    exit 0
fi

echo ""
echo "🔧 Initializing git repository..."

# Initialize git if not already initialized
if [ ! -d ".git" ]; then
    git init
    echo "✅ Git initialized"
else
    echo "✅ Git already initialized"
fi

# Configure git user if not set
if ! git config user.name &> /dev/null; then
    git config user.name "$GITHUB_USER"
fi
if ! git config user.email &> /dev/null; then
    git config user.email "$GITHUB_USER@users.noreply.github.com"
fi

# Create main branch with initial content
echo ""
echo "📝 Creating main branch..."
git checkout -b main 2>/dev/null || git checkout main

# Stage all files
git add .

# Commit if there are changes
if git diff --cached --quiet; then
    echo "✅ No changes to commit on main"
else
    git commit -m "Initial commit: QA deployment sample repository"
    echo "✅ Initial commit created"
fi

# Create release/v1.0.0 branch
echo ""
echo "🌿 Creating release/v1.0.0 branch..."
git checkout -b release/v1.0.0 2>/dev/null || git checkout release/v1.0.0

# Ensure release directory exists
if [ ! -f "release/v1.0.0/README.md" ]; then
    mkdir -p release/v1.0.0
    echo "# Release v1.0.0" > release/v1.0.0/README.md
    git add release/v1.0.0/
    git commit -m "Add release v1.0.0" || echo "✅ Release v1.0.0 already committed"
else
    echo "✅ Release v1.0.0 already exists"
fi

# Create release/v1.1.0 branch
echo ""
echo "🌿 Creating release/v1.1.0 branch..."
git checkout -b release/v1.1.0 2>/dev/null || git checkout release/v1.1.0

# Ensure release directory exists
if [ ! -f "release/v1.1.0/README.md" ]; then
    mkdir -p release/v1.1.0
    echo "# Release v1.1.0" > release/v1.1.0/README.md
    git add release/v1.1.0/
    git commit -m "Add release v1.1.0" || echo "✅ Release v1.1.0 already committed"
else
    echo "✅ Release v1.1.0 already exists"
fi

# Go back to main
git checkout main

# Create GitHub repository
echo ""
echo "🏗️  Creating GitHub repository..."

if gh repo view "$GITHUB_USER/$REPO_NAME" &> /dev/null; then
    echo "⚠️  Repository $GITHUB_USER/$REPO_NAME already exists"
    read -p "Push to existing repository? (yes/no): " -r PUSH_CONFIRM
    if [[ ! $PUSH_CONFIRM =~ ^[Yy](es)?$ ]]; then
        echo "Setup cancelled."
        exit 0
    fi
else
    gh repo create "$REPO_NAME" --public --source=. --remote=origin --description="Sample repository for testing QA deployment automation"
    echo "✅ Repository created"
fi

# Push all branches
echo ""
echo "📤 Pushing branches to GitHub..."

git push -u origin main 2>/dev/null || git push origin main
echo "✅ Pushed main"

git push -u origin release/v1.0.0 2>/dev/null || git push origin release/v1.0.0
echo "✅ Pushed release/v1.0.0"

git push -u origin release/v1.1.0 2>/dev/null || git push origin release/v1.1.0
echo "✅ Pushed release/v1.1.0"

echo ""
echo "✨ Setup complete!"
echo ""
echo "📍 Repository: https://github.com/$GITHUB_USER/$REPO_NAME"
echo ""
echo "🔐 Next steps:"
echo "  1. Go to: https://github.com/$GITHUB_USER/$REPO_NAME/settings/environments"
echo "  2. Create environment: 'qa-deployment-approval'"
echo "  3. Add yourself as required reviewer"
echo "  4. Test with: /deploy DEB-12345 v1.0.0 release/v1.0.0 --repo-path deployment_agent/sample-repo"
echo ""
echo "📖 See README.md for detailed instructions"
