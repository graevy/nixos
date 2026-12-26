{ config, lib, pkgs, vars, ... }:
{
  boot = {
    binfmt.emulatedSystems = [ "aarch64-linux" ];
    binfmt.preferStaticEmulators = true;
    loader = {
      systemd-boot.enable = true;
      efi = {
        canTouchEfiVariables = true;
        efiSysMountPoint = "/boot";
      };
      # for 25.11?
      # will eventually want to switch to https://github.com/RefindPlusRepo/RefindPlus
      # https://github.com/NixOS/nixpkgs/pull/414394#issuecomment-2949492057
      # grub.enable = false;
      # refind = {
      #   enable = true;
      #   version = "stable";
      # };
    };

    # defaults to 60. i really don't want to use swap unless i'm about to oom
    kernel.sysctl."vm.swappiness" = 10;
  };

  # unfortunately my laptop started crashing under load recently, much more often when swap is enabled.
  # it's pushing 8 years now of very heavy use, can't really blame it.
  # swapDevices = [{
  #   device = "/var/lib/swapfile";
  #   size = 8*1024; # megs
  #   options = [ "discard" ];
  #   # encrypts ram contents so they don't leak to disk. appears to cause crashes?
  #   randomEncryption.enable = true;
  # }];

  nix = {
    package = pkgs.nixVersions.stable;
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
    };
  };

  nixpkgs = {
    # if i ever bother to switch to unstables
    config = {
      allowUnfree = true;
      permittedInsecurePackages = [];
    };
    # overlays = [
    #   # https://github.com/NixOS/nixpkgs/issues/371837
    #   (final: prev: {
    #     jackett = prev.jackett.overrideAttrs { doCheck = false; };
    #   })
    # ];
  };

  home-manager = {
    backupFileExtension = "backup";
    users = {
      "${vars.me}" = import (./. + "/home-manager-${vars.me}.nix");
      root = import (./. + "/home-manager-${vars.me}.nix");
    };
  };

  # secrets manager, input from flake
  # edit: `sops secrets/secrets.json` (SOPS_AGE_KEY_FILE -> ${vars.homeDir}/crypt/sops/admin.txt)
  # recipients live in .sops.yaml; decrypted to /run/secrets/<name> at activation
  sops = {
    defaultSopsFile = ./secrets/secrets.json;
    defaultSopsFormat = "json";

    # encrypted secrets live in ./secrets (committed). at activation they're decrypted
    # to /run/secrets/<name> (ramfs: never on disk, never in the nix store).
    # reference them via config.sops.secrets.<name>.path, not the literal path.

    # dedicated ML-KEM-768 + X25519 hybrid age key (root 0600), not the ed25519 ssh host key.
    # must live outside ~/crypt: it decrypts gocryptfs-key, which is what mounts ~/crypt.
    # backup copy: ${vars.homeDir}/crypt/sops/x13-host.txt
    # reinstall => `install -m 600 <backup> /var/lib/sops-nix/key.txt` before switching
    age.keyFile = "/var/lib/sops-nix/key.txt";
    age.sshKeyPaths = [ ];
    gnupg.sshKeyPaths = [ ];

    secrets = {
      gocryptfs-key = { owner = vars.me; };
      syncthing-gui-password = { owner = vars.me; };
      # declarative login password; value must be a `mkpasswd -m yescrypt` hash.
      # set it in secrets.json BEFORE enabling, or you lock yourself out
      # "${vars.me}-password" = { neededForUsers = true; };
    };
    templates = {};
  };

  time.timeZone = "America/Los_Angeles";

  i18n.defaultLocale = "en_US.UTF-8";
  # TODO
  # console = {
  #   font = "DejaVuSansMono";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  networking = {
    hostName = "${vars.hostName}";
    networkmanager.enable = true;
    firewall.enable = false;
    networkmanager.plugins = [ pkgs.networkmanager-openconnect ];
  };

  environment = {
    variables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      TERM = "alacritty";
      XCURSOR_SIZE = 24;
      HISTCONTROL = "ignorespace";
      # desktop portals
      GTK_USE_PORTAL = 1;
      GTK_THEME="Dracula";
      # the "please god just fucking use wayland" env vars section
      NIXOS_OZONE_WL = 1;
      XDG_SESSION_TYPE="wayland";
      QT_QPA_PLATFORM="wayland";
      GDK_BACKEND="wayland";
      MOZ_ENABLE_WAYLAND=1;
      JBR_USE_WAYLAND=1;

      # intel cpu hack
      LIBVA_DRIVER_NAME = "iHD";
      # need to tell java apps using awt that my windows are "nonreparenting" because sway
      _JAVA_AWT_WM_NONREPARENTING = 1;
    };
  };

  users.users = {
    ${vars.me} = {
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" "wireshark" "torrent" "docker" "libvirtd" ];
      # packages = with pkgs; [ ];
      # hashedPasswordFile = config.sops.secrets."${vars.me}-password".path;
    };
  };
  # users.mutableUsers = false;  # only alongside hashedPasswordFile above

  # virtualisation = {
  #   libvirtd.enable = true;
  #   spiceUSBRedirection.enable = true;
  #   docker = {
  #     enable = true;
  #   };
  #   oci-containers = {
  #     backend = "docker";
  #     containers = {}
  #   };
  # };

  users.groups = {
    mlocate = {};
    headscale = {};
    libvirtd = {};
  };

  programs = {
    sway = {
      enable = true;
    };
    nix-ld.enable = true; # maybe
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };
    virt-manager.enable = true;
    steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
    };
    fuse.userAllowOther = true;
  };

  services = {

    dbus.enable = true;     # likely doesn't need to be explicitly enabled because of sway
    fwupd.enable = true;    # firmware updates
    libinput.enable = true; # touchpad support
    upower.enable = true;   # so that apps can query power status. performance optimization for firefox

    # many of these are disabled via systemd.services.<service>.wantedBy below
    openssh.enable = false; # no inbound ssh; client still works
    ollama.enable = false;
    # userspace-policing oom killer daemon sitting ahead of the kernelspace's

    # fingerprint daemon, also pam
    fprintd = {
      enable = true;
      enablePam = true;
    };

    # CUPS
    printing =  {
      enable = true;
      startWhenNeeded = true;
      drivers = [ pkgs.gutenprint pkgs.brlaser pkgs.cnijfilter2 ];
    };
    earlyoom = {
      enable = true; freeMemThreshold = 10; # freeSwapThreshold = 5; # percentage
    };
    # link-local mDNS discovery
    avahi = {
      enable = true; nssmdns4 = true; openFirewall = true;
    };
    tor = {
      enable = true; client.enable = true; # faster client port, default 9063
    };
    headscale = {
      enable = true;
      user = "${vars.me}";
      group = "headscale";
      address = "127.0.0.1";
      port = 64081;
      settings = {
        dns = {
          magic_dns = true;
          base_domain = "tailnet.example";
          search_domains = [];
          nameservers.global = [ "1.1.1.1" "8.8.8.8" ];
        };
      };
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      jack.enable = false;
    };

    tlp = {
      enable = true;
      settings = {
        CPU_SCALING_GOVERNOR_ON_AC = "powersave";
        CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

        CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
        CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";

        CPU_BOOST_ON_AC = 1;
        CPU_BOOST_ON_BAT = 0;

        CPU_HWP_DYN_BOOST_ON_AC = 1;
        CPU_HWP_DYN_BOOST_ON_BAT = 0;

        PLATFORM_PROFILE_ON_AC = "performance";
        PLATFORM_PROFILE_ON_BAT = "low-power";

        START_CHARGE_THRESH_BAT0 = 84;
        STOP_CHARGE_THRESH_BAT0 = 85;

        # CPU_MIN_PERF_ON_AC = 0;
        # CPU_MAX_PERF_ON_AC = 100;
        # CPU_MIN_PERF_ON_BAT = 0;
        # CPU_MAX_PERF_ON_BAT = 70;
      };
    };
  };
  systemd = {
    sockets = {
      cups.wantedBy = lib.mkForce [ ];
    };
    services = {
      # this is the simplest nixos pattern i have found to (manually) lazy-load services.
      # `services.printing.enabled = false` means the unit file doesn't get created; can't `systemctl start cups` without this
      # note that the initial declaration is in services, not systemd.services;
      # declaring custom services here would also work, but is less stable
      cups.wantedBy = lib.mkForce [ ];
      headscale.wantedBy = lib.mkForce [ ];
      tor.wantedBy = lib.mkForce [ ];
      avahi.wantedBy = lib.mkForce [ ];

      # ~/crypt.cipher -> ~/crypt, unlocked with the sops-decrypted passphrase.
      # runs as ${vars.me}; allow_other (programs.fuse.userAllowOther) lets root in too
      gocryptfs-crypt = {
        description = "gocryptfs mount of ${vars.homeDir}/crypt";
        wantedBy = [ "multi-user.target" ];
        unitConfig.RequiresMountsFor = [ vars.homeDir ];
        path = [ "/run/wrappers" ]; # setuid fusermount
        serviceConfig = {
          Type = "simple";
          User = vars.me;
          Group = "users";
          ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${vars.homeDir}/crypt";
          ExecStart = lib.concatStringsSep " " [
            "${pkgs.gocryptfs}/bin/gocryptfs" "-fg" "-allow_other"
            "-passfile" config.sops.secrets.gocryptfs-key.path
            "${vars.homeDir}/crypt.cipher" "${vars.homeDir}/crypt"
          ];
          ExecStop = "/run/wrappers/bin/fusermount3 -u ${vars.homeDir}/crypt";
          Restart = "on-failure";
          RestartSec = 5;
          # 10 = mountpoint not empty (already mounted), 12 = wrong password
          RestartPreventExitStatus = [ 10 12 ];
        };
      };

      incrementTTL = {
        enable = true;
        description = "Increment TTL by 1 to avoid simple tunnel traffic detection";
        wantedBy = [ "multi-user.target" ];
        after = [ "sysinit.target" ];
        serviceConfig = {
          Type = "oneshot";
          # oh god oh fuck
          ExecStart = lib.concatStringsSep " " [
            "/bin/sh" "-c"
            "'read -r ipv6 < /proc/sys/net/ipv6/conf/default/hop_limit &&"
            "echo $((ipv6 + 1)) > /proc/sys/net/ipv6/conf/default/hop_limit &&"
            "read -r ipv4 < /proc/sys/net/ipv4/ip_default_ttl &&"
            "echo $((ipv4 + 1)) > /proc/sys/net/ipv4/ip_default_ttl'"
          ];
        };
      };
    };

    # xdg-desktop-portal needs user $PATH to open applications correctly
    # https://github.com/flatpak/xdg-desktop-portal-gtk/issues/440
    user.services.xdg-desktop-portal.serviceConfig.Environment = [
      ''PATH=/run/current-system/sw/bin:/etc/profiles/per-user/%i/bin:$PATH''
    ];

    tmpfiles.rules = [
      "d /mnt 0755 root root"
      "d /var/www/ 0755 root root"

      # root inherits my configs
      # e.g. /home/a/.bashrc must be `drw-r--r-- root root` to avoid priv-esc on root shell
      # this works well except for ssh, nvim...things i try not to do as root anyway
      "L /root/.bashrc - - - - ${vars.homeDir}/.bashrc"
      "L /root/.gitconfig - - - - ${vars.homeDir}/.gitconfig"
      # "L /root/.local/share/nvim - - - - ${vars.homeDir}/.local/share/nvim"
    ];
  };

  # system.activationScripts = {
  #   # https://www.rodsbooks.com/refind/themes.html
  #   # set to a 1x1 black pixel so that the background isn't 7F7F7F fullbright grey
  #   refindBlackBackground = {
  #     text = ''${pkgs.imagemagick}/bin/magick -size 1x1 canvas:black /boot/EFI/refind/background.png'';
  #     # deps = [ "bootloader" ];
  #   };
  # };

  xdg = {
    portal = {
      enable = true;
      extraPortals = with pkgs; [
        xdg-desktop-portal-gtk
        xdg-desktop-portal-wlr
      ];
      config = {
        sway = {
          # setting sway.enable by default sets this to gtk
          # wlr has features, gtk has compatibility
          # try wlr first, then fallback to gtk
          default = lib.mkForce [ "wlr" "gtk" ];
          "org.freedesktop.impl.portal.Screenshot" = ["wlr"];
          "org.freedesktop.impl.portal.ScreenCast" = ["wlr"];
        };
      };
      xdgOpenUsePortal = true;
      wlr = {
        enable = true;
        settings = {
          screencast = {
            output_name = "eDP-1";
            max_fps = 30;
            chooser_type = "simple";
            chooser_cmd = "${pkgs.slurp}/bin/slurp -f %o -or";
          };
        };
      };
    };
    mime = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/http" = "firefox.desktop";
        "x-scheme-handler/https" = "firefox.desktop";
        "text/html" = "firefox.desktop";
        "x-scheme-handler/file" = "org.kde.dolphin.desktop";
        "inode/directory" = "org.kde.dolphin.desktop";
      };
    };
  };

  security = {
    rtkit.enable = true;
    pam.services.swaylock = {};
    polkit.enable = true;
    # if soteria ever does fingerprints properly
    # soteria.enable = true;
    pam.services.polkit-1.fprintAuth = true;
  };

  hardware = {
    graphics = {
      enable = true;
      extraPackages = with pkgs; [
        intel-media-driver     # VA-API decode/encode
        vpl-gpu-rt             # QSV hardware acceleration replacement
        intel-compute-runtime  # Optional OpenCL support
      ];
    };
    bluetooth.enable = true;
  };

  # don't touch it
  system.stateVersion = "24.11"; # don't you dare
}
