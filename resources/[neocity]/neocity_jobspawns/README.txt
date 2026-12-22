NeoCity RP — neocity_jobspawns v3.1.1 — ESX Legacy
Spawns, garages, blips et /setgarage pour police, ambulance, pompiers et garagiste.

====================================================================
INSTALLATION / MISE À JOUR
====================================================================

1. Sauvegarde ton garages.json actuel (tes positions custom) avant tout.
2. Remplace le dossier neocity_jobspawns dans resources/[local]/ par celui-ci.
   Le zip ne contient volontairement PAS de garages.json : tes positions
   existantes ne seront donc pas écrasées. Remets ton garages.json sauvegardé
   dans le nouveau dossier si tu as remplacé tout le dossier.
3. Dans server.cfg :
       ensure neocity_jobspawns
   Les dépendances es_extended et esx_menu_default sont déclarées dans le
   fxmanifest : FiveM les démarrera avant, quel que soit l'ordre du cfg.
4. Permission admin pour /setgarage (exemple, remplace par ta licence) :
       add_ace identifier.license:VOTRE_LICENSE neocity.setgarage allow
   Ou si ton groupe admin est déjà configuré :
       add_ace group.admin neocity.setgarage allow
5. Redémarre la ressource (ou le serveur) :
       restart neocity_jobspawns

Premier démarrage sans garages.json : la ressource tente de le créer
automatiquement avec {}. Si ton hébergeur l'empêche, un message clair
s'affichera dans la console serveur : crée alors à la main un fichier
garages.json contenant simplement {} dans le dossier de la ressource.
Si garages.json devient illisible (JSON invalide), une copie est sauvegardée
dans garages.json.bak et les positions par défaut du config sont utilisées.

====================================================================
UTILISATION EN JEU
====================================================================

- Blip « Garage <métier> - NeoCity » visible pour ton métier (configurable).
- Au marqueur du garage, touche E :
    à pied       -> ouvre le menu des véhicules de service
    en véhicule  -> range le véhicule de service (validé côté serveur)
- /spawnmetier   -> téléportation au point de spawn de ton métier
                    (cooldown de 60 s par défaut, anti-abus RP).

Placer les points (admin, permission neocity.setgarage) :
    /setgarage police              marqueur du garage, à ta position
    /setgarage police vehicle      point de sortie du véhicule (avec ton cap)
    /setgarage police spawn        point de spawn joueur /spawnmetier
Même chose pour ambulance, firefighter et mechanic.
Les positions sont sauvegardées dans garages.json et synchronisées
immédiatement à tous les joueurs connectés. Les blips suivent les garages.
Ne supprime pas garages.json lors des futures mises à jour.

Noms de métiers et alias : les noms canoniques sont police, ambulance,
firefighter et mechanic. Si dans ta base ESX les jobs s'appellent autrement,
les alias suivants sont reconnus partout (blips, garage, /spawnmetier,
/setgarage) : lspd et sheriff -> police, ems -> ambulance,
fire -> firefighter, mecano -> mechanic. Tu peux ajouter tes propres alias
dans Config.JobAliases (config.lua), par exemple bcso = 'police'.

Plaques : chaque véhicule de service reçoit une plaque unique par joueur,
NEO + id serveur (ex. NEO00042), moteur allumé et portes déverrouillées.
Les anciennes plaques NEOCITY (v3.0) restent reconnues au retour du véhicule.

Réglages dans config.lua : distance du marqueur (GarageDistance), cooldown
de sortie de véhicule (VehicleCooldown, 5 s), cooldown /spawnmetier
(JobSpawnCooldown, 60 s), préfixe de plaque (PlatePrefix), blips, véhicules
par métier et positions par défaut (approximatives : ajuste-les selon ton
mapping avec /setgarage).

Les véhicules de service ne sont pas persistants en base de données.

====================================================================
DÉPANNAGE — « RIEN NE FONCTIONNE : AUCUN BLIP, AUCUN MARQUEUR »
====================================================================

Suis ces étapes dans l'ordre, la cause est presque toujours l'une d'elles :

