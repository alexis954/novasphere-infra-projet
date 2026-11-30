# Reste à faire

| # | Item | Responsable | État |
|---|---|---|---|
| 1 | Module d'équipe (dépôt séparé), tags v1.0.0 à v1.1.1 | Alexis | fait |
| 2 | `envs/dev` et `envs/prod` (réseau, secrets SSM, appel du module) | Alexis | fait |
| 3 | Backend S3 partagé avec `use_lockfile` | Alexis | fait |
| 4 | Script `scripts/ci-secrets.sh` et procédure de renouvellement des identifiants | Alexis | fait |
| 5 | Workflows GitHub Actions (PR, apply dev/prod, drift) | Flavio | fait |
| 6 | Secrets CI par environnement et nettoyage des workflows (étape SSH, variables obsolètes) | Flavio | fait |
| 7 | Protection de `main`, environnements dev/prod, approbation prod | Flavio | fait |
| 8 | Scan checkov et traitement des résultats (SG par défaut verrouillé, skips justifiés) | Flavio | fait |
| 9 | Corrections de sécurité transmises pour le module (v1.1.0, v1.1.1) | Flavio | fait |
| 10 | `SECURITE.md`, `CONTRIBUTING.md` | Flavio | fait |
| 11 | `README.md`, `ARCHITECTURE.md`, `CADRAGE.md` | Alexis | fait |
| 12 | Relecture croisée des PR et approbation des déploiements prod | Alexis et Flavio | fait |
| 13 | Vérification sur clone propre, tag `rendu-final` | Alexis et Flavio | à faire |
| 14 | Destruction de dev et prod après la soutenance | Alexis | à faire |