_: {
  # Hardware facts set by each host, read by user aspects through osConfig
  den.default.os = {lib, ...}: {
    options.machine = {
      screen = lib.mkOption {
        type = lib.types.nullOr (lib.types.submodule {
          options = {
            width = lib.mkOption {type = lib.types.int;};
            height = lib.mkOption {type = lib.types.int;};
          };
        });
        default = null;
        description = "Resolution of the main screen.";
      };
      outputs = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            width = lib.mkOption {type = lib.types.int;};
            height = lib.mkOption {type = lib.types.int;};
            refresh = lib.mkOption {type = lib.types.number;};
            x = lib.mkOption {
              type = lib.types.int;
              default = 0;
            };
            y = lib.mkOption {
              type = lib.types.int;
              default = 0;
            };
            scale = lib.mkOption {
              type = lib.types.int;
              default = 1;
            };
            primary = lib.mkOption {
              type = lib.types.bool;
              default = false;
            };
            onDemand = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Output the user switches on and off by hand.";
            };
            internal = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Built-in panel of a laptop.";
            };
          };
        });
        default = {};
        description = "Monitors keyed by their EDID name";
      };
    };
  };
}
