.PHONY: setup doctor lint test check

setup: ; uv sync && uv run pre-commit install
doctor: ; ./scripts/doctor.sh
lint: ; uv run ruff check . && uv run ruff format --check .
test: ; uv run pytest -q
check: lint test
