# NgaoUni EDT — Gestion intelligente et sécurisée des emplois du temps

Application **Flutter / Dart** (Web, Windows, Android) pour l'IUT de Ngaoundéré, filière RSI.
Rôles : **Étudiant · Enseignant · Direction/Admin**, multi-établissements, mode hors-ligne, messagerie,
journal d'audit chaîné SHA-256, déploiement **Docker** durci.

> **Statut de vérification** : le code a été rédigé sans accès à un SDK Flutter. Lancez `flutter analyze` puis
> `flutter test` au premier démarrage ; si une erreur apparaît, copiez-la pour correction immédiate.
https://github.com/Alliance-IUT/projet-iut
---pour accéder a l'application
https://alliance-iut.github.io/projet-iut/  

## 1. Prérequis

- **Flutter ≥ 3.22** (Dart ≥ 3.3) — <https://docs.flutter.dev/get-started/install>
- **VS Code** + extensions *Dart* et *Flutter* (proposées automatiquement par `.vscode/extensions.json`)
- Chrome (pour la version web) ; Docker Desktop (pour le déploiement)

## 2. Lancer dans VS Code (avant Docker)

Ouvrez le dossier `ngaouni_edt` dans VS Code, puis dans le terminal intégré :

```bash
flutter create . --platforms=web,windows,android --project-name ngaouni_edt --org cm.ngaouni
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

- `flutter create .` ne remplace aucun fichier existant : il ajoute seulement les dossiers de plateforme.
- Ou appuyez sur **F5** et choisissez *NgaoUni EDT — Chrome* (`.vscode/launch.json`).
- Retirez `windows` / `android` de `--platforms` si vous n'avez pas les outils correspondants.

## 3. Comptes de démonstration

Mot de passe de tous les comptes : **`Ngao@2026`** · Code MFA (enseignants, direction) : **`123456`**

| Rôle | E-mail |
|---|---|
| Étudiant RSI 2 | `etu.rsi2@iut-ngd.cm` |
| Étudiant RSI 1 | `etu.rsi1@iut-ngd.cm` |
| Étudiante GL 2 | `etu.gl2@iut-ngd.cm` |
| Enseignant (Dr Mbarga) | `p.mbarga@iut-ngd.cm` |
| Enseignante (Pr Njoya) | `a.njoya@iut-ngd.cm` |
| Direction | `direction@iut-ngd.cm` |

## 4. Scénarios de démonstration (tests T-01 à T-06 du rapport)

1. **T-01 — Notification ciblée** : connectez-vous en *Dr Mbarga* → *Nouveau cours* pour **RSI 1ʳᵉ année**, samedi 08:00.
   Connectez-vous ensuite en *Étudiant RSI 1* : notification reçue. *Étudiant RSI 2* : rien.
   Bouton **Télécharger** pour exporter le planning (CSV).
2. **T-02 — Conflit avec l'agenda personnel** : *Dr Mbarga* → *Nouveau cours*, **mercredi 10:00–12:00**.
   Alerte avec **Reporter l'activité personnelle** et **Proposer un autre créneau libre**.
3. **T-03 — Permutation en un clic** : *Dr Mbarga* → cours **mercredi 14:00–16:00, salle A101, RSI 1** →
   **Demander une permutation / libération de salle**. Déconnexion, puis *Pr Njoya* → **Permutations** →
   **Accepter la demande** : les deux plannings sont mis à jour, les promotions notifiées.
4. **T-04 — Hors-ligne** : *Paramètres* → désactivez la connexion, envoyez un message : il passe en file ;
   réactivez : synchronisation automatique et entrée `SYNC` dans l'audit.
5. **T-05 — Messagerie** : *Messages* → groupes par établissement, filière et promotion ; un étudiant ne voit
   que les groupes de sa promotion.
6. **T-06 — Sécurité** : 5 mots de passe erronés → verrouillage 30 s ; en *Direction* → **Supervision SOC** →
   *Simuler un accès 403*, puis activez *Simuler une falsification* : la rupture de chaîne SHA-256 est détectée.

## 5. Architecture du code

```
lib/
├── main.dart · app.dart            point d'entrée, MaterialApp, thèmes, localisation FR
├── core/        theme.dart · util.dart
├── domain/      models.dart · conflict_engine.dart · security.dart (audit SHA-256, hachage)
├── data/        seed.dart                      jeu de données de démonstration
├── state/       app_state.dart                 ChangeNotifier : session, RBAC, règles métier, hors-ligne
└── ui/          shell.dart · widgets/ · screens/ (connexion, tableau de bord, emploi du temps,
                 éditeur de cours, agenda, permutations, messages, notifications, SOC, salles,
                 établissements, paramètres)
