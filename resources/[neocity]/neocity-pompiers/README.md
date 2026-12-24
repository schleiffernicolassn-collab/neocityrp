# Neocity Pompiers — job pompier complet (ESX Legacy)

Service, vestiaire avec tenues par grade, équipement (extincteur, lampe,
hache), garage avec véhicules par grade, menu **F6** (extincteur, cônes),
appels **/pompiers** et **/18**, chef de caserne (recruter, grades, coffre).

## Le « mapping » caserne, en clair

Un script ne peut pas créer un intérieur de bâtiment sur mesure : un vrai
intérieur de caserne demande un **MLO**, c'est-à-dire un mapping fait par un
mappeur, à installer comme une ressource séparée. Tu n'en as pas, et ce
n'est pas grave : ce script utilise la caserne **déjà présente dans GTA**
(celle de tes coordonnées actuelles), ajoute du **décor** autour (extincteurs,
caisses, cônes, barrière, caisse à outils) et des **points d'interaction**
(service, vestiaire, équipement, bureau du chef, garage). Le décor
n'apparaît que quand tu es près de la caserne et disparaît quand tu pars.
Si un jour tu installes un MLO caserne, mets `Config.Props.enabled = false`
dans `config.lua` et déplace les points avec `/pompierscoords`.

Les positions des points et du décor sont des **positions de départ** :
place-toi à l'endroit voulu en jeu, tape `/pompierscoords nomdupoint`,
et copie la ligne affichée dans `config.lua` (ou envoie-la à Muse).
Pareil pour les tenues : mets la tenue que tu veux, tape `/pompierstenue`.

## Grades et salaires

| Grade | Nom | Salaire | En plus |
|---|---|---|---|
| 0 | Pompier | 200 $ | camion, extincteur, lampe |
| 1 | Caporal | 350 $ | SUV de secours, hache, annonce |
| 2 | Sergent | 500 $ | fourgon d'intervention |
| 3 | Chef de caserne | 700 $ | SUV du chef, recrutement, coffre |

Véhicules : camion de pompiers (`firetruk`), SUV de secours (`lifeguard`),
fourgon (`rumpo`), SUV du chef (`granger`), repeints en rouge sauf le
camion, plaques **NEOFEU**. Pas d'ambulance : c'est le véhicule des EMS.

## Installation (pas à pas)

1. Dézippe `neocity-pompiers.zip` sur le PC de ton serveur. Tu obtiens un
   dossier `neocity-pompiers`.
2. Ouvre le dossier de ton serveur : c'est celui qui contient à la fois le
   fichier `server.cfg` et un dossier `resources`.
3. Glisse le dossier `neocity-pompiers` dans `resources/[neocity]/`, à côté
   de `neocity-ems` et `neocity-police`.
   Résultat : `resources/[neocity]/neocity-pompiers/fxmanifest.lua`
   Attention au piège : pas de dossier dans un dossier du même nom.
4. Dans ton `server.cfg`, **après** les lignes ESX (`es_extended`), ajoute :

   ```
   ensure neocity-pompiers
   ```

   Ne m'envoie jamais ton vrai `server.cfg` (clé de licence dedans).
5. Importe `sql/pompiers.sql` dans ta base de données (phpMyAdmin ou
   HeidiSQL), une seule fois. Il crée le job, les 4 grades et le coffre
   `society_firefighter`. Sans danger si le job existe déjà : les grades
   sont mis à jour (l'ancien grade 1 « Chef de caserne » devient Caporal,
   le chef passe au grade 3 — pense à te remettre grade 3 si tu étais chef).
6. **Doublons** : le garage pompier de `neocity_jobspawns` est déjà désactivé
   pour toi (`firefighter = true` dans `GarageHandledElsewhere` de son
   `config.lua`, dans le pack Neocity) : c'est ce script-ci qui gère le
   garage, au même endroit, pour éviter deux menus sur le même point.
   `/spawnmetier` continue de marcher. Le blip caserne reste celui de
   `neocity-batiments` ; celui de ce script est désactivé par défaut
   (`Config.Station.blip.enabled`). Si tu as un ancien script pompier,
   retire sa ligne `ensure`.
7. Redémarre ton serveur (ou tape `ensure neocity-pompiers` dans la console
   du serveur / txAdmin).

Prérequis : ESX Legacy (`es_extended`) et `esx_menu_default`, déjà utilisés
par tes autres scripts Neocity. `esx_addonaccount` est optionnel : sans lui,
seul le coffre du chef répond « indisponible ».

## Premier test en jeu

1. Mets-toi job pompier : dans la console du serveur, `setjob <ton id> firefighter 3`
   (ou demande à ton chef de caserne de te recruter).
2. Va à la caserne (blip rouge) et tape `/pompiersdebug` : le chat doit
   afficher ton job, « pompier reconnu : true », ton grade et les distances.
   Si la commande s'affiche comme un simple message de chat, le script ne
   tourne pas dans ce serveur : revérifie l'étape 3 et 4.
3. Approche le marqueur orange **Service**, touche **E**, prends ton service.
4. **Vestiaire** (E) : mets la tenue de pompier, puis restaure la civile.
5. **Équipement** (E) : prends l'extincteur, la lampe, la hache (grade 1+).
6. **Garage** (E) : sors le camion, roule un peu, reviens, E, « Ranger le
   véhicule de service proche ».
7. Touche **F6** : pose un cône, retire tes cônes, recharge l'extincteur.
8. Depuis un autre personnage (ou demande à quelqu'un) : `/18 feu dans la rue`
   — l'appel doit arriver aux pompiers en service, avec un blip clignotant.
   F6 → Appels → clique l'appel : le GPS se met dessus.
9. Grade 3 : **Bureau du chef** (E) ou F6 → Bureau du chef : recruter,
   promouvoir, coffre.

## Quoi renvoyer si quelque chose ne marche pas

- Le résultat exact de `/pompiersdebug` (copié en texte ou capture du chat).
- Une capture de la console du serveur au démarrage du script, et du F8 en
  jeu, **sans ton adresse IP ni aucun mot de passe**.
- Tes lignes `/pompierscoords` et `/pompierstenue` si tu veux que Muse
  ajuste les positions et les tenues pour toi.

## Commandes

- `/pompiers <message>` et `/18 <message>` : appeler les pompiers.
- `/annoncepompiers <message>` : annonce (grade 1+, en service).
- `/pompiersdebug` : diagnostic.
- `/pompierscoords [nom]` : capturer ta position pour la config.
- `/pompierstenue` : capturer ta tenue actuelle pour la config.
- Touche **F6** : menu pompier (pompiers uniquement, ne gêne ni EMS ni police).
