{ ... }:

{
  services.flatpak = {
    enable = true;

    remotes = [
      {
        name = "flathub";
        url = "https://dl.flathub.org/repo/flathub.flatpakrepo";
      }
      {
        name = "ladybird";
        url = "https://flatpak.ladybird.org/ladybird.flatpakrepo";
      }
    ];

    packages = [
      "com.usebottles.bottles"
      "io.dbeaver.DBeaverCommunity"
      "md.obsidian.Obsidian"
      "org.ladybird.Ladybird"
    ];
  };
}
