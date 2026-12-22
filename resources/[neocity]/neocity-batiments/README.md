# Neocity Bâtiments — hôpital, commissariat, caserne, garage mécano

Ce script donne vie aux bâtiments de Neocity **sans aucun mapping à installer** :
il utilise les intérieurs déjà présents dans GTA V (l'intérieur de l'hôpital
Pillbox et celui du commissariat de Mission Row), ajoute du décor
(lits d'hôpital, bureaux, chaises d'attente, distributeurs, cônes, barrières…)
et les blips des bâtiments sur la carte.

> **En toute honnêteté :** un script seul ne peut pas créer les murs d'un
> nouveau bâtiment. Pour un intérieur sur mesure, il faudrait un « MLO »,
> c'est-à-dire un intérieur fabriqué par un mappeur et ajouté comme un pack
> de fichiers — c'est une option pour plus tard, tu n'en as pas besoin pour
> ce script, et il n'y a rien de ce genre à installer ici.

---

## 1. Installation pas à pas (serveur en localhost)

« Localhost », ça veut simplement dire que ton serveur tourne **sur ton propre
PC** : tous ses fichiers sont sur ton disque dur, et l'installation se fait
exactement comme sur un serveur hébergé.

### Étape 1 — Retrouver le bon dossier

C'est le dossier qui contient à la fois **`server.cfg`** et le dossier
**`resources`**. Pour le retrouver :

- Si tu lances ton serveur avec **txAdmin**, le chemin du dossier est affiché
  dans txAdmin (page du serveur / réglages).
- Sinon, fais un clic droit sur le raccourci ou le fichier qui lance ton
  serveur → « Ouvrir l'emplacement du fichier » : tu tombes dans le bon
  dossier, ou juste à côté.

> ⚠️ Ne m'envoie **jamais le contenu de `server.cfg`** : il contient ta clé de
> licence FiveM et ton mot de passe de base de données. Une capture d'écran du
> **contenu du dossier** (la liste des fichiers), en revanche, c'est sans
> danger et ça m'aide si tu bloques.

### Étape 2 — Placer le dossier du script

Dézippe `neocity-batiments.zip`, puis glisse le dossier **`neocity-batiments`**
dans `resources`, idéalement dans `resources/[local]/` avec tes autres
scripts Neocity. Tu dois obtenir exactement cette arborescence :

```
Dossier de ton serveur/
├── server.cfg
└── resources/
    └── [local]/
        ├── neocity-ems/
        ├── neocity_jobspawns/
        └── neocity-batiments/
            ├── fxmanifest.lua
            ├── config.lua
            ├── client.lua
            ├── server.lua
            └── README.md
```

> ⚠️ **Le piège classique :** si en dézippant tu obtiens
> `neocity-batiments/neocity-batiments/fxmanifest.lua` (le dossier en double),
> le script ne démarrera pas. Le fichier `fxmanifest.lua` doit être
> **directement** dans le premier dossier `neocity-batiments`.

### Étape 3 — Dire au serveur de démarrer le script

Ouvre `server.cfg` avec le Bloc-notes (ou ton éditeur habituel) et ajoute
cette ligne, après tes autres `ensure` Neocity :

```
ensure neocity-batiments
```

