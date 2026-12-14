# Matt Pocock's skills for every harness that reads ~/.agents/skills (opencode, pi).
# Claude Code does not read that directory and gets them from its plugin, so they never appear twice.
{inputs, ...}: {
  flake-file.inputs.mattpocock-skills = {
    url = "github:mattpocock/skills";
    flake = false;
  };

  den.aspects.ai.homeManager = {lib, ...}: let
    src = inputs.mattpocock-skills;
    # plugin.json lists only the published skills, not deprecated/ or in-progress/
    skillPaths = (lib.importJSON "${src}/.claude-plugin/plugin.json").skills;
  in {
    # One link per skill keeps ~/.agents/skills a real directory, so other tools can still add to it
    home.file = lib.listToAttrs (map (path:
      lib.nameValuePair ".agents/skills/${baseNameOf path}" {
        source = "${src}/${lib.removePrefix "./" path}";
      })
    skillPaths);
  };
}
