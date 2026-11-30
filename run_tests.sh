#!/usr/bin/env bash
# Runs the headless test suite. Usage: ./run_tests.sh [path/to/godot]
set -e
GODOT="${1:-godot}"
cd "$(dirname "$0")"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --script res://tests/run_tests.gd
