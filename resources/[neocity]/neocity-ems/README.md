# Neocity EMS 🚑 — job EMS complet

Ressource **`neocity-ems`** pour **Neocity** (FiveM, **ESX Legacy**, job
`ambulance`). Autonome : aucune librairie de menu, pas d'ox_lib, menu NUI
maison. Seule dépendance obligatoire : `es_extended`.

> Elle remplace `neocity-paramedic` v1 : ne démarre pas les deux en même
> temps. Et si tu as `esx_ambulancejob`, désactive-le aussi (voir plus bas).

## Fonctionnalités

- **Service (duty)** au point vert de l'hôpital Pillbox (touche **E**).
  Seuls les EMS en service reçoivent les appels et peuvent soigner,
  réanimer, facturer, annoncer. Liste des EMS en service dans le menu.
- **Menu F6** (NUI bleu/blanc) : actions, appels, garage, tenue, service,
  et onglet **Chef** pour le grade max.
- **Appels d'urgence** : `/ems [message]` (alias `/appelmedic`) pour tous les
  joueurs. Notification + chat + blip clignotant aux EMS en service, distance
  affichée. Acceptation avec **Y**, `/prendreappel` ou le menu : blip vert,
  GPS automatique, appelant prévenu. Expiration 5 min, `/annulerems`,
  cooldown anti-spam.
- **Soins** : soin léger (+50 PV) et **réanimation** des inconscients, avec
  animations (massage cardiaque), barre de progression, durée vérifiée côté
  serveur, distance et cooldowns contrôlés.
- **Portage** : porter un patient inconscient/blessé sur l'épaule, le poser
  (`/poserpatient` ou menu), le **mettre dans l'ambulance** et l'en sortir.
- **Garage intégré** : ambulance, fourgon médical (grade 1+), hélicoptère
  médical (grade 2+, toit Pillbox). Plaque `NEOEMS+id`, retour du véhicule
  au garage (E en étant dedans, ou menu), sortie occupée détectée.
- **Vestiaire** : tenues EMS / médecin / civile (restaure ta tenue d'avant),
  composants configurables dans `config.lua`.
- **Pharmacie** : bandages, kits médicaux, défibrillateur (items SQL fournis),
  cooldown de retrait. Consommation d'items par soin activable en config.
- **Facturation avec acceptation** : montants prédéfinis ou libres, le
  patient accepte avec **Y** ou refuse avec **N** (30 s pour répondre).
  Paiement banque puis liquide, 30 % pour le paramedic, le reste au compte
  société `society_ambulance` si `esx_addonaccount` est présent.
- **Annonces EMS** globales (grade 1+).
- **Boss / chef** (grade 3) : recruter, promouvoir, rétrograder, licencier
  le joueur proche, déposer/retirer dans le coffre société.
- **Système de mort intégré** : écran « TU ES INCONSCIENT », bouton
  **Appeler les EMS**, compte à rebours de respawn (5 min, 1 min si aucun
  EMS en service), respawn à l'hôpital le plus proche (Pillbox, Sandy,
  Paleto) avec frais d'hôpital configurables. Désactivable en config si tu
  as déjà un système de mort.
- **Blips hôpitaux** visibles par tout le monde (Pillbox, Sandy, Paleto).
- **Sécurité serveur** : job, grade, service, distance réelle, cooldowns et
  montants validés côté serveur pour chaque action. Aucun event client ne
  donne d'argent, de véhicule ou d'effet sans contrôle.
- **Diagnostic** : `/emsdebug` affiche job, grade, service et coords
  (client + serveur). `Config.Debug = true` par défaut.

## Installation

1. Dézippe et glisse le dossier **`neocity-ems`** dans `resources/`.
2. Importe **`sql/neocity-ems.sql`** dans ta base (job, grades, compte
   société, items). `INSERT IGNORE` : sans danger si ça existe déjà.
3. Dans `server.cfg`, **après** `es_extended` :

   ```cfg
   ensure es_extended
   # ... tes autres ressources ESX ...
   ensure neocity-ems
   ```

