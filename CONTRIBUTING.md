# Règles d'équipe
 
## Branches et pull requests
- Une branche par changement, nommée `feat/…`, `fix/…`, `chore/…`, `ci/…` (workflows) ou `docs/…`. Jamais de fork.
- Toute modification de `main` passe par une pull request relue et approuvée par **un autre membre** : on ne peut pas approuver sa propre PR.
- Un nouveau push sur une PR annule les approbations : on réapprouve après le dernier commit.
- Si la PR touche `envs/` ou `modules/`, la CI doit être verte (format, validation, plan lu dans le commentaire) avant le merge. Une PR qui ne touche que la documentation ou les workflows ne déclenche pas de plan : la relecture porte alors sur le diff seul.
- Chacun commite depuis son poste sous son propre nom.
## Réglages du dépôt
- Dépôt public. Collaborateurs : les deux membres de l'équipe et l'intervenant, personne d'autre
  (un collaborateur peut lire les secrets de la CI en modifiant un workflow dans sa branche).
- Protection de `main` : PR obligatoire avec une approbation, approbations annulées par un nouveau push,
  pas de force-push, règle appliquée aussi au propriétaire du dépôt.
- Environnement `prod` : l'autre membre est relecteur requis. On refuse (Reject) l'approbation de prod
  si le plan n'est pas celui attendu.
- Les workflows ont des `permissions:` minimales et n'utilisent jamais `pull_request_target`.
## Jamais commité
`*.tfstate*`, `*.tfvars`, `*.pem`, `.env`, `.terraform/`, `.external_modules/` (modules téléchargés par checkov), `ansible/inventory*.ini`, et aucune valeur de secret, y compris dans les messages de commit et les descriptions de PR.
 
## Terraform
- Lire le plan en entier avant d'approuver un apply.
- Aucun déploiement à la main : tout passe par la CI. Les opérations hors CI se limitent à la destruction
  de fin de session et au diagnostic, sur le poste du référent AWS.
- `terraform fmt -recursive` avant chaque commit.
- `force-unlock` seulement après avoir vérifié que personne n'a d'opération en cours.
- `envs/dev` et `envs/prod` restent identiques dans le code : seules la clé du backend et les valeurs diffèrent
  (variables `TF_VAR_*` passées par la CI).
## Sécurité
- Avant une PR qui touche `envs/` ou le module : `checkov -d envs/<env> --framework terraform --download-external-modules true`.
- Toute alerte est soit corrigée, soit justifiée dans `SECURITE.md`. Un `#checkov:skip` porte toujours une raison et renvoie à `SECURITE.md`.
## Module
- Un tag par évolution (`vX.Y.Z`). Un tag publié n'est jamais modifié : toute correction donne un nouveau tag.
- Les deux environnements appellent le module au même tag.
## Fin de session
- `terraform destroy` dans `envs/prod` puis `envs/dev` (les ALB sont facturés à l'heure).
- À chaque Start Lab : mettre à jour les identifiants locaux et relancer `bash scripts/ci-secrets.sh`
  avant d'ouvrir ou de merger une PR.