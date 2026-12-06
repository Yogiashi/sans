from pathlib import Path

from app.core.config import Settings

ENV_EXAMPLE = Path(__file__).resolve().parents[2] / ".env.example"


def read_env_example_keys() -> set[str]:
    keys = set()
    for line in ENV_EXAMPLE.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            keys.add(stripped.split("=", 1)[0])
    return keys


def test_env_example_has_the_same_keys_as_settings() -> None:
    settings_keys = {name.upper() for name in Settings.model_fields}
    assert read_env_example_keys() == settings_keys


def test_settings_can_be_loaded_from_env_example() -> None:
    settings = Settings(_env_file=ENV_EXAMPLE)
    assert settings.database_url.drivername == "postgresql+psycopg"
