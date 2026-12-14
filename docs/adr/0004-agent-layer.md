# La config d'agent est un socle agentique en formats ouverts, branché sur chaque harness par un adaptateur

Plusieurs harness tournent côte à côte (Claude Code, opencode, un harness de test) et doivent partager le même contexte, les mêmes skills et les mêmes serveurs MCP sans copies qui divergent. Trois décisions organisent cette config ; chacune coûte cher à défaire, car elle fixe les noms de fichiers de tous les repos ou la forme de chaque adaptateur.

## `AGENTS.md` est la source du contexte

Chaque contexte (global, workspace, repo) s'écrit dans un `AGENTS.md`, au contenu neutre : « l'agent », et toute mention propre à un harness est étiquetée. Dans chaque repo, un lien `CLAUDE.md → AGENTS.md` versionné le fait lire par Claude Code, qui ignore `AGENTS.md` dès qu'un `CLAUDE.md` existe plus haut. Un futur harness lit `AGENTS.md` à coup sûr, alors que le repli sur `CLAUDE.md` n'est garanti que pour opencode et pi. Écartés : garder `CLAUDE.md` comme source, qui lie le contexte au repli de chaque harness ; le plugin builtin `cc-plugin-agents-md` (`instructionFiles`), peu documenté ; les imports `@`, lus par Claude Code seul. Voir [#202](https://forge.macopla.com/yoann/NixOS/issues/202).

## Le socle agentique est séparé des adaptateurs

`modules/users/yoann/agent-layer/` ne contient que des fichiers lus tels quels, sans `.nix` : contexte global, contexte workspace, skills. Il est lié hors store, donc modifiable sans rebuild. À côté, un dossier adaptateur par harness (`claude/`, `opencode/`, `pi/`) porte le paquet, la config, les liens vers le socle et ce qui reste natif ; il ne copie jamais le socle. Le socle reste dans le repo `nixos` pour se déployer sur toute machine Nix. Retirer un harness revient à supprimer son adaptateur, sans toucher au socle. Écartés : un repo dédié au socle, et des fichiers de socle mêlés aux modules d'un harness, qui le lieraient aux chemins de Claude Code. Voir [#200](https://forge.macopla.com/yoann/NixOS/issues/200).

## Pas de format pivot : agents, hooks et mémoire restent natifs

Chaque harness garde ses agents et ses hooks natifs dans son adaptateur (Claude Code : `agents/`, hooks en scripts ; opencode : `agents/`, plugins TS). Un agent ou un hook s'écrit et se teste sur un harness, puis un agent le porte à la main vers les autres. Ils sont très peu nombreux, et leurs formats diffèrent trop (modèle, `tools` contre `permissions`, scripts shell contre plugins TS) : un format pivot ou une traduction scriptée serait de la sur-ingénierie, et produirait des fichiers moins lisibles que les natifs. La mémoire reste aussi propre à chaque harness ; les préférences durables qui doivent suivre tous les harness sont promues au contexte. Écartés : un format maison traduit par script, un plugin opencode qui appelle les hooks de Claude Code avec un JSON au format Claude, et un serveur MCP `memory` commun, qui doublerait l'auto memory de Claude Code. Voir [#203](https://forge.macopla.com/yoann/NixOS/issues/203), [#204](https://forge.macopla.com/yoann/NixOS/issues/204) et [#205](https://forge.macopla.com/yoann/NixOS/issues/205).

## Conséquences

Un nouveau harness reçoit contexte, skills et MCP par un adaptateur fait de liens et de config, sans toucher au socle. Tout repo du workspace porte un `AGENTS.md` et un lien `CLAUDE.md` versionné. Un agent ou un hook ajouté sur un harness n'existe pas sur les autres tant qu'il n'a pas été porté.
