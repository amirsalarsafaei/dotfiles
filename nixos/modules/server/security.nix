{ lib, ... }:
{
  services.openssh = {
    enable = true;
    openFirewall = true;
    ports = lib.mkDefault [
      22
      2200
      56777
    ];
    settings = {
      PubkeyAuthentication = true;
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
      MaxSessions = 1000;
      MaxStartups = "100:30:500";
    };
    extraConfig = ''
      AddressFamily any
      AllowTcpForwarding yes
    '';
  };

  networking.firewall.enable = true;

  services.fail2ban = {
    enable = lib.mkDefault false;
    bantime-increment.enable = true;
    jails.sshd.settings = {
      mode = "aggressive";
      maxretry = 3;
      findtime = 600;
      bantime = 3600;
    };
  };
}
