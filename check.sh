#!/usr/bin/env bash
# Importa il progetto ed esegue i test. Uso: ./check.sh [filtro]
set -euo pipefail
cd "$(dirname "$0")"
timeout 180 godot --headless --path game --import
timeout 600 godot --headless --path game -s tests/run.gd -- "$@"
