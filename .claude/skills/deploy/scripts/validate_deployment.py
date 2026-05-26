#!/usr/bin/env python3
"""
QA Deployment Validation Script

This script validates deployment parameters and repository state before
triggering GitHub Actions workflows. Uses Python stdlib only - no external dependencies.

Usage:
    python validate_deployment.py DEB-12345 v1.2.0 release/v1.2.0 [--repo-path .]
    python validate_deployment.py --check  # Prerequisites check only
"""

import re
import subprocess
import sys
import json
import argparse
from dataclasses import dataclass, field, asdict
from datetime import datetime
from enum import Enum
from typing import Optional, List
import os


class ValidationStatus(Enum):
    """Status of a validation step"""
    PENDING = "PENDING"
    IN_PROGRESS = "IN_PROGRESS"
    PASSED = "PASSED"
    FAILED = "FAILED"


@dataclass
class DeploymentRequest:
    """Represents a deployment operation"""
    ticket_id: str
    release_version: str
    release_branch: str
    requestor: Optional[str] = None
    timestamp: str = field(default_factory=lambda: datetime.utcnow().isoformat() + "Z")
    repo_path: str = "."


@dataclass
class ValidationStep:
    """Represents a single validation check"""
    name: str
    status: ValidationStatus = ValidationStatus.PENDING
    error_message: Optional[str] = None
    error_guidance: Optional[str] = None
    duration_ms: Optional[int] = None


@dataclass
class DeploymentResult:
    """Complete result of deployment validation"""
    request: DeploymentRequest
    validation_steps: List[ValidationStep]
    overall_status: str
    total_duration_ms: int
    error_summary: Optional[str] = None


# =============================================================================
# Validation Functions
# =============================================================================

def validate_ticket_format(ticket_id: str) -> ValidationStep:
    """Validate ticket ID matches DEB-##### format"""
    step = ValidationStep(name="Validate Ticket Format")
    start_time = datetime.utcnow()

    pattern = r'^DEB-\d{5}$'
    if re.match(pattern, ticket_id):
        step.status = ValidationStatus.PASSED
    else:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Invalid ticket ID format: '{ticket_id}'"
        step.error_guidance = "Ticket ID must follow format DEB-##### with exactly 5 digits (e.g., DEB-12345)"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def validate_version_format(version: str) -> ValidationStep:
    """Validate release version matches vX.Y.Z format"""
    step = ValidationStep(name="Validate Version Format")
    start_time = datetime.utcnow()

    pattern = r'^v\d+\.\d+\.\d+$'
    if re.match(pattern, version):
        step.status = ValidationStatus.PASSED
    else:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Invalid version format: '{version}'"
        step.error_guidance = "Version must follow semantic versioning format vX.Y.Z (e.g., v1.2.0)"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def validate_branch_format(branch: str) -> ValidationStep:
    """Validate branch name matches release/vX.Y.Z format"""
    step = ValidationStep(name="Validate Branch Format")
    start_time = datetime.utcnow()

    pattern = r'^release/v\d+\.\d+\.\d+$'
    if re.match(pattern, branch):
        step.status = ValidationStatus.PASSED
    else:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Invalid branch format: '{branch}'"
        step.error_guidance = "Branch must follow format release/vX.Y.Z (e.g., release/v1.2.0)"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def check_branch_exists(branch: str, repo_path: str = ".") -> ValidationStep:
    """Verify release branch exists in repository"""
    step = ValidationStep(name="Check Branch Existence")
    start_time = datetime.utcnow()

    try:
        # Check both local and remote branches
        result = subprocess.run(
            ["git", "-C", repo_path, "branch", "-a"],
            capture_output=True,
            text=True,
            check=True
        )

        # Look for the branch in local or remote listings
        branches = result.stdout
        branch_found = any(
            branch in line or f"remotes/origin/{branch}" in line
            for line in branches.split('\n')
        )

        if branch_found:
            step.status = ValidationStatus.PASSED
        else:
            step.status = ValidationStatus.FAILED
            step.error_message = f"Branch '{branch}' not found in repository"
            step.error_guidance = f"Create the branch with: git checkout -b {branch}"

    except subprocess.CalledProcessError as e:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Failed to check branches: {e.stderr}"
        step.error_guidance = "Ensure you are in a valid git repository"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def validate_version_consistency(version: str, branch: str) -> ValidationStep:
    """Verify version in branch name matches release version"""
    step = ValidationStep(name="Verify Version Consistency")
    start_time = datetime.utcnow()

    # Extract version from branch name (release/vX.Y.Z -> vX.Y.Z)
    branch_version = branch.replace("release/", "")

    if branch_version == version:
        step.status = ValidationStatus.PASSED
    else:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Branch version '{branch_version}' does not match release version '{version}'"
        step.error_guidance = f"Ensure branch name is release/{version}"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def check_repository_state(repo_path: str = ".") -> ValidationStep:
    """Validate repository has clean working tree"""
    step = ValidationStep(name="Check Repository State")
    start_time = datetime.utcnow()

    try:
        # Check for uncommitted changes
        result = subprocess.run(
            ["git", "-C", repo_path, "status", "--porcelain"],
            capture_output=True,
            text=True,
            check=True
        )

        if result.stdout.strip():
            step.status = ValidationStatus.FAILED
            step.error_message = "Repository has uncommitted changes"
            step.error_guidance = "Commit or stash changes before deployment:\n  git status\n  git add . && git commit -m 'Your message'\n  # or\n  git stash"
        else:
            # Check if in detached HEAD state
            head_result = subprocess.run(
                ["git", "-C", repo_path, "symbolic-ref", "-q", "HEAD"],
                capture_output=True,
                text=True
            )

            if head_result.returncode != 0:
                step.status = ValidationStatus.FAILED
                step.error_message = "Repository is in detached HEAD state"
                step.error_guidance = "Checkout a branch before deployment:\n  git checkout main"
            else:
                step.status = ValidationStatus.PASSED

    except subprocess.CalledProcessError as e:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Failed to check repository state: {e.stderr}"
        step.error_guidance = "Ensure you are in a valid git repository"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


