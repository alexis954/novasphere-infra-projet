# Sécurité
 
## Les secrets et où ils vivent
 
| Secret | Où il vit | Où il n'est jamais |
|---|---|---|
| Mot de passe applicatif dev / prod | Gestionnaire de mots de passe de l'équipe ; secrets GitHub `DB_PASSWORD_DEV` / `DB_PASSWORD_PROD` (pour la CI) ; SSM Parameter Store `/novasphere/<env>/db_password` (SecureString) ; fichier `/etc/novasphere/app.conf` (mode 0640) sur l'instance | Code, state, script de démarrage, historique Git, logs de CI |
| Identifiants de session du Lab | Secrets GitHub `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (mis à jour par `scripts/ci-secrets.sh`, valables 4 h) | Code, historique Git |
 
Terraform écrit le mot de passe dans SSM en écriture seule (`value_wo`) : il n'est pas enregistré dans le state.
L'instance le lit elle-même au démarrage, grâce à son profil IAM. La page ne montre que `secret chargé : oui`.
 
## Mesures en place
- IMDSv2 exigé sur le Launch Template (`http_tokens = "required"`).
- Aucun accès SSH : pas de paire de clés, aucun port 22 ouvert.
- Les instances n'acceptent le trafic que depuis le Security Group de l'ALB.
- SG par défaut du VPC verrouillé : aucune règle entrante ni sortante.
- State dans un bucket S3 versionné et chiffré (AES256), avec verrouillage natif (`use_lockfile = true`), un state par environnement.
- Un secret par environnement : chaque instance ne lit que le chemin de son environnement (par configuration ; non imposé par IAM dans le lab, voir « Limite assumée : Learner Lab »).
- Prod déployée derrière un environnement GitHub protégé : l'autre membre doit approuver.
- Workflows avec `permissions:` minimales, sans `pull_request_target`.
## Vérifications effectuées sur le dépôt gelé
- Historique Git (toutes les branches) : `git log --all -p | grep -n -i -E "AKIA|ASIA|aws_session_token *=|password *= *\""` : aucune correspondance (`AKIA` = clés permanentes, `ASIA` = clés temporaires comme celles du lab).
- State dev et prod : `terraform state pull` : `value` et `insecure_value` du paramètre SSM sont absents (écriture seule).
- Script de démarrage : il ne contient que le nom de l'environnement et le chemin du paramètre, jamais la valeur.
- Logs de CI : `TF_VAR_db_password` est masqué (`***`) par GitHub Actions.
- La page servie affiche seulement `secret chargé : oui`.
## Limite assumée : Learner Lab
Le lab interdit la création de rôles IAM. Les instances utilisent le profil précréé `LabInstanceProfile` (rôle `LabRole`), qui peut lire tous les paramètres, y compris ceux de prod. Le moindre privilège n'est donc pas démontrable sur le compte du lab. La politique qu'on déploierait en entreprise est donnée ci-dessous, et son code est dans `envs/dev/iam_compte_classique.tf.exemple`.
 
## Politique IAM que l'instance devrait avoir (un rôle par environnement)
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ssm:GetParameter",
      "Resource": "arn:aws:ssm:us-east-1:<compte>:parameter/novasphere/<environnement>/db_password"
    },
    {
      "Effect": "Allow",
      "Action": "kms:Decrypt",
      "Resource": "<arn de la clé aws/ssm>",
      "Condition": { "StringEquals": { "kms:ViaService": "ssm.us-east-1.amazonaws.com" } }
    }
  ]
}
```
S'y ajoute la politique gérée `AmazonSSMManagedInstanceCore` pour l'agent SSM. Avec un rôle par environnement,
une instance de dev ne peut pas lire le secret de prod : la lecture renverrait `AccessDeniedException`.
 
## Lecture S5
`value_wo_version` est obligatoire avec `value_wo` : Terraform ne mémorisant pas la valeur, il ne peut détecter un changement que par l'incrément de ce compteur.
 
## Résultats checkov
Commande : `checkov -d envs/<env> --framework terraform --download-external-modules true`
Scan lancé sur `envs/dev` et `envs/prod` (code identique), module `novasphere-infra-module` en v1.1.1.
Résultat (identique sur les deux environnements) : 6 contrôles en échec, 15 ignorés par `#checkov:skip` (dont 7 pour CKV_AWS_130, un par type de sous-réseau déclaré dans le module VPC). Tous sont traités ci-dessous.
trivy n'a pas été utilisé (non installé sur le poste) ; checkov couvre le même périmètre IaC.
 