1. Nom du dossier : il doit s'appeler EXACTEMENT neocity_jobspawns
   (pas neocity_jobspawns-v3, pas d'espace, pas de majuscule), placé dans
   resources/ ou un sous-dossier [local]/, et contenir fxmanifest.lua,
   config.lua, client.lua et server.lua directement dedans (pas de
   sous-dossier en trop après décompression du zip).

2. server.cfg : la ligne suivante doit être présente, APRÈS le démarrage
   de es_extended et esx_menu_default :
       ensure neocity_jobspawns
   Depuis la v3.1.0 les dépendances sont déclarées dans le fxmanifest,
   mais es_extended et esx_menu_default doivent exister sur le serveur :
   si esx_menu_default est absent, la ressource refusera de démarrer.

3. Redémarre proprement et lis les consoles : dans la console serveur
   (ou txAdmin), tape :
       restart neocity_jobspawns
   Tu dois voir des lignes [neocity_jobspawns] « serveur démarré,
   version 3.1.0... » (mode Debug activé par défaut dans cette livraison).
   Si tu ne les vois pas, cherche une erreur rouge au-dessus, par exemple
   « Couldn't find resource neocity_jobspawns » (nom de dossier ou ensure
   incorrect, étape 1-2) ou « Failed to load script » (fichier manquant
   ou corrompu). En jeu, ouvre aussi la console F8 : tu dois y voir
   « [neocity_jobspawns] client démarré... ». Rien dans le F8 = la
   ressource n'est pas démarrée côté client non plus.

4. Vérifie ton job ESX, c'est la cause n°1 : tape en jeu
       /neocitydebug
   Le chat et le F8 affichent ton job ESX actuel et s'il est reconnu.
   Le job doit s'appeler exactement police, ambulance, firefighter ou
   mechanic — ou un alias reconnu : lspd, sheriff, ems, fire, mecano.
   Si ça affiche « NON RECONNU », aucun blip ni marqueur ne s'affichera,
   c'est le comportement normal : corrige le nom du job dans ta table
   jobs ESX, change ton job en jeu (/setjob), ou ajoute ton nom de job
   dans Config.JobAliases (config.lua). Un message explicite s'affiche
   aussi automatiquement dans le F8 dans ce cas.

5. Attentes normales à connaître avant de conclure à un bug :
   - Un seul blip : par défaut onlyOwnJob=true, tu ne vois que le blip
     « Garage <ton métier> - NeoCity », pas ceux des autres métiers.
   - Le marqueur bleu du garage n'apparaît qu'à moins de 20 mètres du
     garage, et la touche E ne fonctionne qu'à moins de 3 mètres
     (Config.GarageDistance). /neocitydebug t'affiche la position du
     garage utilisée et ta distance actuelle : sers-t'en pour t'y rendre.
   - Les positions par défaut sont approximatives selon ton mapping :
     si le garage est « dans un mur », déplace-le avec /setgarage.

6. Toujours rien après ça ? Envoie une capture de la console serveur au
   démarrage, du F8 en jeu, et le résultat de /neocitydebug : avec ces
   trois éléments, la cause se voit immédiatement.
   Une fois le serveur OK, passe Config.Debug à false dans config.lua
   pour couper les messages de diagnostic au démarrage.

====================================================================
CHANGELOG v3.1.0 (audit et corrections, comportement voulu inchangé)
====================================================================

Diagnostic (symptôme « aucun blip ni marqueur ») :
- Messages de démarrage dans les consoles serveur et client (F8) avec
  version, état du framework et jobs connus. Activés par Config.Debug
  (true par défaut dans cette livraison, à passer à false ensuite).
- Nouvelle commande /neocitydebug : job ESX actuel, job reconnu ou
  NON RECONNU, position du garage utilisée et distance, état blips/menu.
- Alerte automatique dans le F8 si le job du joueur n'est pas reconnu,
  avec la liste des jobs attendus et des alias.
- Section DÉPANNAGE pas à pas dans ce README pour ce symptôme exact.

Corrections importantes :
- fxmanifest : ajout des dépendances es_extended et esx_menu_default.
  Avant, si l'ordre de démarrage changeait, la ressource plantait.
