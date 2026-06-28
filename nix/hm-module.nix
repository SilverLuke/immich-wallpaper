self: { config, lib, pkgs, ... }:

let
  cfg = config.programs.noctalia.plugins.immich-wallpaper;
in {
  options.programs.noctalia.plugins.immich-wallpaper = {
    enable = lib.mkEnableOption "Noctalia Immich Wallpaper Plugin";

    url = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "URL to your Immich instance (e.g. https://immich.example.com)";
    };

    apiKey = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Your Immich API key";
    };
  };

  config = lib.mkIf cfg.enable {
    home.file.".local/share/noctalia/plugins/immich-wallpaper".source = "${self.packages.${pkgs.stdenv.hostPlatform.system}.default}/share/noctalia/plugins/immich-wallpaper";

    xdg.configFile."immich-wallpaper/config" = lib.mkIf (cfg.url != "" || cfg.apiKey != "") {
      text = ''
        ${lib.optionalString (cfg.url != "") "IMMICH_URL='${cfg.url}'"}
        ${lib.optionalString (cfg.apiKey != "") "IMMICH_API_KEY='${cfg.apiKey}'"}
      '';
    };
  };
}
