# AGENTS.md — nixos

Config NixOS de `laptop`, `bigtop` (tour) et `ideapad` (laptop de maria) : Umbriel ou Hyprland
pour yoann, Plasma pour audrey et maria, home-manager intégré à NixOS. Framework **denful/den**
(pattern Dendritic : flake-parts + import-tree). Langue : français.

## Commandes

Demander confirmation avant chaque `nix build`, `nix eval`, `nix flake check`, `nh os switch` ou `nh os boot`, même avec `--dry`. Une seule opération à la fois, au premier plan. Privilégier la CI ou le builder pour les vérifications lourdes.

Pour les changements critiques (secrets, systemd, utilisateurs, kernel, bootloader), proposer un dry-run à yoann avant activation.

```bash
nh os switch            # rebuild (~10 min à froid) ; --dry pour valider sans activer ; --update pour bumper les inputs
nh os boot              # changements dbus/systemd : effet au reboot
nix run $NH_OS_FLAKE#write-flake             # regénérer flake.nix après ajout/suppression d'inputs
alejandra --exclude $NH_OS_FLAKE/flake.nix $NH_OS_FLAKE   # devshell ; --exclude nu (sans chemin absolu) est ignoré en silence
```

## Structure

`modules/` est chargé par import-tree ; l'arborescence se lit avec `ls`. Ce qu'elle ne dit pas :

- `nix/den/den.nix` : stateVersion, hosts (fleet), includes universels. `nix/den/machine.nix` : faits matériels
  (`machine.screen`, `machine.outputs`), lus via `osConfig`. `nix/den/user-info.nix` : schéma `user-info` (identité du user).
- `hosts/<host>/` : un seul aspect host, `<host>.nix` + un fichier par sujet qui y contribue (`file-system.nix`, `greeter.nix`…).
- `aspects/<catégorie>/` : un aspect par fichier, nommé comme le fichier (sauf bundles, voir Conventions).
  `wm/umbriel/` inclut desktop-theme, luciole et noctalia.
- `users/<user>/<user>.nix` : includes, compte, user-info ; un fichier par sujet à côté. Seulement ce qui est propre
  au user ; un aspect commun à tous va dans `aspects/` ou `nix/den/`.
