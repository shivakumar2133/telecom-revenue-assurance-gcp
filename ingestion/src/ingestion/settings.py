"""Reads connection settings from environment variables."""

import os
from collections.abc import Mapping
from dataclasses import dataclass, field


class SettingsError(Exception):
    """A setting is missing or has a bad value."""


@dataclass(frozen=True)
class OracleSettings:
    host: str
    port: int
    service: str
    user: str
    password: str = field(repr=False)  # keeps the password out of logs


def load_oracle_settings(env: Mapping[str, str] | None = None) -> OracleSettings:
    """Build the Oracle settings, naming every missing variable at once."""
    env = os.environ if env is None else env
    names = ["ORACLE_HOST", "ORACLE_PORT", "ORACLE_SERVICE", "ORACLE_USER", "ORACLE_PASSWORD"]
    missing = [name for name in names if not env.get(name)]
    if missing:
        raise SettingsError(f"Missing settings: {', '.join(missing)}. Check your .env file.")
    if not env["ORACLE_PORT"].isdigit():
        raise SettingsError("ORACLE_PORT must be a whole number, for example 1521.")
    return OracleSettings(
        host=env["ORACLE_HOST"],
        port=int(env["ORACLE_PORT"]),
        service=env["ORACLE_SERVICE"],
        user=env["ORACLE_USER"],
        password=env["ORACLE_PASSWORD"],
    )
