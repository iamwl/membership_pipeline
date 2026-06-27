#!/bin/bash

# Membership Application Pipeline Execution Script
# This script activates the virtual environment and runs the pipeline

PROJECT_DIR="$HOME/membership_pipeline"

cd "$PROJECT_DIR" || exit 1

source venv/bin/activate

python pipeline.py

exit $?
