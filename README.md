# NovaSphere : infrastructure AWS dev/prod avec Terraform

Deux environnements (dev, prod), servis chacun par un load balancer (ALB) et un groupe de deux instances web (Auto Scaling Group), dans un VPC à deux zones. Les instances lisent leur mot de passe dans SSM Parameter Store.
Le module web est dans un dépôt séparé, appelé par tag : `github.com/alexis954/novasphere-infra-module` (version actuelle : `v1.1.1`).

Le déploiement se fait uniquement par la CI (GitHub Actions) : plan en commentaire de PR, apply de dev au merge, apply de prod après approbation.

Autres documents : [ARCHITECTURE.md](ARCHITECTURE.md) (choix et schéma), [SECURITE.md](SECURITE.md) (secrets, scan), [CONTRIBUTING.md](CONTRIBUTING.md) (règles d'équipe), [CADRAGE.md](CADRAGE.md), [RESTE_A_FAIRE.md](RESTE_A_FAIRE.md).

## Structure du dépôt
```
envs/dev, envs/prod        mêmes fichiers ; seuls backend.tf (la clé) et terraform.tfvars diffèrent
.github/workflows/         terraform-pr.yml (fmt, validate, plan) et terraform-apply.yml (apply, drift)
scripts/ci-secrets.sh      copie les identifiants du Lab vers les secrets GitHub
```

## 1. Prérequis
- Un compte AWS Learner Lab (le référent AWS porte toute l'infrastructure), région `us-east-1`.
- AWS CLI, Git, GitHub CLI (`gh`, connecté avec `gh auth login`), Terraform >= 1.14 (la CI utilise 1.17.1).
- Un gestionnaire de mots de passe pour générer et garder les deux mots de passe applicatifs (dev et prod).

## 2. Identifiants du Lab (à refaire à chaque Start Lab, valables 4 h)
1. Start Lab, puis AWS Details > AWS CLI : Show.
2. `aws configure set aws_access_key_id <valeur>`, idem pour `aws_secret_access_key` et `aws_session_token`, puis `aws configure set region us-east-1`.
3. Contrôle : `aws ec2 describe-vpcs --query "Vpcs[].VpcId" --output text` doit répondre sans erreur (une liste d'identifiants, ou rien). `aws sts get-caller-identity` ne suffit pas : il répond même quand les identifiants sont périmés. Une erreur `AccessDenied` avec `voc-cancel-cred` signifie qu'il faut refaire Start Lab et les trois `aws configure set`.

## 3. Bucket du state (une seule fois, à la main : le lab interdit `aws_s3_bucket` dans Terraform)
```bash
aws s3api create-bucket --bucket novasphere-tfstate-<trigramme> --region us-east-1
aws s3api put-bucket-versioning --bucket novasphere-tfstate-<trigramme> --versioning-configuration Status=Enabled
```
Contrôles : `aws s3api get-bucket-versioning --bucket novasphere-tfstate-<trigramme>` doit afficher `Enabled`,
et `aws s3api get-bucket-encryption --bucket novasphere-tfstate-<trigramme>` affiche le chiffrement `AES256` (activé par défaut par S3).

Reporter le nom du bucket dans `bucket` de `envs/dev/backend.tf` et `envs/prod/backend.tf`. Chaque environnement a sa propre clé (`novasphere/dev/…`, `novasphere/prod/…`) et le verrouillage est actif (`use_lockfile = true`).

## 4. Configuration du dépôt GitHub (une seule fois)
Les règles de collaboration (collaborateurs, protection de `main`, relecture croisée) sont dans
[CONTRIBUTING.md](CONTRIBUTING.md). Pour que la CI fonctionne, il faut en plus :
- Environnements `dev` et `prod` (Settings > Environments). Sur `prod`, l'autre membre de l'équipe est relecteur requis.
- Variable de dépôt `OWNER` = trigramme (3 lettres minuscules, ex. `ads`).
- Secrets `DB_PASSWORD_DEV` et `DB_PASSWORD_PROD` (deux valeurs différentes, générées dans le gestionnaire de mots de passe).
- Secrets `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` : lancer `bash scripts/ci-secrets.sh` depuis la racine du dépôt (à relancer à chaque Start Lab, avant toute PR ou tout merge).

## 5. Premier déploiement
1. Créer une branche, modifier `bucket` dans les deux `backend.tf` (étape 3), pousser, ouvrir la PR.
2. La CI vérifie le format, valide, et poste le plan de dev en commentaire (attendu : 19 ressources à créer, 0 à détruire).
3. Un autre membre approuve, puis merge.
4. Le merge lance `apply-dev`, puis `apply-prod` attend l'approbation du relecteur de l'environnement `prod`.

## 6. Vérification
Le log de chaque apply se termine par `alb_dns_name = "…"`.
```bash
curl -s http://<alb_dns_name>
```
Attendre 3 à 5 minutes après l'apply. La page affiche `NovaSphere - dev` (ou `prod`) et `secret chargé : oui`.
La valeur du secret n'est jamais affichée.

Contrôle de dérive : Actions > Terraform Apply > Run workflow. Les jobs `drift (dev)` et `drift (prod)` doivent être verts.

Plan vide en local : `terraform.tfvars.example` contient `owner = "abc"` à titre d'exemple (à remplacer par son trigramme, étape 4). Pour obtenir un plan vide sur l'infrastructure déployée par l'équipe, utiliser `owner = "ads"`, la valeur de la variable `OWNER` de la CI. Avec une autre valeur, le plan n'affiche que le changement du tag `Owner`, sans rien détruire ni remplacer.

## 7. Travailler sans accès AWS (membres non référents)
Dans `envs/dev` : `terraform fmt -recursive`, puis `terraform init -backend=false` et `terraform validate`.
Le plan se lit dans la pull request.

## 8. Destruction (fin de session, poste du référent AWS)
Les ALB sont facturés à l'heure : tout détruire après chaque session. Les identifiants du Lab doivent être valides (étape 2).

Dans chaque environnement, créer une fois le fichier de variables local (jamais commité) :
```bash
cd envs/prod
cp terraform.tfvars.example terraform.tfvars     # puis mettre le trigramme dans owner
```
Puis, pour chaque environnement (prod d'abord, puis dev) :
```bash
terraform init
read -s TF_VAR_db_password && export TF_VAR_db_password
terraform destroy
```
À l'invite de `read -s`, coller le mot de passe **de l'environnement concerné** (rien ne s'affiche), puis Entrée.
Même procédure dans `envs/dev`, avec le mot de passe de dev.

Le bucket du state reste en place. Le redéploiement se fait ensuite par la CI (étape 5).

## 9. Reprise par le suppléant
Si le référent est absent : le suppléant crée son propre bucket (étape 3), renseigne son trigramme et ses secrets (étape 4), puis redéploie depuis le code dans son propre lab.