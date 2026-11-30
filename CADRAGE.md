# Fiche de cadrage

## Équipe
- Membres : Alexis DIAS DE SOUSA (`alexis954`), Flavio DE SAMPAIO (`flavio954`).
- Référent Git : Alexis DIAS DE SOUSA.
- Référent AWS : Alexis DIAS DE SOUSA. Son Learner Lab porte toute l'infrastructure : bucket de state, ressources et identifiants de la CI.
- Suppléant : Flavio DE SAMPAIO. Si le référent manque, il crée son propre bucket, redéploie depuis le code dans son lab et remplace les secrets du dépôt par les siens.

## Contexte
NovaSphere est l'entreprise fictive du cours. Elle veut publier un site web disponible en deux environnements, dev pour tester et prod pour servir, déployés de façon reproductible par code et sans aucun secret en clair. Chaque changement est relu avant d'être déployé, et la prod n'est mise à jour qu'après approbation d'un second membre.

## Ce que servent les instances
Une page web statique (nginx) qui affiche le nom de l'environnement, le nom de l'instance qui répond et `secret chargé : oui` quand l'instance a bien lu son mot de passe dans SSM. La valeur du secret n'est jamais affichée.

## Ce que l'équipe écarte, et pourquoi
- HTTPS : pas de nom de domaine dans le lab, donc pas de certificat ACM ; un certificat autosigné serait refusé par les navigateurs.
- NAT Gateway : facturée à l'heure, inutile puisque les instances sortent directement par l'Internet Gateway et que leur entrée est limitée à l'ALB par les Security Groups.
- WAF, logs d'accès de l'ALB, clé KMS dédiée : hors périmètre du cahier des charges et coûteux.
- Image préconstruite (Packer) et Ansible : un script de démarrage court suffit pour ce service.
- Fédération OIDC : impossible dans le Learner Lab (code écrit dans un fichier `.exemple`).

## Extension
Aucune pour l'instant. Si une extension est réalisée avant le gel, elle sera décrite ici et dans `ARCHITECTURE.md`.