# =============================================================================
# Prerequisite Checks (User Story 3)
# =============================================================================

def check_gh_cli_installed() -> ValidationStep:
    """Verify GitHub CLI is installed and available"""
    step = ValidationStep(name="GitHub CLI Availability")
    start_time = datetime.utcnow()

    try:
        result = subprocess.run(
            ["gh", "--version"],
            capture_output=True,
            text=True,
            check=True
        )
        step.status = ValidationStatus.PASSED
    except (subprocess.CalledProcessError, FileNotFoundError):
        step.status = ValidationStatus.FAILED
        step.error_message = "GitHub CLI (gh) not found"
        step.error_guidance = """Please install GitHub CLI:
  macOS:   brew install gh
  Linux:   See https://cli.github.com/manual/installation
  Windows: See https://cli.github.com/manual/installation"""

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def check_gh_authentication() -> ValidationStep:
    """Verify GitHub CLI is authenticated"""
    step = ValidationStep(name="GitHub Authentication")
    start_time = datetime.utcnow()

    try:
        result = subprocess.run(
            ["gh", "auth", "status"],
            capture_output=True,
            text=True,
            check=True
        )
        step.status = ValidationStatus.PASSED
    except subprocess.CalledProcessError:
        step.status = ValidationStatus.FAILED
        step.error_message = "GitHub CLI not authenticated"
        step.error_guidance = """Please authenticate with GitHub:
  gh auth login

Follow the prompts to complete authentication."""

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


def check_repository_access(repo_path: str = ".") -> ValidationStep:
    """Verify repo_path is a valid git repository"""
    step = ValidationStep(name="Repository Access")
    start_time = datetime.utcnow()

    try:
        result = subprocess.run(
            ["git", "-C", repo_path, "rev-parse", "--git-dir"],
            capture_output=True,
            text=True,
            check=True
        )
        step.status = ValidationStatus.PASSED
    except subprocess.CalledProcessError:
        step.status = ValidationStatus.FAILED
        step.error_message = f"Path '{repo_path}' is not a valid git repository"
        step.error_guidance = "Ensure the repository path is correct or initialize a git repository:\n  git init"

    duration = (datetime.utcnow() - start_time).total_seconds() * 1000
    step.duration_ms = int(duration)
    return step


