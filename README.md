# Neocity RP

Base complète du serveur FiveM RP **Neocity** (ESX Legacy).

## Contenu

`resources/[neocity]/`

| Ressource | Rôle |
|---|---|
| `neocity-core` | Bienvenue, aide `/neocity`, téléportations admin |
| `neocity_jobspawns` | Spawns et garages pompiers/mécano, `/spawnmetier` |
| `neocity-ems` | Job EMS complet : service, vestiaire, garage, pharmacie, appels `/ems`, soins, réanimation, factures, boss, mort/respawn |
| `neocity-police` | Job police complet : service, vestiaire, armurerie, garage, menu F6 (menottes, escorte, fouille, identité), amendes, appels `/police`, boss |
| `neocity-batiments` | Intérieurs GTA d'origine (hôpital Pillbox, commissariat Mission Row), décor et blips |
| `neocity-parkings` | Parking central + hôpital + police, rangement de véhicules sauvegardé par joueur |
| `neocity-bots` | Bots : hôpital (accueil soins, médecin, infirmière, ambulancier), commissariat (accueil plainte, garde, patrouille), voituriers des parkings |

- `sql/neocity.sql` : jobs, grades, items et comptes société à importer une fois.
- `server.cfg.example.txt` : lignes `ensure` à copier dans le `server.cfg`.
- `LISEZ-MOI.txt` : installation pas à pas.

## Installation

1. Copier le dossier `resources/[neocity]` dans le dossier `resources` du serveur.
2. Ajouter les lignes `ensure` de `server.cfg.example.txt` après ESX.
3. Importer `sql/neocity.sql`.
4. Ne pas démarrer en double : `neocity-paramedic`, `esx_ambulancejob`, `esx_policejob`.

Ne jamais committer de `server.cfg` réel, de clé de licence, ni les fichiers
de données `garages.json` / `parkings.json` (voir `.gitignore`).
