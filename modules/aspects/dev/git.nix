_: {
  den.aspects.dev = {
    homeManager = {
      config,
      lib,
      pkgs,
      ...
    }: let
      forgeSigningKey = config.user-info.publicKeys.forgejo;

      allowedSigners = "${config.xdg.configHome}/git/allowed_signers";
      dispatchToRepo = {
        stage,
        preCommitArgs ? "",
      }: ''
        if [ -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ]; then
          PATH="${pkgs.git}/bin:$PATH" exec ${pkgs.pre-commit}/bin/pre-commit run --hook-stage ${stage} ${preCommitArgs}
        fi

        local_hook="$(git rev-parse --git-common-dir)/hooks/${stage}"
        if [ -x "$local_hook" ]; then
          exec "$local_hook" "$@"
        fi
      '';

      commitTemplate = pkgs.writeText "git-commit-template" ''

        # Conventional Commits : type(scope optionnel): description
        # La description est en anglais, à l'impératif, sans point final.
        #
        #   feat      nouvelle fonctionnalité
        #   fix       correction de bug
        #   refactor  réécriture sans changement de comportement
        #   docs      documentation uniquement
        #   ci        pipelines CI/CD
        #   build     système de build, dépendances, packaging
        #   chore     maintenance qui ne touche pas au code applicatif
        #   test      ajout ou correction de tests
        #   perf      amélioration de performance
        #   revert    annulation d'un commit précédent
        #
        # Exemples :
        #   feat(proxmox): read API token from OpenBao
        #   chore(deps): bump pre-commit-hooks
      '';
    in {
      # Forgejo CLI (no home-manager module); env login overrides ~/.config/tea/config.yml
      home.packages = [
        (pkgs.symlinkJoin {
          name = "tea-forgejo-token";
          paths = [pkgs.tea];
          nativeBuildInputs = [pkgs.makeWrapper];
          postBuild = ''
            wrapProgram $out/bin/tea \
              --set GITEA_INSTANCE_URL https://forge.macopla.com \
              --run 'if [ -r /run/secrets/forgejo_token_yoann ]; then export GITEA_TOKEN="$(cat /run/secrets/forgejo_token_yoann)"; fi'
          '';
          inherit (pkgs.tea) meta;
        })
      ];

      xdg.configFile."git/allowed_signers".text = ''
        ${config.user-info.emails.primary} namespaces="git" ${forgeSigningKey}
      '';

      programs = {
        delta = {
          enable = true;
          enableGitIntegration = true;
        };

        gh = {
          enable = true;
          settings = {
            git_protocol = "ssh";
            pager = lib.getExe config.programs.delta.package;
            editor = "vim";
            telemetry = "disabled";
            color_labels = "enabled";
          };
          extensions = [pkgs.gh-enhance];
        };

        gh-dash = {
          enable = true;
          settings = {
            prSections = [
              {
                title = "Open";
                filters = "is:open user:Atilil";
              }
              {
                title = "Needs my review";
                filters = "is:open review-requested:@me";
              }
              {
                title = "Mine";
                filters = "is:open author:@me";
              }
            ];
            issuesSections = [
              {
                title = "Open";
                filters = "is:open user:Atilil";
              }
              {
                title = "Assigned";
                filters = "is:open assignee:@me";
              }
            ];
            keybindings.prs = [
              {
                key = "T";
                name = "actions (enhance)";
                command = "gh enhance -R {{.RepoName}} {{.PrNumber}}";
              }
            ];
          };
        };

        git = {
          enable = true;
          signing = {
            key = "258F8A6F96D761EE";
            signByDefault = false;
          };
          includes =
            [
              {
                condition = "gitdir:~/Projets/quickdata/";
                contents.commit.gpgsign = true;
              }
            ]
            ++ map (url: {
              condition = "hasconfig:remote.*.url:${url}";
              contents = {
                gpg.format = "ssh";
                gpg.ssh.allowedSignersFile = allowedSigners;
                user.signingkey = "key::${forgeSigningKey}";
                commit.gpgsign = true;
                tag.gpgsign = true;
              };
            }) [
              "git@forge.macopla.com:*/**"
              "ssh://git@forge.macopla.com*/**"
              "https://forge.macopla.com/**"
            ];
          hooks.pre-commit = pkgs.writeShellScript "pre-commit" ''
            set -uo pipefail
            global_checks() {
              local fail=0
              local max_size=5242880 # 5 MiB
              ${pkgs.gitleaks}/bin/gitleaks git --staged --redact -v || fail=1
              while IFS= read -r -d "" file; do
                [ -f "$file" ] || continue
                size=$(${pkgs.coreutils}/bin/stat -c%s "$file")
                if [ "$size" -gt "$max_size" ]; then
                  echo "pre-commit: $file is $size bytes (limit: $max_size)" >&2
                  fail=1
                fi
                if ${pkgs.gnugrep}/bin/grep -lE '^(<{7}|={7}|>{7})( |$)' "$file" >/dev/null; then
                  echo "pre-commit: merge conflict markers found in $file" >&2
                  fail=1
                fi
              done < <(git diff --cached --name-only -z --diff-filter=ACM)
              return "$fail"
            }
            if [ -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ]; then
              : # the repo's own hooks cover these checks, avoid running them twice
            elif [ "$(git config --bool hooks.skipGlobal)" = true ]; then
              echo "pre-commit: hooks.skipGlobal is set, skipping global checks" >&2
            else
              global_checks || exit 1
            fi
            ${dispatchToRepo {stage = "pre-commit";}}
          '';
          hooks.commit-msg = pkgs.writeShellScript "commit-msg" ''
            set -uo pipefail
            if [ "$(git config --bool hooks.skipGlobal)" = true ]; then
              echo "commit-msg: hooks.skipGlobal is set, no global checks to skip" >&2
            fi
            ${dispatchToRepo {
              stage = "commit-msg";
              preCommitArgs = ''--commit-msg-filename "$1"'';
            }}
          '';
          settings = {
            user.name = config.user-info.names.gitName;
            user.email = config.user-info.emails.primary;
            init.defaultBranch = "main";
            pull.rebase = true;
            rerere.enabled = true;
            push.autoSetupRemote = true;
            fetch.prune = true;
            diff.colorMoved = "default";
            commit.verbose = true;
            commit.template = "${commitTemplate}";
            branch.sort = "-committerdate";
          };
          ignores = [
            "*~"
            "*.swp"
            ".DS_Store"
            ".direnv"
          ];
        };
      };
    };
  };
}
