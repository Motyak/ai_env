#!/bin/bash
set -o errexit
# set -o xtrace #debug

SCRIPT_DIR=$(dirname "$(realpath "$0")")

function ERR {
    local msg="$1"
    >&2 echo "$msg"
    exit 1
}

if [ $# -lt 1 ]; then
    >&2 echo "Usage: $0 ~/.local/share/ai_bare_repos/project.git"
    exit 1
fi

[ -e "$1" ] || ERR "dir doesn't exist: \`$1\`"
[ -d "$1" ] || ERR "not a dir: \`$1\`"

rand_id=$((RANDOM % 9000 + 1000))
export REPO_PATH=$(realpath "$1")
export REPO_BASENAME=$(basename "$1")
export CONTAINER_NAME="agent-$(basename "$1" .git)-$rand_id"
export COMPOSE_PROJECT_NAME="$CONTAINER_NAME"

# Start the container in the background without recreating existing ones
docker compose -f "${SCRIPT_DIR}/docker-compose.agent.yaml" up -d "${@:2}"

docker exec -it $CONTAINER_NAME bash
