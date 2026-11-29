# Règles strictes de l'environnement Sandbox
- Environnement 100% offline : n'ajoute JAMAIS de dépendance externe (composer, npm, pip, apt). Utilise uniquement la toolchain déjà installée.
- Écris le code le plus simple et minimaliste possible.
- Ne modifie jamais la branche `main`. Crée toujours une branche dédiée (ex: `agent/<nom-tache>`).
- Avant de terminer, exécute les tests/builds disponibles pour valider ton travail, puis `git commit` et `git push origin HEAD`.
