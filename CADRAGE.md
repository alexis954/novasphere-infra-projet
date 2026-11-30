# Fiche de cadrage

**Équipe** : Groupe7 · **Classe** : 5SRC1

| Membre | Rôle | Compte GitHub |
|---|---|---|
| Alexis DIAS DE SOUSA | Référent Git, référent AWS | `alexis954` |
| Flavio DE SAMPAIO | Suppléant AWS | `flavio954` |

- Learner Lab de l'équipe (référent AWS) : celui d'Alexis. Il porte toute l'infrastructure : bucket de state, ressources et identifiants de la CI.
- Suppléant : Flavio DE SAMPAIO. Si le référent manque, il crée son propre bucket, redéploie depuis le code dans son propre lab et remplace les secrets du dépôt par les siens.
- Dépôts publics : projet [novasphere-infra-projet](https://github.com/alexis954/novasphere-infra-projet), module [novasphere-infra-module](https://github.com/alexis954/novasphere-infra-module).
- Collaborateurs : les deux membres.

## Contexte
NovaSphere est l'entreprise fictive du cours. Elle veut publier un site web
disponible en deux environnements, dev pour tester et prod pour servir, déployés de façon reproductible par code et sans aucun secret en clair. Chaque changement est relu avant d'être déployé, et la prod n'est mise à jour qu'après approbation d'un second membre.

## Ce que servent les instances
Une page web statique (nginx) qui affiche le nom de l'environnement, le nom de l'instance qui répond et `secret chargé : oui` quand l'instance a bien lu son mot de passe dans SSM. La valeur du secret n'est jamais affichée.

## Extension choisie
Aucune : l'équipe s'en tient au socle du cahier des charges. Elle ne demande donc rien en plus (pas de ressource, de coût ni de temps supplémentaires).

## Ce que l'équipe écarte, et pourquoi
- HTTPS : pas de nom de domaine dans le lab, donc pas de certificat ACM ; un certificat autosigné serait refusé par les navigateurs.
- NAT Gateway : facturée à l'heure, inutile puisque les instances sortent directement par l'Internet Gateway et que leur entrée est limitée à l'ALB par les Security Groups.
- WAF, logs d'accès de l'ALB, clé KMS dédiée : hors périmètre du cahier des charges et coûteux.
- Image préconstruite (Packer) et Ansible : un script de démarrage court suffit pour ce service.
- Fédération OIDC : impossible dans le Learner Lab (code écrit dans un fichier `.exemple`).
- Les autres extensions du formulaire (RDS, second service, tests de module, administration sans SSH) : écartées pour concentrer le temps sur la qualité du socle (CI, secrets, sécurité).

## Validation
Fiche non signée par l'intervenant à ce jour. L'équipe n'ayant choisi aucune extension, elle ne dépasse pas le socle.