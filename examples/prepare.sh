#!/usr/bin/env bash
# Run from any directory. Only the local inventory demo databases are migrated.
set -euo pipefail
cd "$(dirname "$0")"
docker compose up -d --wait postgres
for project in fastapi flask; do
  (
    cd "$project"
    uv sync --frozen --python 3.13
    .venv/bin/python -m alembic upgrade head
    .venv/bin/python -m pytest -q --cov=. --cov-report=lcov:coverage.lcov
  )
done
(
  cd go
  go mod download
  go vet ./...
  go test -count=1 -coverprofile=coverage.out ./...
)
(
  cd dotnet
  dotnet tool restore
  dotnet restore Shop.slnx
  # Build before EF creates its output directories to avoid MSB3552 on Linux.
  dotnet build Shop.slnx --no-restore
  dotnet ef database update --project Shop --no-build
  mkdir -p TestResults
  out=$(mktemp -d "$PWD/TestResults/run.XXXXXXXX")
  dotnet test Shop.slnx --no-restore --results-directory "$out" \
    --collect:"XPlat Code Coverage" -- DataCollectionRunSettings.DataCollectors.DataCollector.Configuration.Format=lcov
  cp "$out"/*/coverage.info TestResults/lcov.info
)
