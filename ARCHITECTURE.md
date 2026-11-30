# Architecture

## Schéma (identique pour dev et prod, un VPC par environnement)
```
Internet
   | HTTP :80
   v
+-- VPC 10.0.0.0/16 (un par environnement), sortie via Internet Gateway -----------+
| [ ALB ]  SG alb : entree TCP 80 depuis Internet                                  |
|   place sur les deux sous-reseaux, listener 80 -> target group                   |
|   health check sur /  (health_check_type = ELB)                                  |
|       |                                                                          |
|       v                                                                          |
| +-- sous-reseau public 10.0.1.0/24 +  +-- sous-reseau public 10.0.2.0/24 +       |
| | us-east-1a                       |  | us-east-1b                       |       |
| | instance web (ASG)               |  | instance web (ASG)               |       |
| | IP publique, pas de NAT          |  | IP publique, pas de NAT          |       |
| +----------------------------------+  +----------------------------------+       |
| SG web (par instance) : entree TCP 80 depuis le SG alb, aucun SSH                |
| Launch Template : IMDSv2 exige, LabInstanceProfile, bootstrap.sh                 |
+----------------------------------------------------------------------------------+
      | au demarrage, appel a l'API AWS (profil IAM de l'instance)
      v
[ SSM Parameter Store ]  /novasphere/<env>/db_password  (SecureString, hors VPC)

State : bucket S3 (versionne, chiffre, verrou natif), cles novasphere/dev/... et novasphere/prod/...
CI    : GitHub Actions (PR : plan ; merge : apply dev, apply prod apres approbation ; drift manuel)
```

## Organisation du code
- `envs/dev` et `envs/prod` : mêmes fichiers. Ils ne diffèrent que par la clé du backend et les valeurs (`environment`, `instance_type`, secret), portées par `terraform.tfvars` et les `TF_VAR_` de la CI.
- Le VPC vient du module public `terraform-aws-modules/vpc` (version 6.9.0).
- La pile web (SG, Launch Template, ALB, target group, listener, ASG) est dans un dépôt séparé,
  `novasphere-infra-module`, appelé par tag (`?ref=v1.1.1`). Un tag publié n'est jamais modifié.

## Décisions et alternatives écartées

| Décision | Alternative écartée | Raison |
|---|---|---|
| Un répertoire par environnement | Workspaces | Le cahier les refuse ; deux répertoires donnent deux states et un plan lisible par environnement. |
| Module dans son propre dépôt, appelé par tag | Chemin local, ou module copié | Version figée et reproductible ; une correction passe par un nouveau tag. |
| State S3 avec `use_lockfile` | Table DynamoDB, state local | Verrou natif (DynamoDB est déprécié) ; un state local ne se partage pas. |
| Secret dans SSM Parameter Store, écrit en `value_wo` | `user_data`, `tfvars`, Secrets Manager | Le secret n'entre jamais dans le state ni dans le code ; SSM n'a pas de coût par secret. |
| L'instance lit son secret à son démarrage (profil IAM) | Secret injecté dans le script de démarrage | Le script ne contient que le nom de l'environnement, pas de secret. |
| ALB + ASG (minimum 2) | Une seule instance | Disponibilité sur deux zones ; l'ASG remplace une instance non saine (health check ELB). |
| Pas de NAT Gateway, sous-réseaux publics | Sous-réseaux privés + NAT | Une NAT coûte à l'heure dans le Lab ; les instances n'acceptent le trafic que depuis l'ALB. |
| Aucun SSH, pas de paire de clés | Accès SSH par clé | Surface d'attaque réduite ; l'agent SSM est installé pour une administration sans clé. |
| HTTP seulement | HTTPS avec certificat ACM autosigné | Pas de domaine dans le Lab ; hors socle. Alerte checkov documentée dans `SECURITE.md`. |
| Amorçage par un script court | AMI préconstruite (Packer), Ansible | Le plus simple à lire et à reproduire ; Ansible, utilisé pendant le cours, a été retiré. |
| Identifiants de session du Lab en secrets GitHub | Fédération OIDC | La création du fournisseur OIDC est refusée dans le Lab ; le code est dans un fichier `.exemple`. |
| `apply-dev` depuis le fichier de plan, `apply-prod` derrière un environnement protégé | Apply manuel | Ce qui est déployé est exactement ce qui a été relu ; la prod exige l'approbation de l'autre membre. |

## Ce qui diffère du dépôt de référence (fin-S7)
- Module extrait dans un dépôt séparé, versionné par tags.
- Prod reconstruite sur la même pile (ALB + ASG) que dev, au lieu de deux instances seules.
- `bootstrap.sh` reçoit l'environnement par `templatefile` : chaque environnement lit son propre secret (dans le dépôt de référence, la prod lisait le secret de dev).
- Un secret par environnement dans la CI, clé SSH et `aws_key_pair` supprimés.
- Scan checkov : 19 alertes traitées (corrigées dans le module ou documentées dans `SECURITE.md`).

## Contraintes du Learner Lab et limites connues
- Région `us-east-1`, pas de création de rôle IAM (profil `LabInstanceProfile`), pas de fournisseur OIDC, bucket du state créé en CLI, identifiants de session valables 4 h.
- Dev et prod vivent dans le même compte AWS : l'isolation repose sur des VPC, des states et des secrets séparés, pas sur deux comptes.
- Le SG de l'ALB est ouvert sur le port 80 (c'est son rôle) et la sortie des SG est ouverte (pas de NAT, les instances installent leurs paquets) ; ces choix sont justifiés dans `SECURITE.md`.

## Extension
Aucune pour l'instant.