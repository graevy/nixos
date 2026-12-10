{ lib, pkgs, config, ... }:
let
  vars = import ./vars.nix;
in
{
  home = {
    stateVersion = "${vars.homeManagerVersion}";
    sessionVariables = {
      CLAUDE_CONFIG_DIR = "${vars.homeDir}/crypt/claude";
    };
  };

  xdg = {
    autostart.enable = true;
    mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = "firefox.desktop";
        "x-scheme-handler/file" = "org.kde.dolphin.desktop";
        "inode/directory" = "org.kde.dolphin.desktop";
        "image/jpeg" = "feh.desktop";
        "image/png" = "feh.desktop";

        "x-scheme-handler/http" = "firefox.desktop";
        "x-scheme-handler/https" = "firefox.desktop";
        "x-scheme-handler/about" = "firefox.desktop";
        "x-scheme-handler/unknown" = "firefox.desktop";
        # "x-scheme-handler/mailto";
        #
        # "video" = "vlc.desktop";
        # "audio" = "vlc.desktop";
        #"text/calendar"
      };
    };
  };

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = ["qemu:///system"];
      uris = ["qemu:///system"];
    };
    "org/gnome/desktop/interface".color-scheme = "prefer-dark";
  };
  # darkmode slop
  gtk = {
    enable = true;
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
    gtk4.theme = config.gtk.theme;
  };
  qt = {
    enable = true;
    platformTheme.name = "adwaita";
    style = {
      name = "adwaita-dark";
      package = pkgs.adwaita-qt;
    };
  };

  # sops.secrets."gocryptfs-key" = {
  #   sopsFile = ./secrets.yaml;
  #   mode = "0400";
  # };

  # home.fileSystems = {
  #   "${vars.homeDir}/test" = {
  #     device = "${vars.homeDir}/test.encrypted";
  #     fsType = "fuse.gocryptfs";
  #     options = [
  #       "rw"
  #       "noatime"
  #       "allow_other"
  #       "exec"
  #       "x-systemd.requires=graphical-session.target"
  #       # TODO: better model for home-manager sops?
  #       # "extpass=cat ${sops.secrets.gocryptfs-key.path}"
  #     ];
  #   };
  # };

  programs = {
    git = {
      enable = true;
		settings.user = {
			name = "${vars.gitName}";
			email = "${vars.gitEmail}";
		};
    };
    firefox = {
      enable = true;
      configPath = "${config.xdg.configHome}/mozilla/firefox";
      nativeMessagingHosts = [ pkgs.keepassxc ];
    };
    keepassxc = {
      enable = true;
      # doesn't seem to work. writes a file successfully, options don't seem to do anything
		#     settings = {
		#       browser.enabled = true;
		#       gui.applicationTheme = "dark";
		# };
    };
  };

  services = {
    syncthing = {
      enable = true;
      # guiCredentials = {
      #   username = "${vars.me}";
      #   passwordFile = ;
      # };
      # override *WebUI* devices/folders
      overrideDevices = true;
      overrideFolders = true;
      settings = {
        devices = {
		    "home" = { id = "TAJOPPQ-M4CXQQL-MCCN7D4-Q3LEBTI-MXPFKEC-EQL2I6C-YC2A2MD-2KRB7QD"; };
          "x13" = { id = "NA6KKYS-P6LV53X-I5QRQB7-WQUHIZD-N4CEWOF-Z5VOPT7-JA2YKLI-U3FZ7A6"; };
          "very" = { id = "HN7JQZO-HY4SYNO-F5ZOIZI-5EBCBSR-BFHTOFX-RSVX5RV-LVWUCYR-RQYJRAX"; };
          "baby" = { id = "QA46X3F-UHHIGX3-4H4KG5Y-ULQBBKL-4VRDYUF-KRX26YZ-AMXCO3F-NYJSXQO"; };
          # "kob" = { id = ""; };
        };
        folders = {
          "crypt-cipher" = {
            path = "${vars.homeDir}/crypt.cipher";
            devices = [ "home" "baby" "x13" "very" ];
            ignorePerms = false;
          };
          "music" = {
            path = "${vars.homeDir}/Music";
            devices = [ "home" "baby" "x13" "very" ];
            ignorePerms = false;  # "don't sync file perms by default"
          };
          "books" = {
            path = "${vars.homeDir}/Documents/books";
            devices = [ "home" "baby" "x13" "very" ];
            ignorePerms = false;
          };
          "misc" = {
            path = "${vars.homeDir}/sync";
            devices = [ "home" "baby" "x13" "very" ];
            ignorePerms = false;
            versioning = {
              type = "simple";
              params = {
                keep = "10";
                cleanoutDays = "0";
              };
            };
          };
        };
      };
    };
  };

  systemd.user = {
    services = {
	   syncthing.Install.WantedBy = lib.mkForce [ ];
      prowlarr = {
        Unit = {
          Description = "Prowlarr";
          After = [ "network.target" ];
          BindsTo = [ "torrent.target" ];
        };
        Service = {
          Type = "simple";
          ExecStart = "${pkgs.prowlarr}/bin/Prowlarr -nobrowser -data=%h/.local/share/prowlarr";
          Restart = "on-failure";
        };
        Install = {
          WantedBy = [ "torrent.target" ];
        };
      };

      # jackett = {
      #   Unit = {
      #     Description = "Jackett";
      #     After = [ "network.target" ];
      #     BindsTo = [ "torrent.target" ];
      #   };
      #   Service = {
      #     Type = "simple";
      #     ExecStart = "${pkgs.jackett}/bin/Jackett --NoRestart --DataFolder %h/.local/share/jackett --Port 9697";
      #     Restart = "on-failure";
      #   };
      #   Install = {
      #     WantedBy = [ "torrent.target" ];
      #   };
      # };

      transmission = {
        Unit = {
          Description = "Transmission BitTorrent Daemon";
          After = [ "network.target" ];
          BindsTo = [ "torrent.target" ];
        };
        Service = {
          Type = "simple";
        ExecStart = lib.concatStringsSep " " [
          "${pkgs.transmission_4}/bin/transmission-daemon"
          "-f"
          "--config-dir %h/.local/share/transmission"
          "-w %h/.local/share/transmission/torrents"
          "--bind-address-ipv4 127.0.0.1"
          "--rpc-bind-address 127.0.0.1"
        ];
          ExecReload = "${pkgs.coreutils}/bin/kill -s HUP $MAINPID";
          Restart = "on-failure";
        };
        Install = {
          WantedBy = [ "torrent.target" ];
        };
      };
    };

    targets = {
      torrent = {
        Unit = {
          Description = "toggle torrent services via `systemctl --user [start|stop] torrent.target`";
        };
        Install.WantedBy = [ "" ];
      };
    };

    tmpfiles.rules = [
      "d %h/.local/share/transmission 0755 - - -"
      "d %h/.local/share/prowlarr 0755 - - -"
      "d %h/.local/share/jackett 0755 - - -"
		# "d %h/.local/state/nix/profiles 0755 - - -"

		"d ${vars.homeDir}/code 0755 ${vars.me} users"
		"d ${vars.homeDir}/Music 0755 ${vars.me} users"
		"d ${vars.homeDir}/Pictures 0755 ${vars.me} users"
		"d ${vars.homeDir}/crypt.cipher 0755 ${vars.me} users"
		"d ${vars.homeDir}/sync 0755 ${vars.me} users"

      "L %h/torrents - - - - %h/.local/share/transmission/torrents"
      "L %h/lutris - - - - %h/.local/share/lutris/games"

      "L %h/.ssh - - - - %h/crypt/ssh"
      "L %h/.kube - - - - %h/crypt/kube"
      "L %h/.talos - - - - %h/crypt/talos"
    ];

    # i'm not sure if this is a good pattern generally, but
	 # copying these into systemd mimics the behavior of configuration.nix environment.variables
	 sessionVariables = config.home.sessionVariables;
  };
}

