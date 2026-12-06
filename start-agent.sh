#!/bin/bash
set -o errexit

SCRIPT_DIR=$(dirname "$(realpath "$0")")

if [ $# -lt 1 ]; then
  echo "Usage: $0 ~/.local/share/ai_bare_repos/project.git"
  exit 1
fi

rand_id=$((RANDOM % 9000 + 1000))
export REPO_PATH=$(realpath "$1")
export CONTAINER_NAME="agent-$(basename "$REPO_PATH" .git)-$rand_id"
export COMPOSE_PROJECT_NAME="$CONTAINER_NAME"

# Start the container in the background without recreating existing ones
docker compose -f "${SCRIPT_DIR}/docker-compose.agent.yaml" up -d "${@:2}"

docker exec -it $CONTAINER_NAME bash