# =============================================================================
# Main Validation Orchestration
# =============================================================================

def run_prerequisite_checks(repo_path: str = ".") -> List[ValidationStep]:
    """Run all prerequisite checks before format validation"""
    steps = []

    # Check GitHub CLI availability
    gh_check = check_gh_cli_installed()
    steps.append(gh_check)
    if gh_check.status == ValidationStatus.FAILED:
        return steps  # Stop if gh not installed

    # Check GitHub authentication
    auth_check = check_gh_authentication()
    steps.append(auth_check)
    if auth_check.status == ValidationStatus.FAILED:
        return steps  # Stop if not authenticated

    # Check repository access
    repo_check = check_repository_access(repo_path)
    steps.append(repo_check)
    if repo_check.status == ValidationStatus.FAILED:
        return steps  # Stop if repo invalid

    return steps


def run_format_validations(request: DeploymentRequest) -> List[ValidationStep]:
    """Run all format validation checks"""
    steps = []

    # Format validations (fast, no external calls)
    steps.append(validate_ticket_format(request.ticket_id))
    steps.append(validate_version_format(request.release_version))
    steps.append(validate_branch_format(request.release_branch))

    # Stop if any format validation failed
    if any(step.status == ValidationStatus.FAILED for step in steps):
        return steps

    # Branch and repository checks (require git operations)
    steps.append(check_branch_exists(request.release_branch, request.repo_path))

    # Stop if branch doesn't exist
    if steps[-1].status == ValidationStatus.FAILED:
        return steps

    steps.append(validate_version_consistency(request.release_version, request.release_branch))
    steps.append(check_repository_state(request.repo_path))

    return steps


def get_git_user() -> Optional[str]:
    """Get the current git user name"""
    try:
        result = subprocess.run(
            ["git", "config", "user.name"],
            capture_output=True,
            text=True,
            check=True
        )
        return result.stdout.strip()
    except subprocess.CalledProcessError:
        return None


def log_validation_attempt(result: DeploymentResult, log_file: str = "deployment.log"):
    """Log validation attempt to file for audit trail"""
    try:
        log_dir = os.path.dirname(log_file)
        if log_dir and not os.path.exists(log_dir):
            os.makedirs(log_dir)

        with open(log_file, 'a') as f:
            log_entry = {
                "timestamp": result.request.timestamp,
                "ticket_id": result.request.ticket_id,
                "version": result.request.release_version,
                "branch": result.request.release_branch,
                "requestor": result.request.requestor,
                "status": result.overall_status,
                "duration_ms": result.total_duration_ms,
                "error": result.error_summary
            }
            f.write(json.dumps(log_entry) + "\n")
    except Exception as e:
        # Don't fail validation if logging fails
        print(f"Warning: Failed to write log: {e}", file=sys.stderr)