test/            domain_test.dart (moteur de conflits, audit, RBAC, scénarios) · widget_test.dart
```

Principe : **toute écriture** passe par `AppState` (contrôle de permission → détection de conflits →
écriture → entrée d'audit → notifications ciblées). La couche `domain/` est du Dart pur, réutilisable côté serveur.

## 6. Correspondance avec le rapport (honnêteté sur le périmètre)

| Exigence du rapport | Dans cette version |
|---|---|
| Interfaces dédiées par rôle, RBAC | ✅ implémenté (navigation et permissions par rôle, refus 403 journalisés) |
| MFA comptes privilégiés | ✅ simulé (code `123456`) ; TOTP réel à brancher côté serveur |
| Anti-conflits salle / enseignant / promotion / agenda perso | ✅ moteur testé, blocage atomique |
| Permutation en un clic + réinitialisation des plannings | ✅ transaction avec retour arrière |
| Notifications ciblées par promotion, téléchargement | ✅ (export CSV copié dans le presse-papiers) |
| Mode hors-ligne + synchronisation | ✅ cache local (`shared_preferences`) + file d'opérations ; **cache non chiffré** |
| Messagerie par groupes | ✅ locale ; chiffrement de bout en bout à faire avec le serveur |
| Journal WORM chaîné SHA-256 | ✅ chaîne vérifiable ; durcissement WORM réel côté serveur |
| Multi-établissements | ✅ modèle multi-tenant + provisionnement (génère le service Docker) ; données seed pour 1 établissement |
| Docker, segmentation réseau, TLS 1.3, non-root | ✅ reverse proxy + service web durcis (voir §7) |
| PostgreSQL, Redis, JWT, WAF, Suricata, Wazuh | ⏳ phase backend : gabarits en commentaire dans `docker-compose.yml` |

Cette version est un **client complet avec couche de données locale** : l'API serveur (PostgreSQL ACID, Redis, JWT)
se branchera en remplaçant `AppState` par un dépôt réseau, sans toucher à l'interface ni au moteur de conflits.

## 7. Déploiement Docker

```bash
# 1) certificat TLS de développement (choisir UNE option)
sh scripts/generate-certs.sh
# ou, sans OpenSSL local (PowerShell/bash) :
docker run --rm -v "${PWD}/certs:/certs" --entrypoint sh alpine/openssl -c "openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout /certs/server.key -out /certs/server.crt -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' && chmod 644 /certs/server.key"

# 2) construire et lancer
docker compose up --build -d

# 3) ouvrir https://localhost  (accepter le certificat auto-signé)
docker compose logs -f
docker compose down
```

Sécurité du déploiement : réseau `net_app` **interne** (aucun accès Internet, aucun port publié), seul le proxy
est exposé ; TLS 1.3 + HSTS ; redirection HTTP→HTTPS ; limitation de débit ; conteneurs **non-root**, système de
fichiers en lecture seule, `cap_drop: ALL`, `no-new-privileges` ; en-têtes CSP / nosniff / anti-clickjacking.

## 8. Dépannage

- *Page blanche en Docker* : la CSP autorise `www.gstatic.com` (CanvasKit, polices). Sur un campus sans Internet,
  empaquetez CanvasKit localement ou assouplissez la CSP selon votre politique.
- *Port 80/443 occupé* : changez `"443:8443"` en `"8443:8443"` dans `docker-compose.yml`.
- *Erreur `surfaceContainerHighest`* : mettez Flutter à jour (≥ 3.22).
- *Réinitialiser les données* : Paramètres → « Réinitialiser la démo ».