4. **Désactive les doublons** (sinon menus/appels/mort en double) :
   - `neocity-paramedic` (l'ancien script v1) → retire son `ensure`
   - `esx_ambulancejob` si tu l'as → retire son `ensure`, **ou** mets
     `Config.Death.enabled = false` et garde son système de mort
   - le garage ambulance de `neocity_jobspawns` fait doublon avec celui-ci :
     soit tu gardes les deux garages (ça marche, points différents), soit tu
     retires l'ambulance de jobspawns. Les blips hôpital peuvent aussi se
     doubler : désactive celui de jobspawns si tu vois deux croix.
5. Redémarre le serveur, ou `refresh` puis `ensure neocity-ems` en console.
6. Donne-toi le job pour tester : `/setjob [ton id] ambulance 3`
   (grade 3 = chef, accès à tout).

## Test rapide (2 minutes)

1. Connecte-toi : tu dois voir le **blip croix rouge** de Pillbox sur la carte.
   Pas de blip = ressource pas démarrée → regarde la console serveur.
2. `/emsdebug` dans le chat : vérifie `job=ambulance`.
3. Va à Pillbox (spawn ambulance `298.7, -584.5, 43.3`) : marqueurs colorés
   au sol. **E** sur le vert = prise de service.
4. **F6** : menu EMS. Onglet Garage → sors une ambulance au point rouge
   (`294.0, -607.6, 43.3`).
5. Avec un 2e joueur (ou un compte test) : `/ems je suis blessé` → tu reçois
   l'appel, **Y** pour accepter, GPS posé.
6. Tue le 2e joueur : écran de mort chez lui, bouton d'appel, puis
   réanime-le avec F6 → Réanimer. Facture-le, il accepte avec Y.

## Commandes et touches

| Action | Commande / touche | Qui |
|---|---|---|
| Appeler les EMS | `/ems [message]`, `/appelmedic` | Tout joueur |
| Annuler son appel | `/annulerems` | Tout joueur |
| Menu EMS | **F6** | Job ambulance |
| Accepter un appel / une facture | **Y** | EMS en service / patient |
| Refuser une facture | **N** | Patient |
| Accepter le dernier appel | `/prendreappel` | EMS en service |
| Poser le patient porté | `/poserpatient` | EMS |
| Diagnostic | `/emsdebug` | Tout joueur |
| Capturer des coordonnées | `/emscoords [nom]` | Tout joueur |
| Capturer sa tenue | `/emstenue` | Tout joueur |
| Points hôpital | **E** sur les marqueurs | Job ambulance |

F6, Y et N sont remappables dans *Paramètres → Touches → FiveM*.

## Configuration (`config.lua`)

Tout est commenté en français : hôpitaux et points (service, vestiaire,
pharmacie, bureau, garage, héliport, respawn), véhicules par grade, tenues,
pharmacie, soins (montants, durées, consommation d'items), mort (délais,
frais), appels, facturation (part EMS, société), grades minimums, touches.
Après modification : `restart neocity-ems`.

## Dépannage

- **Aucun blip hôpital** : la ressource n'est pas démarrée. Console serveur :
  cherche `[neocity-ems] Job EMS Neocity démarré` ou une erreur rouge.
  Vérifie `ensure neocity-ems` après `ensure es_extended`.
- **Blip oui, mais aucun marqueur à Pillbox** : les marqueurs ne s'affichent
  que pour le job `ambulance` (ou `ems`). `/emsdebug` te dit ton job réel.
  `/setjob [id] ambulance 3` pour corriger.
- **« Tu dois être en service »** : E sur le marqueur vert à Pillbox.
  Le service se réinitialise à chaque connexion (volontaire).
- **Les appels n'arrivent pas** : il faut un EMS **en service**, pas juste
  le job. Cooldown d'appel : 60 s par joueur.
- **Pharmacie : « Items absents de la base »** : importe le SQL, ou les noms
  d'items diffèrent dans ta base (ajuste `Config.Pharmacy.items`).
- **Facture : part société perdue** : il faut `esx_addonaccount` démarré et
  le compte `society_ambulance` (SQL). Sans lui, 100 % va au paramedic.
- **Deux écrans de mort / respawn bizarre** : `esx_ambulancejob` ou un autre
  système de mort tourne en même temps. Désactive l'un des deux.
- **Tenue bizarre** : les composants par défaut sont génériques, ajuste
  `Config.Outfits` selon tes vêtements/EUP. La tenue civile d'origine est
  restaurée telle quelle.

## Limites connues

- Pas de brancard physique (portage épaule + mise en véhicule à la place).
- Pas de blessures localisées ni d'état patient en étapes.
- Un seul hôpital avec points de service (Pillbox) ; Sandy/Paleto = respawn
  + blip. Les coords sont en config si tu veux étendre.
- Le service n'est pas persistant entre connexions.
- Si ton système de mort custom garde son propre état « inconscient »,
  désactive `Config.Death` et dis-le à Muse avec le nom de la ressource :
  la réanimation se branche dessus en quelques lignes.

## Fichiers

```
neocity-ems/
├── fxmanifest.lua
├── config.lua          -- tous les réglages, commentés en français
├── client.lua          -- marqueurs, blips, menu NUI, mort, portage
├── server.lua          -- validations, appels, soins, argent, boss
├── html/
│   ├── index.html
│   ├── style.css
│   └── app.js
├── sql/
│   └── neocity-ems.sql -- job, grades, société, items
└── README.md
```

Bon service, paramedic. 🚑

## Adapter le script à ton serveur

- **Coordonnées** : place-toi à l'endroit exact en jeu et tape
  `/emscoords duty` (ou `vestiaire`, `pharmacie`, `bureau`, `garage`,
  `sortie vehicule`, `heliport`, `respawn`). La position s'affiche en
  `vector3`/`vector4` dans le chat et la console F8, prête à coller dans
  `Config.Hospitals` de `config.lua`.
- **Tenue** : mets la tenue EMS que tu veux avec ton menu vêtements, puis
  `/emstenue`. Le résultat est au format `Config.Outfits` (homme/femme
  détecté automatiquement), à coller dans `config.lua`.
- **Prix** : factures, part du paramedic, frais de respawn et délais sont
  dans `Config.Billing` et `Config.Death`.