def main():
    """Main entry point for validation script"""
    parser = argparse.ArgumentParser(
        description="Validate QA deployment parameters and repository state"
    )
    parser.add_argument("ticket_id", nargs='?', help="Deployment ticket ID (e.g., DEB-12345)")
    parser.add_argument("version", nargs='?', help="Release version (e.g., v1.2.0)")
    parser.add_argument("branch", nargs='?', help="Release branch (e.g., release/v1.2.0)")
    parser.add_argument("--repo-path", default=".", help="Path to git repository (default: current directory)")
    parser.add_argument("--check", action="store_true", help="Run prerequisites check only")
    parser.add_argument("--json", action="store_true", help="Output results as JSON")

    args = parser.parse_args()

    start_time = datetime.utcnow()

    # Prerequisites check mode
    if args.check:
        prereq_steps = run_prerequisite_checks(args.repo_path)

        all_passed = all(step.status == ValidationStatus.PASSED for step in prereq_steps)

        if args.json:
            output = {
                "check_type": "prerequisites",
                "status": "PASSED" if all_passed else "FAILED",
                "steps": [
                    {
                        "name": step.name,
                        "status": step.status.value,
                        "error_message": step.error_message,
                        "error_guidance": step.error_guidance
                    }
                    for step in prereq_steps
                ]
            }
            print(json.dumps(output, indent=2))
        else:
            print("🔍 Running Prerequisites Check...\n")
            for step in prereq_steps:
                status_icon = "✅" if step.status == ValidationStatus.PASSED else "❌"
                print(f"{status_icon} {step.name}")
                if step.error_message:
                    print(f"   Error: {step.error_message}")
                    print(f"   {step.error_guidance}\n")

            if all_passed:
                print("\n✅ All prerequisites met!")
                return 0
            else:
                print("\n❌ Some prerequisites failed. Please fix the issues above.")
                return 3

        return 0 if all_passed else 3

    # Full deployment validation mode
    if not all([args.ticket_id, args.version, args.branch]):
        parser.error("ticket_id, version, and branch are required (or use --check for prerequisites only)")

    # Create deployment request
    request = DeploymentRequest(
        ticket_id=args.ticket_id,
        release_version=args.version,
        release_branch=args.branch,
        requestor=get_git_user(),
        repo_path=args.repo_path
    )

    # Run all validations
    all_steps = []

    # Prerequisites first
    prereq_steps = run_prerequisite_checks(request.repo_path)
    all_steps.extend(prereq_steps)

    # Stop if prerequisites failed
    if any(step.status == ValidationStatus.FAILED for step in prereq_steps):
        duration = int((datetime.utcnow() - start_time).total_seconds() * 1000)
        failed_step = next(step for step in prereq_steps if step.status == ValidationStatus.FAILED)

        result = DeploymentResult(
            request=request,
            validation_steps=all_steps,
            overall_status="PREREQUISITE_FAILED",
            total_duration_ms=duration,
            error_summary=failed_step.error_message
        )

        log_validation_attempt(result)

        if args.json:
            print(json.dumps(asdict(result), indent=2, default=str))
        else:
            print(f"❌ Prerequisite Check Failed: {failed_step.error_message}")
            print(f"\n{failed_step.error_guidance}")

        return 3

    # Format and deployment validations
    format_steps = run_format_validations(request)
    all_steps.extend(format_steps)

    # Determine overall status
    all_passed = all(step.status == ValidationStatus.PASSED for step in all_steps)
    duration = int((datetime.utcnow() - start_time).total_seconds() * 1000)

    if all_passed:
        result = DeploymentResult(
            request=request,
            validation_steps=all_steps,
            overall_status="SUCCESS",
            total_duration_ms=duration
        )
        exit_code = 0
    else:
        failed_step = next(step for step in all_steps if step.status == ValidationStatus.FAILED)
        result = DeploymentResult(
            request=request,
            validation_steps=all_steps,
            overall_status="VALIDATION_FAILED",
            total_duration_ms=duration,
            error_summary=failed_step.error_message
        )
        exit_code = 1

    # Log the attempt
    log_validation_attempt(result)

    # Output results
    if args.json:
        print(json.dumps(asdict(result), indent=2, default=str))
    else:
        print("🔍 Running Deployment Validations...\n")
        for step in all_steps:
            status_icon = "✅" if step.status == ValidationStatus.PASSED else "❌"
            print(f"{status_icon} {step.name} ({step.duration_ms}ms)")
            if step.error_message:
                print(f"   Error: {step.error_message}")
                if step.error_guidance:
                    print(f"   💡 {step.error_guidance}\n")

        if all_passed:
            print(f"\n✅ All validations passed! ({duration}ms)")
        else:
            print(f"\n❌ Validation failed. Please fix the issues above.")

    return exit_code


if __name__ == "__main__":
    sys.exit(main())