- Alias de métiers enfin gérés (le README v3.0 les promettait) :
  fire, ems, mecano, lspd, sheriff fonctionnent comme firefighter,
  ambulance, mechanic et police, côté client et serveur. /setgarage
  accepte aussi les alias et les majuscules (ex. /setgarage EMS Vehicle).
- Retour de véhicule sécurisé : suppression validée et effectuée par le
  serveur (métier, conducteur, plaque, modèle autorisé, distance au garage,
  aucun passager). Avant, n'importe quel véhicule portant la plaque NEOCITY
  — identique pour tout le monde — pouvait être supprimé par son conducteur.
- Plaque unique par joueur (NEO + id serveur) au lieu de NEOCITY pour tous.
  Moteur allumé et portes déverrouillées à la sortie du véhicule.
- Cooldown de sortie de véhicule : si la création échoue côté client
  (sortie occupée, modèle qui ne charge pas), le délai restant tombe à 1 s
  au lieu d'attendre les 5 s complètes. La sortie occupée est aussi
  détectée avant le cooldown, côté client et serveur.
- /spawnmetier : cooldown configurable (60 s par défaut) avec notification
  du temps restant. Avant : téléportation libre et illimitée.
- Refus expliqués : trop loin du garage, modèle non autorisé, déjà en
  véhicule, cooldown en cours... Avant, le serveur refusait en silence.

Robustesse :
- Protections contre les valeurs nil (job absent au chargement, changement
  de métier, ressource redémarrée en jeu, job inconnu dans les coordonnées).
- Menu garage : ne peut plus rester bloqué ouvert après une fermeture
  externe ou un changement de métier ; fermé proprement à l'arrêt de la
  ressource, blips supprimés au passage.
- Impossible de sortir un véhicule en étant déjà dans un véhicule
  (vérifié côté client et serveur).
- Validation des positions renforcée : cap (h) vérifié et normalisé
  entre 0 et 360, coordonnées NaN/infinies rejetées, garages.json nettoyé
  au chargement (entrées inconnues ou invalides ignorées, alias convertis).
- garages.json corrompu : copie de secours garages.json.bak + message
  console, au lieu d'écraser silencieusement. Création automatique tentée
  au premier démarrage, avec message clair si l'hébergeur l'empêche.
- Anti-spam léger sur les demandes de positions et les retours de véhicule.
- Notifications et README en français avec accents (UTF-8).

Compatibilité : garages.json existant relu tel quel, mêmes événements,
mêmes commandes (/setgarage, /spawnmetier), anciennes plaques NEOCITY
toujours acceptées au retour.

====================================================================
À TESTER EN JEU APRÈS MISE À JOUR
====================================================================

1. Au démarrage : lignes [neocity_jobspawns] dans la console serveur et
   le F8, puis /neocitydebug en jeu (job reconnu, position du garage).
2. Connexion avec chaque métier (et un job alias type fire/ems si tu les
   utilises) : blip visible, marqueur présent au garage.
3. Sortie de chaque véhicule : plaque NEO + ton id, moteur allumé,
   portes ouvertes, retour au marqueur avec E.
4. Sortie occupée : laisse un véhicule sur le point de sortie et réessaie,
   tu dois pouvoir retenter presque immédiatement après l'avoir dégagé.
5. /spawnmetier deux fois de suite : la 2e fois doit annoncer le temps restant.
6. /setgarage avec un alias et des majuscules, ex. /setgarage EMS Vehicle,
   puis vérifie que garages.json contient bien la clé « ambulance ».
7. restart neocity_jobspawns en étant connecté : blip et marqueur reviennent.


CHANGELOG v3.1.1 (compatibilité neocity-ems)
- Le garage ambulance est désormais géré par neocity-ems : blip, marqueur
  et menu garage ambulance désactivés ici (Config.GarageHandledElsewhere)
  pour éviter deux menus touche E aux mêmes coordonnées (294.0, -607.6).
- /spawnmetier ambulance reste actif. Police, pompiers et garagiste
  inchangés. garages.json toujours absent du zip : positions préservées.
