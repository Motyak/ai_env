
# only the first time
sudo ./setup_ai_loop.sh

# deploy networks and proxies
docker compose up -d

# create a git bare repo (if none yet)
git init --bare ~/.local/share/ai_bare_repos/test.git

# deploy an agent to work on a particular repo
./start-agent.sh ~/.local/share/ai_bare_repos/test.git

# run a prompt
docker exec -it agent-test-9354 opencode run "dis bonjour"
