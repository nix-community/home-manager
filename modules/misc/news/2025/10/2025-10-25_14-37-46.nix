{
  time = "2025-10-25T21:37:46+00:00";
  condition = true;
  message = ''
    A new module is available: `programs.charm-freeze`

    `charm-freeze` is a CLI tool that to generate mages of code and terminal
    output.

    This module allows for defining named configuration files via
    `settings.<name>` attributes, ex.

    ```nix
    {
      programs.charm-freeze = {
        enable = true;

        settings.user = {
          theme = "gruvbox-dark";
        };
      };
    }
    ```

    ...  which for `base`, `full`, and `user` may be activated at runtime by
    name;

    ```bash
    freeze -c user -l bash <<<'echo "hello world"';
    ```

    Official [configuration documentation](https://github.com/charmbracelet/freeze/blob/v0.2.2/README.md#configuration)
    has additional details for defining and loading custom configurations.
  '';
}
