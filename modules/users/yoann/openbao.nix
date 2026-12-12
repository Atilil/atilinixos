_: {
  den.aspects.yoann.homeManager = {
    config,
    pkgs,
    ...
  }: let
    bao = "${pkgs.openbao}/bin/bao";
    rbw = "${config.programs.rbw.package}/bin/rbw";
  in {
    # The session lands in ~/.vault-token, shared by every repo that calls `use openbao`.
    programs.direnv.stdlib = ''
      use_openbao() {
        export BAO_ADDR='https://bao.macopla.com:8200'
        if ! ${bao} token lookup >/dev/null 2>&1; then
          # 3>&-: rbw-agent, started here, would inherit direnv's pipe (fd 3) and block it
          if ${rbw} unlock >/dev/null 2>&1 3>&-; then
            printf '%s' "$(${rbw} get openbao-yoann)" |
              ${bao} write -field=token auth/userpass/login/yoann password=- |
              ${bao} login -no-print - ||
              log_error "OpenBao userpass login failed"
          else
            log_error "rbw could not unlock"
          fi
        fi
      }
    '';
  };
}
