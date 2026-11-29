# Architecture Sandbox OpenCode sur Raspberry Pi 5 (ARM64)

## 1. Objectifs et Principes Directeurs

* **Zéro pollution & zéro risque sur le poste personnel (ThinkPad) :** Aucun agent ni outil supplémentaire n'est installé sur le laptop. Le ThinkPad sert uniquement de client SSH et d'environnement de revue/validation finale.
* **Isolation stricte (Zero-Trust) :** Les conteneurs d'agents n'ont aucun accès à la machine hôte (Raspberry Pi 5), ni au réseau local (LAN), ni à Internet en direct.
* **Coût 0 € & Résilience autonome :** Utilisation exclusive de modèles gratuits (OpenRouter, Google AI Studio, OpenCode natif) avec bascule automatique en cas de quota atteint (`429`) pendant que l'agent travaille seul.
* **Dépôt Git propre et jetable :** Le dépôt `bare` sur le Pi sert uniquement de zone de transit (staging). Les règles de l'agent (`AGENTS.md`, `opencode.json`) sont injectées hors du dépôt Git. L'humain reste seul maître des pushs vers GitHub.
* **Protection matérielle du Raspberry Pi 5 :** Limitation stricte de la RAM, du CPU, des processus et des débits disque (I/O) pour éviter tout blocage du Pi en cas de boucle infinie de l'IA.

---

## 2. Schéma d'Architecture

```text
[ ThinkPad (VS Code / Terminal) ]
       │  (1) git push --mirror / git fetch (via SSH)
       ▼
[ Raspberry Pi 5 - Machine Hôte ]
  ├── /srv/git-sandbox.img (2 Go ext4) ──► monté en loop sur /srv/repo.git (bridé à 10 Mo/s)
  │
  └── Réseau Docker Hermétique : `agent_isolated` (internal: true, sans passerelle)
        │
        ├──► [ Conteneur `agent` (Debian ARM64, Read-Only, UID 1000) ]
        │      ├── /home/user (tmpfs 1 Go en RAM - vitesse max, éphémère)
        │      ├── /home/user/repo.git (volume monté vers /srv/repo.git)
        │      ├── /etc/opencode/ (config & règles montées en Read-Only)
        │      └── Aucune clé API stockée dans ce conteneur
        │             │
        │             ├──► (Requête LLM par défaut) ──► [ Conteneur `litellm` ]
        │             │                                    ├── Clés API (OpenRouter + Gemini)
        │             │                                    ├── Bascule auto si erreur 429
        │             │                                    └── Logs complets en clair (JSONL)
        │             │                                           │
        │             └──► (Fallback manuel `/models`) ───────────┤
        │                                                         ▼
        │                                          [ Conteneur `proxy` (Tinyproxy) ]
        │                                            └── Liste blanche stricte :
        │                                                - openrouter.ai
        │                                                - ://googleapis.com
        │                                                - opencode.ai
        │                                                         │
        └─────────────────────────────────────────────────────────┼──► [ Internet ]
                                                                  ✗ (LAN & autres sites bloqués)
```

---

## 3. Décisions Techniques Clés

### A. Sécurité Système & Conteneur (`agent`)
* **Utilisateur non-root (`1000:1000`) + `cap_drop: ALL` + `no-new-privileges` :** L'agent tourne sans aucun privilège noyau. OpenCode est installé en tant que `user` au build puis déplacé en binaire autonome dans `/usr/local/bin/opencode`.
* **Système de fichiers `read_only: true` :** Empêche l'agent d'altérer le système ou d'installer des outils persistants.
* **Espace de travail en RAM (`tmpfs` sur `/home/user` et `/tmp`) :**
  * Garantit une exécution rapide (compilation, tests offline) sans user la carte SD/NVMe du Pi.
  * Remise à zéro instantanée au redémarrage du conteneur.
  * `/tmp` monté avec `noexec` pour bloquer l'exécution de binaires téléchargés ou générés à la volée.
* **Configuration hors-home (`XDG_CONFIG_HOME=/etc`) :** Les fichiers `opencode.json` et `AGENTS.md` sont montés en lecture seule dans `/etc/opencode/` pour survivre au `tmpfs` de `/home/user` et ne jamais polluer le dépôt Git.

### B. Gestion du Stockage & Dépôt Git (`repo.git`)
* **Volume `loop` de taille fixe (`/srv/git-sandbox.img`, 2 Go) :** Empêche physiquement l'agent de saturer le disque dur du Raspberry Pi.
* **Bridage I/O via `blkio_config` (`/dev/loop0` à 10 Mo/s et 500 IOPS) :** N'affecte pas le travail quotidien de l'agent (qui se fait en RAM dans le `tmpfs`), mais bride uniquement la vitesse des `git push`/`git clone` vers l'hôte afin que le Pi reste toujours réactif.
* **Workflow Git asynchrone :**
  1. Push miroir depuis le ThinkPad vers `/srv/repo.git`.
  2. L'agent clone `/home/user/repo.git` dans `/home/user/work`, crée une branche `agent/<tache>`, code, teste offline et push sa branche.
  3. Revue et validation sur le ThinkPad avant tout push vers GitHub.

### C. Réseau, Filtrage & Audit LLM (`litellm` + `tinyproxy`)
* **Réseau `agent_isolated` avec `internal: true` :** Supprime la passerelle par défaut. Les variables `HTTP_PROXY` / `HTTPS_PROXY` orientent le trafic légitime, tandis que l'absence de route réseau bloque physiquement toute tentative de contournement vers le LAN ou Internet.
* **Routeur LiteLLM (Audit & Continuité à 0 €) :**
  * Isole les clés API (`OPENROUTER_API_KEY`, `GEMINI_API_KEY`) hors du conteneur `agent`.
  * Enregistre 100 % des prompts et réponses en clair dans `./logs/` (`json_logs`) pour audit.
  * Bascule automatiquement d'OpenRouter vers Google AI Studio (Gemini Flash gratuit) en cas de rate-limit (`429`), tout en laissant la possibilité de basculer manuellement sur `opencode.ai` via `/models` dans la TUI.
* **Pare-feu applicatif Tinyproxy :** Seul conteneur relié au réseau `internet_out`, filtrant strictement les domaines autorisés par expression régulière.

---

## 4. Workflow Opérationnel Retenu

1. **Cadrage (Interactif - 5 min) :** Connexion SSH au Pi, lancement d'OpenCode dans `tmux` en mode **`Plan`** (lecture seule par défaut) pour valider l'approche et vérifier l'absence de nouvelles dépendances.
2. **Exécution (Autonome) :** Bascule en mode **`Build`** (`Tab`), détachement de `tmux`. L'agent implémente, lance les tests offline, commite et push sa branche sur `/home/user/repo.git`.
3. **Validation (ThinkPad) :** `git fetch` sur le laptop, revue du diff dans VS Code, tests finaux et push manuel sur GitHub.