Enregistre le fichier. (Tu n'as rien à me montrer de ce fichier.)

### Étape 4 — Redémarrer et vérifier

Dans la console de ton serveur (la fenêtre noire du serveur, ou la console
txAdmin), tape :

```
restart neocity-batiments
```

Tu dois voir une ligne du genre :

```
[neocity-batiments] Demarre v1.0.0 - batiments : ems, police, pompiers, mecano, morgue (desactive)
```

Si tu vois `Couldn't find resource neocity-batiments`, c'est presque toujours
le dossier en double de l'étape 2, ou le dossier placé au mauvais endroit.

### Étape 5 — Vérifier en jeu

Connecte-toi à ton serveur, puis :

1. Ouvre la carte : tu dois voir les blips **commissariat** (bleu),
   **caserne de pompiers** (rouge) et **garage mécano** (jaune).
   Le blip hôpital, lui, vient déjà de `neocity-ems`, donc celui-ci est
   désactivé ici pour ne pas l'avoir en double.
2. Va à l'hôpital Pillbox et entre : l'intérieur doit être chargé, avec le
   décor ajouté (salle d'attente, lits…).
3. Tape `/batiments` dans le chat : la liste des bâtiments et leur distance
   s'affiche.
4. Tape `/batimentdebug` : tu verras l'état des intérieurs (IPL), le nombre
   de props affichés et s'il manque un modèle.

---

## 2. Ce que fait le script, bâtiment par bâtiment

| Bâtiment | Intérieur | Décor | Blip |
|---|---|---|---|
| Hôpital Pillbox (EMS) | Intérieur GTA d'origine chargé (`rc12b_default`) | Salle d'attente, bureau d'accueil, lits, matériel médical, cônes/barrière zone ambulances | Désactivé (déjà géré par `neocity-ems`) |
| Commissariat Mission Row | Intérieur GTA d'origine chargé (`v_policedept`) | Bureau, banc d'attente, machine à café, cônes/barrière près du garage | Oui, bleu |
| Caserne de pompiers | Aucun intérieur d'origine connu : rien n'est simulé | Banc, armoire, bureau, palette, cônes/barrière | Oui, rouge |
| Garage mécano | Aucun intérieur d'origine retenu | Coffres à outils, palette, bureau, distributeur, cônes/barrière | Oui, jaune |
| Morgue (coroner) | Intérieur GTA d'origine, **désactivé par défaut** | Lits, armoire | Désactivé |

Aucun marqueur ni menu n'est posé sur les points de `neocity-ems`
(service, vestiaire, garage) ni de `neocity_jobspawns` (garages métiers) :
chaque point reste géré par un seul script, et les cônes/barrières sont
décalés pour ne jamais bloquer les sorties de véhicules.

Les props n'existent que sur l'écran de chaque joueur, apparaissent quand on
approche du bâtiment (80 m par défaut) et disparaissent quand on s'éloigne :
ça ne coûte rien en performances pour les joueurs loin.

### Si tu as déjà `bob74_ipl`

Ce script populaire charge déjà les intérieurs GTA. S'il est installé,
`neocity-batiments` le détecte et saute ses propres chargements d'intérieurs
pour éviter tout conflit (`Config.Ipl.skipIfBob74` dans `config.lua`).
Le décor et les blips fonctionnent quand même.

---

## 3. Commandes

| Commande | Qui | Effet |
|---|---|---|
| `/batiments` | Tout le monde | Liste les bâtiments et leur distance |
| `/batimentdebug` | Tout le monde | Diagnostic : intérieurs chargés, props affichés, modèles manquants (chat + F8) |
| `/batimentcoords` | Admin | Capture tes coordonnées, prêtes à coller dans `config.lua` |
| `/tpbatiment ems` | Admin | Te téléporte devant un bâtiment (`ems`, `police`, `pompiers`, `mecano`, `morgue`) |

Les commandes admin demandent la permission `neocity.batiments`. Si ton
groupe admin est déjà configuré, ajoute dans `server.cfg` :

```
add_ace group.admin neocity.batiments allow
```

---

## 4. Ajuster le décor à ton goût

Tout est dans **`config.lua`**, commenté en français : activer/désactiver
chaque bâtiment, son intérieur, son blip, et la liste de ses props
(modèle, coordonnées, orientation).

Les positions de départ sont prudentes mais je n'ai pas pu les vérifier sur
ton serveur : un prop peut se retrouver légèrement dans un mur ou pas
exactement où tu veux. Pour corriger :

1. Va en jeu à l'endroit exact où tu veux le prop, oriente ton personnage
   dans le sens voulu.
2. Tape `/batimentcoords` : une ligne toute prête s'affiche dans le chat et
   le F8.
3. Colle-la dans la liste `props` du bâtiment dans `config.lua`, remplace
   `NOM_DU_MODELE` par le modèle voulu (par exemple `v_med_bed1` pour un lit
   d'hôpital), enregistre, puis `restart neocity-batiments` dans la console.

Pour retirer un prop, supprime simplement sa ligne.

### Activer la morgue

Dans `config.lua`, bâtiment `morgue` : passe `enabled = false` à
`enabled = true` (et `blip.enabled` aussi si tu veux son blip).
`/tpbatiment morgue` te déposera devant pour tester.

### Entrées/sorties en téléportation

Désactivées par défaut (`Config.Teleports.enabled`) : l'hôpital et le
commissariat sont des intérieurs où l'on entre à pied une fois chargés.
Si une porte te bloque quand même, active l'option : un marqueur + touche E
apparaîtra aux points `teleport.enter` / `teleport.exit` de chaque bâtiment,
à ajuster avec `/batimentcoords`.

---

## 5. Dépannage

**Rien ne se passe, aucun blip, aucun décor**
→ Vérifie l'étape 2 (dossier en double ?) et l'étape 3 (ligne `ensure` ?),
puis regarde la console au `restart neocity-batiments`. En jeu,
`/batimentdebug` te dira ce qui est chargé ou non. Envoie-moi une capture de
la console ou le résultat de `/batimentdebug` (jamais ton `server.cfg`).

**L'intérieur de l'hôpital / du commissariat est vide ou absent**
→ Tape `/batimentdebug` : la ligne IPL doit dire `actif`. Si tu as
`bob74_ipl`, c'est lui qui gère les intérieurs, vérifie qu'il est bien
démarré. Si tu as un jour installé un MLO qui remplace le commissariat,
désactive la ligne `v_policedept` dans `config.lua` (le MLO précise quels
intérieurs d'origine retirer).

**Un prop est invisible ou dans un mur**
→ `/batimentdebug` liste les « modèles introuvables » : si le modèle y est,
le nom est faux ou absent de ta version du jeu, le prop est simplement
ignoré sans planter. S'il est dans un mur, déplace-le avec
`/batimentcoords` (section 4).

**Blip en double sur la carte**
→ Chaque blip se désactive dans `config.lua` (`blip.enabled = false`).
L'hôpital est déjà désactivé ici car `neocity-ems` l'affiche ; les blips de
garage de `neocity_jobspawns` (icône garage, seulement pour le métier
concerné) sont différents des blips bâtiments d'ici.

**« Permission admin requise » sur /batimentcoords ou /tpbatiment**
→ Ajoute la ligne `add_ace` de la section 3 dans `server.cfg`, puis
redémarre le serveur (ou `restart neocity-batiments` après un `refresh`).

---

## 6. Checklist de test

- [ ] `restart neocity-batiments` dans la console : ligne « Demarre v1.0.0 » sans erreur rouge
- [ ] Carte : blips commissariat, caserne, garage mécano visibles ; un seul blip hôpital
- [ ] Hôpital Pillbox : intérieur chargé en entrant à pied, décor visible, service/garage EMS toujours OK
- [ ] Commissariat Mission Row : intérieur chargé, décor visible
- [ ] Caserne et garage mécano : décor visible, sorties de véhicules non bloquées
- [ ] `/batiments` et `/batimentdebug` répondent, aucun modèle introuvable
- [ ] `/tpbatiment police` puis `/tpbatiment ems` (admin) te déposent devant les bâtiments
- [ ] S'éloigner loin d'un bâtiment puis revenir : le décor disparaît et réapparaît sans erreur F8

Quand tout marche, passe `Config.Debug` à `false` dans `config.lua` pour
couper les lignes de diagnostic dans le F8.

---

## 7. Et si un jour tu veux un vrai intérieur sur mesure (MLO)

Un MLO, c'est un intérieur fabriqué par un mappeur, livré comme un dossier de
fichiers de mapping. Le jour où tu en récupères un (gratuit ou payant) :

1. Il se place **comme ce script** : un dossier dans `resources/[local]/`,
   avec sa propre ligne `ensure nom-du-mlo` dans `server.cfg`. Certains
   demandent en plus `this_is_a_map 'yes'` dans leur `fxmanifest.lua` —
   c'est écrit dans leur README, suis-le.
2. Démarre-le **avant** les scripts de job qui utilisent le bâtiment.
3. S'il remplace un intérieur d'origine (par exemple le commissariat),
   désactive l'IPL correspondant ici dans `config.lua`, sinon les deux
   intérieurs se chevauchent.
4. Les points de service/garage de `neocity-ems` et `neocity_jobspawns`
   devront peut-être être déplacés dans le nouvel intérieur : c'est le rôle
   de leurs commandes de capture (`/emscoords`, `/setgarage`).

Ce jour-là, envoie-moi le nom du pack et je t'aiderai à l'installer sans
casser le reste.
