"""mfwa CLI entry point."""

import click

from mfwa import __version__


@click.group()
@click.version_option(version=__version__, prog_name="mfwa")
def main() -> None:
    """macOS Firewall Automation - Unified PF and ALF management."""


@main.command()
def status() -> None:
    """Show current firewall status for both PF and ALF."""
    click.echo("mfwa status: not yet implemented")


@main.command()
def backup() -> None:
    """Backup current firewall state (PF rules + ALF config)."""
    click.echo("mfwa backup: not yet implemented")


if __name__ == "__main__":
    main()