- `users/yoann/agent-layer/` : socle agentique (ADR 0004), partagé par les harness et lu tel quel, **aucun `.nix`** :
  `AGENTS.md` (contexte global : langue, style, garde-fous), `workspace/AGENTS.md` (contexte de `~/Projets` :
  profil, repos, agents), `skills/` (skills perso). Rédaction neutre (« l'agent ») ; mention propre à un harness
  étiquetée (« Claude Code : … »).
  Modifiable à chaud sans rebuild ; un nouveau skill demande un rebuild (un lien par skill).
- `users/yoann/` : un adaptateur par harness relie le socle hors store et porte la configuration native.
  - opencode : `opencode/` lie le contexte global dans `~/.config/opencode/AGENTS.md` et lit les skills dans `~/.claude/skills`.
  - pi : `pi/` lie le contexte global et les skills dans `~/.pi/agent/`.
  - Claude Code : `claude/`. Nix seulement pour le paquet (tokens), lsp, statusline et
  `files.nix`, qui lie hors store le socle (`~/.claude/CLAUDE.md`, `~/Projets/{AGENTS,CLAUDE}.md`, un lien par skill dans
  `~/.claude/skills`, dossier réel où HM écrit son plugin) et ce qui reste propre à Claude, modifiable à chaud :
  settings.json, agents/, hooks/. Les plugins tiers sont installés par Claude Code (`enabledPlugins`).

## Conventions den

Vocabulaire : `GLOSSARY.md` (aspect, feature, bundle, group, host, machine facts…). Décisions : `docs/adr/`.

- `den.aspects.<nom>` = unité fonctionnelle, activée par inclusion dans `includes` (user ou host).
- `den.aspects.<user>.homeManager` : config HM du user ; `.provides.to-hosts.os` : config système injectée dans ses hosts.
- `den.default.homeManager.*` : HM de tous les users. `den.hosts.x86_64-linux.<host>.users` crée les nixosConfigurations.
- Classes : `os` et `homeManager`. Écrire `os`, jamais `nixos`.
- Noms d'aspects en kebab-case, identiques au nom du fichier. Exception : les **bundles** `shell`, `dev`, `ai`
  (un fichier par outil contribue au même aspect, pris en entier). Les multi-fichiers (`hyprland/`, `nvf/`,
  `noctalia/`, `kitty/`) contribuent tous au même aspect, pas à des sous-aspects.
- **Où inclure** : un aspect s'inclut à un seul endroit. `os` seul → host ; contient du `homeManager` → user
  (sa partie `os` remonte au host via `user-aspects`). Inclus par un host, son `homeManager` est perdu sans erreur
  (ADR 0003) ; `nix flake check` (check `no-hm-in-host`) le signale.
- **Valeurs par host** (ADR 0001) : faits matériels via `machine.*` (déclarés par le host, lus par la feature) ;
  tout autre réglage propre à un host dans `hosts/<host>/`. Un fichier de feature ne définit jamais `den.aspects.<host>`.
- **Catégories** (par domaine, pas par classe) : `system/` = utile sans session graphique ; `wm/` = ce que la session
  graphique demande (greeter, clavier, thème, file-manager) ; `apps/` = programmes lancés par l'user ;
  `shell/`, `dev/`, `ai/` = bundles.
- `nix/` : plomberie flake et den, y compris les aspects qui branchent un framework (`sops`, `home-manager`)
  et les schémas d'options (`machine.nix`).
- `flake-file.inputs.<x>` : déclaré dans l'aspect qui consomme `<x>`, pas centralisé.
- `_underscore.nix` : ignoré par import-tree, réservé aux `.nix` non-aspects (`_hardware.nix`, généré, à ne pas toucher).
  Jamais comme interrupteur off : un aspect désactivé se supprime (l'historique git le garde).
- Ajouter un aspect : `modules/aspects/<catégorie>/<nom>.nix` avec `den.aspects.<nom> = { homeManager = …; os = …; }`,
  `git add`, puis l'inclure.

## Gotchas

- **import-tree ne voit que les fichiers git-trackés** : `git add` avant rebuild, sinon le module manque sans erreur.
- **flake.nix est généré** (flake-file) : ne pas l'éditer.
- Pour les configurations dynamiques ou modifiées manuellement, conserver une référence externe plutôt que d'intégrer leur contenu dans Nix.
- **stateVersion figé à `"25.11"`** (`den.nix`) : ne jamais le modifier.
- **home-manager** suit la branche nixpkgs (`release-26.11`, `nix/home-manager/flake-parts.nix`). Pas de HM standalone.
- **mutableUsers = false** : mots de passe via sops uniquement (`passwd` sans effet).
- **SOPS** : secrets système (neededForUsers, dont `yoann_password`) dans `nix/sops/` ; tokens API d'un user dans
  `users/<user>/sops/`. Wrapper pour CLI tiers : `symlinkJoin` + `wrapProgram --run 'export VAR="$(cat /run/secrets/<nom>)"'`
  (voir `aspects/dev/rbw.nix`, `users/yoann/claude/package.nix`).
- **UWSM** : dans `wm/hyprland/hyprland.nix` côté HM, `package = null`, `portalPackage = null`, `systemd.enable = false`
  sont obligatoires (`withUWSM` est géré côté NixOS).
- **Clavier** : `services.xserver.xkb` du host = disposition du greeter et défaut des sessions, user primaire en
  premier (laptop `us,fr`, bigtop `us`, ideapad `fr`). Chaque user peut la remplacer : yoann dans Umbriel et
  Hyprland (`users/yoann/keyboard.nix`), audrey dans Plasma (`audrey.nix`).
- **Écrans** : Umbriel lit `machine.outputs` (état : `umbriel outputs`) ; Hyprland : `wm/hyprland/monitors.nix`.
- **Umbriel suit la branche `cachix`**, sans release : un bump du lock peut changer l'interface
  (ex. un nombre nu désigne un espace *nommé*, les positions s'écrivent `--index N`).
- **DisplayLink D6000** : module `evdi` + paquet + `systemd.services.dlm.wantedBy`. Rester en profil CPU `balanced`.
  Le zip est téléchargé par un overlay `fetchurl` (hash de nixpkgs) : à une montée de version, mettre l’URL à jour.
- **CI** : une PR ou un push sur main qui ne touche ni `modules/`, ni `flake.nix`/`flake.lock`, ni `.forgejo/` saute
  l'éval (`build.yml` et `deploy.yml`). Un module qui lit un fichier hors de `modules/` doit l'ajouter à `nix_paths`
  (`.forgejo/scripts/nix-changed.sh`). deploy réutilise le cache d'éval de la PR : fusionner en fast-forward.
- **SSH** : off sur le laptop ; on sur l'ideapad (`remote-access`).
- **Greeter** : l'aspect `greeter` porte les défauts (session Hyprland, user yoann, KWallet) en `mkDefault`, les hosts
  ne gardent que leurs écarts. Patchs en plus : `greeter.extraPatches` (ideapad), appliqués après `layout-user-session`.
  Le host qui choisit un curseur installe son paquet (`systemPackages`).
- **Claude Code** : ne pas renseigner `programs.claude-code.settings` ni `context` (HM les figerait en lecture
  seule). Les réglages appellent des commandes du PATH (`claude-hud`) ou `~/.claude/hooks/<script>`, jamais `/nix/store`.

## Sources

Options HM : `home-manager-options.extranix.com` ou le MCP `mcp-nixos` (`source: "home-manager"`) ;
search.nixos.org ne les contient pas.
Source den : `nix flake prefetch github:denful/den/<rev du flake.lock>` (chemin du store à lire).

## Agent skills

### Issue tracker

Issues Forgejo du repo `yoann/NixOS` (forge.macopla.com), via le serveur MCP `forgejo`. Voir `docs/agents/issue-tracker.md`.

### Triage labels

Les 5 labels canoniques (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). Voir `docs/agents/triage-labels.md`.

### Domain docs

Single-context : `GLOSSARY.md` + `docs/adr/` à la racine. Voir `docs/agents/domain.md`.
