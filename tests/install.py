#!/usr/bin/env python3
"""Exercise the installer with fake package managers and an isolated home."""
import os
from pathlib import Path
import subprocess
import tempfile


with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    home = root / "home"
    home.mkdir()
    bindir = root / "bin"
    bindir.mkdir()
    log = root / "calls"
    installer = root / "install.sh"
    source = (Path(__file__).resolve().parents[1] / "install.sh").read_text()
    installer.write_text(source.replace("$HOME", "$INSTALL_TEST_HOME").replace(
        "/usr/share/", "$INSTALL_TEST_SHARE/"))
    mock = '''#!/bin/bash
set -eu
name=${0##*/}
echo "$name $*" >> "$INSTALL_TEST_LOG"
if [[ "$name" == sudo && "${FAIL_PACMAN:-}" == 1 ]]; then exit 23; fi
if [[ "$name" == git ]]; then
    target=${@: -1}
    mkdir -p "$target"
    if [[ "$target" == */.oh-my-zsh ]]; then
        mkdir -p "$target/templates"
        printf 'plugins=(git)\\n' > "$target/templates/zshrc.zsh-template"
    fi
fi
'''
    for name in ("sudo", "pacman", "paru", "git", "xdg-user-dirs-update"):
        command = bindir / name
        command.write_text(mock)
        command.chmod(0o755)
    share = root / "share"
    theme = "Flat-Remix-GTK-Blue-Dark"
    (share / "themes" / theme).mkdir(parents=True)
    env = dict(os.environ, PATH=f"{bindir}:/usr/bin:/bin",
               INSTALL_TEST_HOME=str(home), INSTALL_TEST_LOG=str(log),
               INSTALL_TEST_SHARE=str(share))

    def run(**overrides):
        return subprocess.run(["bash", str(installer)], env=dict(env, **overrides),
                              capture_output=True, text=True)

    result = run()
    assert result.returncode == 0, result.stderr
    calls = log.read_text()
    assert "sudo pacman -Syu --needed" in calls
    assert "kvantum-theme-catppuccin-git" in calls
    assert "https://github.com/ohmyzsh/ohmyzsh.git" in calls
    assert "https://github.com/zsh-users/zsh-autosuggestions.git" in calls
    assert "https://github.com/zsh-users/zsh-syntax-highlighting.git" in calls
    assert "zsh-autosuggestions" in (home / ".zshrc").read_text()
    assert (home / ".themes" / theme).resolve() == share / "themes" / theme

    (home / ".zshrc").write_text("# existing user configuration\n")
    log.write_text("")
    result = run()
    assert result.returncode == 0, result.stderr
    assert "git clone" not in log.read_text()
    assert (home / ".zshrc").read_text() == "# existing user configuration\n"

    log.write_text("")
    assert run(FAIL_PACMAN="1").returncode == 23
    assert "paru " not in log.read_text()

print("PASS: packages, Oh My Zsh setup, theme links, reruns, config preservation, failure handling")
