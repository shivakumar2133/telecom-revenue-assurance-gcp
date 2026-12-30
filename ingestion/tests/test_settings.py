import pytest

from ingestion.settings import SettingsError, load_oracle_settings

GOOD = {
    "ORACLE_HOST": "localhost",
    "ORACLE_PORT": "1521",
    "ORACLE_SERVICE": "XEPDB1",
    "ORACLE_USER": "bq_demo",
    "ORACLE_PASSWORD": "not-a-real-password",
}


def test_reads_all_settings():
    settings = load_oracle_settings(GOOD)
    assert settings.host == "localhost"
    assert settings.port == 1521


def test_names_every_missing_setting():
    env = {**GOOD, "ORACLE_USER": "", "ORACLE_PASSWORD": ""}
    with pytest.raises(SettingsError, match="ORACLE_USER, ORACLE_PASSWORD"):
        load_oracle_settings(env)


def test_rejects_a_port_that_is_not_a_number():
    with pytest.raises(SettingsError, match="whole number"):
        load_oracle_settings({**GOOD, "ORACLE_PORT": "abc"})


def test_password_is_never_printed():
    assert "not-a-real-password" not in repr(load_oracle_settings(GOOD))
