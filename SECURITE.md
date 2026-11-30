# Sécurité — registre des décisions

## Preuves de fuite constatées (S5, étape 1)

- Code : `git grep` sur la valeur du secret : ______
- State : `terraform state pull | grep` : ______
- user_data : `aws ec2 describe-instance-attribute … --attribute userData` : ______

## Après migration

- `terraform state pull | grep -c '<valeur>'` renvoie 0.
- Lecture depuis une instance dev de `/novasphere/dev/db_password` : succès.
- Lecture depuis une instance dev de `/novasphere/prod/db_password` : succès dans le Learner Lab (voir limite ci-dessous).

## Limite assumée : Learner Lab

Le lab interdit la création de rôles IAM. Les instances utilisent le profil précréé `LabInstanceProfile` (rôle `LabRole`), qui peut lire tous les paramètres, y compris ceux de prod. Le moindre privilège n'est donc pas démontrable sur le compte du lab. La politique qu'on déploierait en entreprise est écrite dans `envs/dev/iam_compte_classique.tf.exemple` : elle limite `ssm:GetParameter` au chemin `/novasphere/<environnement>/*`, et la lecture de prod depuis dev y renverrait AccessDeniedException.

## Lecture S5

`value_wo_version` est obligatoire avec `value_wo` : Terraform ne mémorisant pas la valeur, il ne peut détecter un changement que par l'incrément de ce compteur.

## Résultats checkov

Commande : `checkov -d envs/<env> --framework terraform --download-external-modules true`
Scan lancé sur `envs/dev` et `envs/prod` (code identique), module `novasphere-infra-module` en v1.1.1. Résultat : 6 alertes restantes, toutes justifiées ci-dessous.

### Corrigé

| Check | Ressource | Correction |
|---|---|---|
| CKV_AWS_79 | Launch Template, instances `ec2-server` (prod) | IMDSv2 exigé (`metadata_options { http_tokens = "required" }`) |
| CKV_AWS_23 | SG `alb` et `web` (module) | Descriptions ajoutées sur les SG et leurs règles (module v1.1.1) |
| CKV_AWS_131 | `aws_lb.web` (module) | `drop_invalid_header_fields = true` (module v1.1.1) |
| CKV2_AWS_12 | SG par défaut du VPC | `manage_default_security_group = true` sans aucune règle : le SG par défaut bloque tout. Skip ajouté car checkov ne voit pas la ressource à travers le module. |

### Accepté et justifié

| Check | Ressource | Justification |
|---|---|---|
| CKV_AWS_2, CKV_AWS_103, CKV2_AWS_20, CKV_AWS_378 | Listener / ALB / target group | HTTP seulement : le cahier des charges ne demande pas de HTTPS, et le lab n'a ni nom de domaine ni certificat ACM. |
| CKV_AWS_260 | SG `alb` | L'ALB est le point d'entrée public du site : il doit accepter le port 80 depuis Internet. Les instances n'acceptent que le trafic venant de l'ALB. |
| CKV_AWS_382 | SG `alb` et `web` | Pas de NAT Gateway (coût) : les instances ont besoin d'une sortie Internet pour les paquets (apt). Les flux entrants restent filtrés. |
| CKV_AWS_150 | `aws_lb.web` | Environnement de TP détruit et recréé régulièrement ; la protection contre la suppression bloquerait `terraform destroy`. |
| CKV2_AWS_28 | `aws_lb.web` | Un WAF est payant et hors du périmètre du cahier des charges. |
| CKV_AWS_91 | `aws_lb.web` | Logs d'accès ALB hors périmètre du module (bucket S3 dédié requis). |
| CKV_AWS_130 | Sous-réseaux publics (module VPC) | Pas de NAT Gateway pour limiter le coût : les instances reçoivent une IP publique pour sortir sur Internet ; l'accès entrant est limité par les SG. |
| CKV_TF_1 | `module "web"`, `module "vpc"` | Modules épinglés sur une version (tag semver pour notre module, `~> 6.0` pour le registry) ; CKV_TF_2 passe. |
| CKV_AWS_337 | `aws_ssm_parameter.db_password` | SecureString chiffré avec la clé AWS gérée `aws/ssm` ; une clé KMS dédiée ajoute un coût et n'est pas demandée. Voir aussi « Limite assumée : Learner Lab ». |

## Identifiants de la CI (Learner Lab)

La CI s'authentifie avec les trois identifiants de session du lab du référent (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`), en secrets du dépôt, remis à jour à chaque Start Lab par `scripts/ci-secrets.sh`. Hors lab, on utiliserait la fédération OIDC (`envs/dev/ci_oidc_compte_classique.tf.exemple`), sans aucun secret stocké.

- Une pull request ouverte depuis une branche du dépôt reçoit ces secrets : tout collaborateur avec le droit d'écriture peut les lire en modifiant un workflow dans sa branche. Seuls les membres de l'équipe sont collaborateurs.
- Les workflows déclarent des `permissions:` minimales et n'utilisent pas `pull_request_target`.
- Les identifiants expirent avec la session (4 h) : une fuite reste bornée dans le temps, ce qui ne dispense pas de la prudence.
