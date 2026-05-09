#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="install.log"

log() {
  echo "[$(date '+%F %T')] $*" | tee -a "$LOG_FILE"
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

version_ge() {
  # Returns true if $1 >= $2.
  python3 - "$1" "$2" <<'PY'
import sys
from packaging.version import Version
current = Version(sys.argv[1])
required = Version(sys.argv[2])
sys.exit(0 if current >= required else 1)
PY
}

require_sudo() {
  if [[ "${EUID}" -ne 0 ]]; then
    SUDO="sudo"
  else
    SUDO=""
  fi
}

install_system_package() {
  local package="$1"
  if dpkg -s "$package" >/dev/null 2>&1; then
    log "Package already installed: $package"
  else
    log "Installing package: $package"
    $SUDO apt-get install -y "$package"
  fi
}

install_python_package() {
  local import_name="$1"
  local pip_name="$2"

  if python3 -c "import ${import_name}" >/dev/null 2>&1; then
    log "Python package already installed: ${pip_name}"
  else
    log "Installing Python package: ${pip_name}"
    python3 -m pip install --user --upgrade "$pip_name"
  fi
}

install_docker() {
  if command_exists docker; then
    log "Docker already installed: $(docker --version)"
    return
  fi

  log "Installing Docker..."
  $SUDO apt-get update
  install_system_package ca-certificates
  install_system_package curl
  install_system_package gnupg

  $SUDO install -m 0755 -d /etc/apt/keyrings

  if [[ ! -f /etc/apt/keyrings/docker.gpg ]]; then
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
      | $SUDO gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    $SUDO chmod a+r /etc/apt/keyrings/docker.gpg
  else
    log "Docker GPG key already exists"
  fi

  if [[ ! -f /etc/apt/sources.list.d/docker.list ]]; then
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
      | $SUDO tee /etc/apt/sources.list.d/docker.list >/dev/null
  else
    log "Docker apt repository already exists"
  fi

  $SUDO apt-get update
  $SUDO apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

  log "Docker installed: $(docker --version)"
}

install_docker_compose() {
  if docker compose version >/dev/null 2>&1; then
    log "Docker Compose plugin already installed: $(docker compose version)"
    return
  fi

  log "Installing Docker Compose plugin..."
  $SUDO apt-get update
  $SUDO apt-get install -y docker-compose-plugin
  log "Docker Compose installed: $(docker compose version)"
}

install_python() {
  if command_exists python3; then
    PY_VERSION="$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:3])))')"
    log "Detected Python version: $PY_VERSION"

    if python3 - <<'PY'
import sys
sys.exit(0 if sys.version_info >= (3, 9) else 1)
PY
    then
      log "Python >= 3.9 is already installed"
      return
    fi

    log "Python version is older than 3.9. Trying to install python3.9 via apt..."
  else
    log "Python is not installed. Installing python3..."
  fi

  $SUDO apt-get update
  install_system_package python3
  install_system_package python3-pip
  install_system_package python3-venv

  PY_VERSION="$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:3])))')"
  log "Python after installation: $PY_VERSION"

  if ! python3 - <<'PY'
import sys
sys.exit(0 if sys.version_info >= (3, 9) else 1)
PY
  then
    log "ERROR: Python >= 3.9 is required. Please install Python 3.9+ manually or with pyenv."
    exit 1
  fi
}

install_pip() {
  if command_exists pip3 || python3 -m pip --version >/dev/null 2>&1; then
    log "pip already installed: $(python3 -m pip --version)"
  else
    log "Installing pip..."
    $SUDO apt-get update
    install_system_package python3-pip
  fi

  log "Upgrading user pip tooling..."
  python3 -m pip install --user --upgrade pip setuptools wheel packaging
}

main() {
  : > "$LOG_FILE"
  require_sudo

  log "Starting development tools installation"

  if ! command_exists apt-get; then
    log "ERROR: This script is designed for Ubuntu/Debian systems with apt."
    exit 1
  fi

  $SUDO apt-get update

  install_python
  install_pip
  install_docker
  install_docker_compose

  install_python_package django Django
  install_python_package torch torch
  install_python_package torchvision torchvision
  install_python_package PIL pillow

  log "Final versions:"
  log "Python: $(python3 --version)"
  log "pip: $(python3 -m pip --version)"
  log "Docker: $(docker --version 2>/dev/null || echo 'not available')"
  log "Docker Compose: $(docker compose version 2>/dev/null || echo 'not available')"
  log "Django: $(python3 -c 'import django; print(django.get_version())' 2>/dev/null || echo 'not available')"
  log "torch: $(python3 -c 'import torch; print(torch.__version__)' 2>/dev/null || echo 'not available')"
  log "torchvision: $(python3 -c 'import torchvision; print(torchvision.__version__)' 2>/dev/null || echo 'not available')"
  log "pillow: $(python3 -c 'import PIL; print(PIL.__version__)' 2>/dev/null || echo 'not available')"

  log "Installation finished successfully"
}

main "$@"
