#!/usr/bin/env bash

export PROJECT_DIR="$1"
docker compose build
docker compose run --rm claude
