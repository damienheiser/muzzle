"""Tests for mfwa CLI."""

from click.testing import CliRunner

from mfwa.cli import main


def test_cli_version() -> None:
    """CLI --version flag returns version string."""
    runner = CliRunner()
    result = runner.invoke(main, ["--version"])
    assert result.exit_code == 0
    assert "0.1.0" in result.output


def test_cli_help() -> None:
    """CLI --help flag returns usage information."""
    runner = CliRunner()
    result = runner.invoke(main, ["--help"])
    assert result.exit_code == 0
    assert "macOS Firewall Automation" in result.output


def test_status_command() -> None:
    """Status command runs without error."""
    runner = CliRunner()
    result = runner.invoke(main, ["status"])
    assert result.exit_code == 0


def test_backup_command() -> None:
    """Backup command runs without error."""
    runner = CliRunner()
    result = runner.invoke(main, ["backup"])
    assert result.exit_code == 0