### Corrigé
| Check | Ressource | Correction |
|---|---|---|
| CKV_AWS_79 | Launch Template du module web | IMDSv2 exigé (`metadata_options { http_tokens = "required" }`) |
| CKV_AWS_23 | SG `alb` et `web` (module) | Descriptions ajoutées sur les SG et leurs règles (module v1.1.1) |
| CKV_AWS_131 | `aws_lb.web` (module) | `drop_invalid_header_fields = true` (module depuis v1.1.0) |
| CKV2_AWS_12 | SG par défaut du VPC | `manage_default_security_group = true` sans aucune règle : le SG par défaut bloque tout. Skip ajouté car checkov ne voit pas la ressource à travers le module. |
 
### Accepté et justifié
| Check | Ressource | Justification |
|---|---|---|
| CKV_AWS_2, CKV_AWS_103, CKV2_AWS_20, CKV_AWS_378 | Listener / ALB / target group | HTTP seulement : le cahier des charges ne demande pas de HTTPS, et le lab n'a ni nom de domaine ni certificat ACM. |
| CKV_AWS_260 | SG `alb` | L'ALB est le point d'entrée public du site : il doit accepter le port 80 depuis Internet. Les instances n'acceptent que le trafic venant de l'ALB. |
| CKV_AWS_382 | SG `web` | Pas de NAT Gateway (coût) : les instances ont besoin d'une sortie Internet pour les paquets (apt). Les flux entrants restent filtrés. |
| CKV_AWS_382 | SG `alb` | L'ALB n'a besoin de joindre que les instances (port 80). Restreindre sa sortie au SG `web` créerait une dépendance circulaire entre les deux SG (règles à sortir en ressources séparées) ; écarté pour ce TP, risque faible car l'ALB n'initie aucune connexion vers Internet. |
| CKV_AWS_150 | `aws_lb.web` | Environnement de TP détruit et recréé régulièrement ; la protection contre la suppression bloquerait `terraform destroy`. |
| CKV2_AWS_28 | `aws_lb.web` | Un WAF est payant et hors du périmètre du cahier des charges. |
| CKV_AWS_91 | `aws_lb.web` | Logs d'accès ALB hors périmètre du module (bucket S3 dédié requis). |
| CKV_AWS_130 | Sous-réseaux publics (module VPC) | Pas de NAT Gateway pour limiter le coût : les instances reçoivent une IP publique pour sortir sur Internet ; l'accès entrant est limité par les SG. |
| CKV_TF_1 | `module "web"`, `module "vpc"` | Modules épinglés sur une version (tag pour notre module, `~> 6.0` pour le registre). Les tags du module ne sont jamais modifiés par convention d'équipe ; un tag Git pouvant être déplacé en théorie, un hash de commit serait plus strict, écarté pour garder la lisibilité. |
| CKV_AWS_337 | `aws_ssm_parameter.db_password` | SecureString chiffré avec la clé AWS gérée `aws/ssm` ; une clé KMS dédiée ajoute un coût et n'est pas demandée. Voir aussi « Limite assumée : Learner Lab ». |
 
## Identifiants de la CI (Learner Lab)
La CI s'authentifie avec les trois identifiants de session du lab du référent (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`), en secrets du dépôt, remis à jour à chaque Start Lab par `scripts/ci-secrets.sh`. Hors lab, on utiliserait la fédération OIDC (`envs/dev/ci_oidc_compte_classique.tf.exemple`), sans aucun secret stocké.
 
**Différence entre les deux modèles.** Avec les identifiants de session, la CI détient des secrets : de courte durée, mais stockés dans GitHub. Avec OIDC, GitHub présente un jeton éphémère que la politique de confiance du rôle n'accepte que pour ce dépôt et cette branche : aucun secret n'est stocké. Le fournisseur OIDC ne peut pas être créé dans le lab, d'où le fichier `.exemple`.
 
- Une pull request ouverte depuis une branche du dépôt reçoit ces secrets : tout collaborateur avec le droit d'écriture peut les lire en modifiant un workflow dans sa branche. Seuls les membres de l'équipe et l'intervenant sont collaborateurs.
- Les workflows déclarent des `permissions:` minimales et n'utilisent pas `pull_request_target`.
- Les identifiants expirent avec la session (4 h) : une fuite reste bornée dans le temps, ce qui ne dispense pas de la prudence.
 