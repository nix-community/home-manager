{
  programs.omnidiff = {
    enable = true;
    git.enable = true;
    jujutsu.enable = true;
  };

  test.asserts.assertions.expected = [
    "programs.omnidiff.git.enable requires programs.git.enable."
    "programs.omnidiff.jujutsu.enable requires programs.jujutsu.enable."
  ];
}
