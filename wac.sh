#!/bin/bash

cd "$(dirname "$0")" || exit 1

# Tools installed by earlier layers (nix, nix-darwin, Homebrew) must be usable in the same
# run, even from a shell opened before they existed.
if [[ "$OSTYPE" == "darwin"* ]]; then
  export PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/opt/homebrew/bin:$PATH"
fi

function is_wsl() {
  [[ -f /proc/sys/kernel/osrelease ]] && grep -qi microsoft /proc/sys/kernel/osrelease
}

function fail() {
  echo "❌ $1 layer failed, stopping." >&2
  exit 1
}

function main_apply() {
  if [ "$dry" = false ]; then
    echo "🦎 Applying dotfiles:"
  else
    echo "🦎 Applying dotfiles (dry):"
  fi

  # Stop at the first failing layer: later layers depend on earlier ones
  # (ansible installs nix + brew, nix installs chezmoi).
  if [ "$ansible" = true ]; then
    apply_ansible || fail "Ansible"
  fi
  if [ "$nix" = true ]; then
    apply_nix || fail "Nix"
  fi
  if [ "$chezmoi" = true ]; then
    apply_chezmoi || fail "Chezmoi"
  fi
}

function main_update() {
  echo "🦎 Updating dotfiles:"

  if [ "$nix" = true ]; then
    update_nix
    apply_nix
  fi
  if [[ "$OSTYPE" == "darwin"* ]]; then
    echo "→ 🍺 Upgrading Homebrew packages..."
    brew update && brew upgrade
  fi
}

function main_bootstrap() {
  echo "🚀 Bootstrapping..."

  echo "→ 📥 Installing dependencies..."
  if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    sudo apt update
    sudo apt install software-properties-common
    sudo add-apt-repository --yes --update ppa:ansible/ansible
    sudo apt install ansible
  elif [[ "$OSTYPE" == "darwin"* ]]; then
    python3 -m ensurepip
    pip3 install --user ansible
    # Temporary: once applied, Homebrew's ansible takes over and chezmoi replaces ~/.zshrc.
    local ansible_bin
    ansible_bin="$(python3 -m site --user-base)/bin"
    local path_line="export PATH=\"\$PATH:$ansible_bin\""
    grep -qxF "$path_line" ~/.zshrc 2>/dev/null || echo "$path_line" >>~/.zshrc
  fi

  echo "🦎 Ready to apply WAC!"
  echo "→ Open a new shell (or run: exec zsh), then run: ./wac.sh apply"
}

function apply_ansible() {
  echo "→ 🏗️  Applying Ansible..."
  local limit=()
  if ! is_wsl; then
    limit=(--limit localhost)
  fi
  if [ -n "$tags" ]; then
    echo "only for tags: $tags"
    if [ "$dry" = true ]; then
      ansible-playbook main.yml -K "${limit[@]}" --tags """$tags""" --check --diff
    else
      ansible-playbook main.yml -K "${limit[@]}" --tags """$tags"""
    fi
  else
    if [ "$dry" = true ]; then
      ansible-playbook main.yml -K "${limit[@]}" --check --diff
    else
      ansible-playbook main.yml -K "${limit[@]}"
    fi
  fi
}

function apply_nix() {
  echo "→ 📦 Applying Nix..."

  if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    if [ "$dry" = true ]; then
      home-manager switch --impure --flake ~/.dotfiles/nix/Linux --dry-run
    else
      home-manager switch --impure --flake ~/.dotfiles/nix/Linux
    fi
  elif [[ "$OSTYPE" == "darwin"* ]]; then
    # nix-darwin's `system activation` step requires root
    if [ "$dry" = true ]; then
      darwin-rebuild switch --impure --flake ~/.dotfiles/nix/Darwin#wac --dry-run
    else
      sudo "$(command -v darwin-rebuild)" switch --impure --flake ~/.dotfiles/nix/Darwin#wac
    fi
  fi
}

function update_nix() {
  echo "→ 📦 Updating Nix flakes..."

  if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    nix flake update --flake ~/.dotfiles/nix/Linux
  elif [[ "$OSTYPE" == "darwin"* ]]; then
    nix flake update --flake ~/.dotfiles/nix/Darwin
  fi
}

function apply_chezmoi() {
  echo "→ 🗃️  Applying Chezmoi..."
  chezmoi apply || return 1

  if ! is_wsl; then
    return
  fi

  echo "→ 🪟  Syncing Windows dotfiles..."
  if [ "$dry" = true ]; then
    ansible-playbook main.yml --tags chezmoi-windows --check --diff
  else
    ansible-playbook main.yml --tags chezmoi-windows
  fi
}

# Command
cmd=""
case "$1" in
apply)
  cmd="apply"
  shift 1
  ;;
update)
  cmd="update"
  shift 1
  ;;
bootstrap)
  cmd="bootstrap"
  shift 1
  ;;
*)
  echo "Invalid command: ${1:-}"
  exit 1
  ;;
esac

# Options
ansible=false
nix=false
chezmoi=false
tags=""
dry=false
while [[ $# -gt 0 ]]; do
  case "$1" in
  ansible)
    ansible=true
    shift 1
    ;;
  nix)
    nix=true
    shift 1
    ;;
  chezmoi)
    chezmoi=true
    shift 1
    ;;
  -t | --tags)
    tags="$2"
    shift 2
    ;;
  -d | --dry)
    dry=true
    shift 1
    ;;
  *)
    echo "Invalid option: ${1:-}"
    exit 1
    ;;
  esac
done

if [ "$ansible" = false ] && [ "$nix" = false ] && [ "$chezmoi" = false ]; then
  ansible=true
  nix=true
  chezmoi=true
fi
if [ -n "$tags" ] && [ "$ansible" = false ]; then
  echo "tags unused when not applying ansible"
fi

case "$cmd" in
apply)
  main_apply
  ;;
update)
  main_update
  ;;
bootstrap)
  main_bootstrap
  ;;
esac
