# QA Deployment Sample Repository

This is a sample repository for testing the QA deployment automation agent. It mirrors your team's actual Liquibase QA deployment workflow with the same job structure, approval gates, and input parameters - but uses dummy implementations that are safe to run repeatedly.

## Purpose

- ✅ Test the `/deploy` skill without affecting production systems
- ✅ Learn the deployment workflow in a safe environment
- ✅ Demonstrate the automation to team members
- ✅ Practice handling edge cases and errors

## Workflow Structure

The sample workflow replicates your production workflow:

```
validate-inputs → precommit → validate → dry-run (optional)
                                      ↓
                                  provision (with approval gate!)
```

### Jobs

1. **validate-inputs**: Validates ticket ID, version, branch format, and consistency
2. **precommit**: Simulates pre-commit Liquibase checks
3. **validate**: Simulates Liquibase validation (changelog, SQL syntax, connections)
4. **dry-run**: Simulates SQL dry run analysis (only if `run_dry=true`)
5. **provision**: Simulates SQL provisioning (**requires manual approval!**)

## Quick Start

### 1. Set Up the Repository

Run the setup script to initialize the repository on GitHub:

```bash
cd deployment_agent/sample-repo
./setup.sh
```

The script will:
- Initialize a git repository
- Create sample release branches (release/v1.0.0, release/v1.1.0)
- Prompt for your GitHub username
- Create the repository on GitHub using `gh` CLI
- Push all branches and the workflow

### 2. Configure Approval Environment

After the repository is created on GitHub:

1. Go to: `https://github.com/YOUR_USERNAME/qa-deploy-sample`
2. Navigate to **Settings** → **Environments**
3. Click **New environment**
4. Name it: `qa-deployment-approval`
5. Under **Environment protection rules**, check:
   - ✅ **Required reviewers** (add yourself)
   - ✅ **Wait timer**: 0 minutes (or set a delay if desired)
6. Click **Save protection rules**

### 3. Test the Deployment

Use the `/deploy` skill:

```
/deploy DEB-12345 v1.0.0 release/v1.0.0 --repo-path deployment_agent/sample-repo
```

Or trigger manually via GitHub UI:

1. Go to **Actions** tab
2. Select **QA Deployment Sample Workflow**
3. Click **Run workflow**
4. Fill in inputs and click **Run workflow**
5. When it reaches the `provision` job, **approve it**

## Workflow Inputs

| Input | Required | Default | Example | Description |
|-------|----------|---------|---------|-------------|
| `ticket_id` | Yes | - | `DEB-12345` | Deployment ticket identifier |
| `version` | Yes | - | `v1.2.0` | Release version to deploy |
| `release_branch` | Yes | - | `release/v1.2.0` | Git release branch |
| `environment_name` | Yes | `qa` | `qa` | Target environment |
| `run_dry` | No | `false` | `true` | Execute dry run validation |
| `run_provision` | No | `true` | `true` | Execute SQL provisioning |

## Testing Scenarios

### Successful Deployment
```bash
/deploy DEB-12345 v1.0.0 release/v1.0.0 --repo-path deployment_agent/sample-repo
```

### Invalid Ticket Format
```bash
/deploy DEB-123 v1.0.0 release/v1.0.0 --repo-path deployment_agent/sample-repo
```

### Prerequisites Check
```bash
/deploy check --repo-path deployment_agent/sample-repo
```

## Repository Structure

```
sample-repo/
├── .github/workflows/qa-deploy.yml
├── release/
│   ├── v1.0.0/README.md
│   └── v1.1.0/README.md
├── .gitignore
├── README.md
└── setup.sh
```

## Next Steps

1. ✅ Run `./setup.sh` to create your sample repository on GitHub
2. ✅ Configure the `qa-deployment-approval` environment
3. ✅ Test with `/deploy DEB-12345 v1.0.0 release/v1.0.0`
4. ✅ Practice different scenarios

---

**Remember**: This is a **safe sandbox environment**. Feel free to experiment! 🎉
