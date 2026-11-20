{ config, ... }:
{
  time = "2026-12-02T11:26:08+00:00";
  condition = config.services.ssh-agent.enable;
  message = ''
    The `services.ssh-agent` module now supports askpass integration via
    `services.ssh-agent.askpassword.enable` and
    `services.ssh-agent.askpassword.program`.

    When enabled, it allows the ssh-agent to accept a pin or passphrase as
    needed e.g. when decrypting SSH keys or unlocking FIDO2/U2F hardware
    security keys.
  '';
}
