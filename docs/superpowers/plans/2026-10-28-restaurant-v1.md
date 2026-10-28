# Mode restaurant v1 — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** une boucle de restaurant jouable : des clients entrent par le tourniquet d'entrée,
commandent au comptoir, s'assoient ; le joueur prépare la commande au poste cuisine, la sert à
table ; le client paie (pourboire selon prix et attente) et sort par le tourniquet de sortie. Une
tablette (Tab) règle les prix et achète des améliorations ; une journée de service se termine
par un bilan.

**Architecture:** logique pure, testable sans écran : `RestaurantModel` (menu, prix, argent,
commandes, améliorations, horloge de journée) et `Customer` (machine à états sur un parcours de
points fixes). Une scène `restaurant.tscn` construit la carte en formes simples et relie le
modèle, les clients, le joueur (réutilisé du sandbox, sans l'outil) et la tablette.

**Tech Stack:** Godot 4.7.2 (GDScript), lanceur de tests et harness existants.

**Spec:** `docs/2026-10-28-jeu-restaurant-design.md` (sections 3 « Boucle de restaurant
minimale », 4, 5 ter, 8).

## Global Constraints

- Mêmes contraintes que `2026-10-28-sandbox-v1.md` (Godot 4.7.2, dépôt `UFN-mod`, textes en français).
- **Pas d'enfant** dans cette version : les clients sont des silhouettes adultes en formes simples
  (limite ferme 5 ter : les enfants viendront plus tard, uniquement au rez-de-chaussée, avec de
  vrais modèles). Aucun contenu adulte dans le mode restaurant.
- Style : couleurs Pizza Planet × diner rétro (bleu nuit, rouge cerise, crème, jaune néon) ;
  porte vitrée jaune ; comptoir avec **un tourniquet d'entrée et un de sortie**.
- Nom des produits : maison (pas de marque existante) — « Pizza Fusée », « Cosmo-Cola »,
  « Frites Orbitales ».

## Review Focus

1. **Le client attend trop** → il part mécontent sans payer, sa table se libère (test : Task 2).
2. **Toutes les tables prises** → le client suivant attend dans la file au comptoir au lieu de
   traverser une table occupée (test : Task 2).
3. **Servir la mauvaise commande / sans plat** → refus avec message, rien n'est payé (test : Task 3).
4. **Argent insuffisant pour une amélioration** → achat refusé, argent inchangé (test : Task 4).
5. **Fin de journée avec des clients encore dedans** → ils partent, le bilan compte les
   clients servis, partis et l'argent gagné (test : Task 5).

---

### Task 1: Modèle du restaurant

**Files:** Create `game/scripts/restaurant/restaurant_model.gd`, `game/tests/test_restaurant_model.gd`

**Interfaces — Produces:**
- `MENU := {"pizza": {"name": "Pizza Fusée", "base_price": 12.0, "cook_time": 6.0},
  "cola": {"name": "Cosmo-Cola", "base_price": 3.0, "cook_time": 1.5},
  "fries": {"name": "Frites Orbitales", "base_price": 5.0, "cook_time": 3.0}}`
- `var money := 50.0`, `var prices: Dictionary` (init = base_price), `func set_price(item, p) -> bool`
  (refusé si p < 0,5 × base ou > 3 × base).
- `func cook_time(item) -> float` (divisé par 1,5 si l'amélioration `oven` est achetée).
- `UPGRADES := {"oven": {"name": "Four turbo", "cost": 120.0}, "table": {"name": "Table en plus", "cost": 80.0}}`,
  `func buy(upgrade_id) -> bool`, `func has_upgrade(id) -> bool`, `func table_count() -> int` (4, +1 par table achetée, achat répétable pour `table`).
- `func payment(item, wait_seconds) -> float` : prix + pourboire = prix × clamp(0,2 − 0,01 × wait, 0, 0,2) ;
  multiplié par 0,6 si prix > 1,5 × base (client râle mais paie). `func earn(amount)`.
- Journée : `const DAY_LENGTH := 360.0`, `func tick(delta)`, `func is_day_over() -> bool`,
  `var stats := {"served": 0, "left_angry": 0, "earned": 0.0}`, `signal day_ended(stats)`.

- [ ] Tests (RED → GREEN) : `test_default_prices`, `test_price_bounds`, `test_oven_speeds_cooking`,
  `test_buy_requires_money` (argent inchangé si refus), `test_table_upgrade_adds_table`,
  `test_quick_service_tips`, `test_overpriced_pays_less`, `test_day_ends_after_length`.
- [ ] Commit `feat(restaurant): modèle (menu, prix, argent, améliorations, journée)`.

### Task 2: Clients

**Files:** Create `game/scripts/restaurant/customer.gd`, `game/scripts/restaurant/seating.gd`,
`game/tests/test_customer.gd`

**Interfaces — Produces:**
- `Seating` (RefCounted) : `func _init(count: int)`, `func claim() -> int` (-1 si plein),
  `func release(i)`, `func free_count() -> int`, `func resize(count)`.
- `Customer` (Node3D, sans visuel obligatoire pour les tests) : états `enum State {ENTERING,
  QUEUING, ORDERED, SEATED_WAITING, EATING, LEAVING, GONE}` ; `var order: String` ;
  `var patience := 60.0` (secondes après la commande) ; `func setup(route: Dictionary, seating, model)`
  où `route` = `{"door": V3, "turnstile_in": V3, "counter": V3, "tables": [V3...], "turnstile_out": V3, "exit": V3}` ;
  `func step(delta)` avance à 1,6 m/s le long des points ; au comptoir : choisit `order` au hasard
  (`RandomNumberGenerator` injectable `rng`), passe ORDERED puis réclame une table — s'il n'y en a
  pas, reste QUEUING ; `func serve(item) -> float` (montant payé, 0 si mauvais plat ou état
  incorrect) → EATING 8 s → LEAVING ; patience épuisée → LEAVING sans payer
  (`model.stats.left_angry += 1`) ; arrivé à `exit` → GONE, table libérée ; signal `left(customer)`.

- [ ] Tests : `test_walks_through_turnstile_to_counter`, `test_orders_and_takes_table`,
  `test_waits_in_queue_when_tables_full`, `test_serve_right_item_pays_and_frees_table_on_exit`,
  `test_wrong_item_pays_nothing`, `test_impatient_customer_leaves_angry`.
- [ ] Commit `feat(restaurant): clients (parcours, file, patience, paiement)`.

### Task 3: Carte, postes et interaction

**Files:** Create `game/scripts/restaurant/restaurant_map.gd` (construit la carte),
`game/scripts/restaurant/station.gd`, `game/scripts/restaurant/interactor.gd`,
`game/tests/test_restaurant_stations.gd`

**Interfaces — Produces:**
- Carte 24 × 18 m : façade avec **porte vitrée jaune** (verre transparent teinté), comptoir rouge
  cerise avec **tourniquets** gauche (entrée) et droit (sortie), 4 tables (+ emplacements pour les
  tables achetées), cuisine au fond avec **poste « Four »** et **poste « Fontaine »**, petite scène
  (estrade) ; néons (OmniLight jaune et bleu). `func route() -> Dictionary` (format Task 2).
- `Station` (StaticBody3D) : `var items: Array[String]` (four : pizza, fries ; fontaine : cola),
  `func start(item, model) -> bool`, `func progress() -> float`, `func is_ready() -> bool`,
  `func take() -> String` (plat prêt, "" sinon), `func tick(delta)`.
- `Interactor` (enfant de la caméra du joueur, remplace l'outil en mode restaurant) : touche E sur
  ce qui est visé : client au comptoir → prend sa commande (affichée) ; poste → lance le plat de
  la plus ancienne commande non lancée qu'il sait faire, ou récupère le plat prêt ; client assis →
  `serve(plat tenu)` ; `var carried: String`; `signal message(text)`.
  Méthode testable `interact(target: Node) -> String`.

- [ ] Tests : `test_station_cooks_then_ready`, `test_station_refuses_unknown_item`,
  `test_take_before_ready_returns_empty`, `test_serving_without_dish_refused`,
  `test_serving_wrong_dish_refused_and_kept`, `test_map_route_points_inside_building`.
- [ ] Commit `feat(restaurant): carte, postes de cuisine et interaction`.

### Task 4: Tablette de gestion

**Files:** Create `game/scripts/restaurant/tablet.gd`, `game/tests/test_tablet.gd`

**Interfaces — Produces:** `Tablet` (Control, ouverte/fermée par Tab, souris libérée) :
onglet « Menu » (un SpinBox par produit, bornes de `set_price`), onglet « Améliorations » (un
bouton par amélioration avec son coût, désactivé si argent insuffisant), affiche l'argent ;
`func refresh()` ; `var model` injectable.

- [ ] Tests : `test_price_spinbox_updates_model`, `test_upgrade_button_disabled_without_money`,
  `test_buying_upgrade_refreshes_money`.
- [ ] Commit `feat(restaurant): tablette de gestion`.

### Task 5: Intégration, HUD et journée simulée

**Files:** Create `game/scenes/restaurant.tscn`, `game/scripts/restaurant/restaurant.gd`,
`game/tests/test_restaurant_day.gd`; Modify `game/scripts/player.gd` (`use_tool := true` exporté :
faux en mode restaurant → `Interactor` à la place de `ToolGun`), `game/scenes/sandbox.tscn`
inchangée, `tools/harness.sh` (smoke : + 300 images de `restaurant.tscn`), `project.godot`
(scène principale inchangée).

**Interfaces — Produces:** `Restaurant` : fait apparaître un client toutes les 20 s
(10 s avec ≥ 1 table achetée), relie tablette/HUD (argent, heure 11:00 → 23:00 sur la journée,
messages), Bonfie (catalogue `bonfie_waitress`) derrière le comptoir qui joue son salut à chaque
client qui commande ; en fin de journée : clients restants → LEAVING, panneau bilan
(« Servis : N — Partis fâchés : M — Gagné : X € ») ; `func simulate_day(bot := true)` pour les tests.

- [ ] Tests : `test_bot_day_earns_money` (journée simulée en accéléré avec un joueur-robot qui
  sert tout le monde → `stats.served ≥ 5`, `money` > 50, aucune erreur de script),
  `test_day_end_sends_everyone_home` (fin forcée → plus aucun client actif, bilan émis),
  `test_restaurant_has_no_tool_gun`.
- [ ] `tools/harness.sh smoke` → OK, capture `docs/captures/restaurant-<date>.png`, vérification visuelle.
- [ ] Commit `feat(restaurant): mode restaurant jouable (intégration, HUD, journée)`.
