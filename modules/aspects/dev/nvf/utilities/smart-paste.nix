_: {
  den.aspects.nvf.homeManager = _: {
    programs.nvf.settings.vim.utility.smart-paste-nvim = {
      enable = true;
      # Indentation is meaning in YAML: a wrong guess silently moves the pasted keys to another parent
      setupOpts.exclude_filetypes = [
        "yaml"
        "yaml.ansible"
        "yaml.docker-compose"
        "yaml.gitlab"
        "dockercompose"
        "helm"
      ];
    };
  };
}
