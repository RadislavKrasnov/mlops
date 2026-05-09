#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="install.log"
VENV_DIR=".venv"
TMP_DIR="$HOME/tmp"

mkdir -p "$TMP_DIR"
export TMPDIR="$TMP_DIR"

log() {
  echo "[$(date '+%F %T')] $*" | tee -a "$LOG_FILE"
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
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
    else
      log "ERROR: Python >= 3.9 is required."
      exit 1
    fi
  else
    log "Python is not installed. Installing python3..."
    install_system_package python3
  fi

  install_system_package python3-pip
  install_system_package python3-venv
  install_system_package python3-full
}

create_virtualenv() {
  if [[ -d "$VENV_DIR" ]]; then
    log "Virtual environment already exists: $VENV_DIR"
  else
    log "Creating virtual environment: $VENV_DIR"
    python3 -m venv "$VENV_DIR"
  fi

  # shellcheck disable=SC1091
  source "$VENV_DIR/bin/activate"

  log "Using Python from: $(which python)"
  log "Using pip from: $(which pip)"
  log "Using TMPDIR: $TMPDIR"

  log "Upgrading pip tooling inside virtual environment..."
  python -m pip install --no-cache-dir --upgrade pip setuptools wheel packaging
}

install_python_package() {
  local import_name="$1"
  local pip_name="$2"

  if python -c "import ${import_name}" >/dev/null 2>&1; then
    log "Python package already installed in venv: ${pip_name}"
  else
    log "Installing Python package in venv: ${pip_name}"
    TMPDIR="$TMP_DIR" python -m pip install --no-cache-dir --upgrade "$pip_name"
  fi
}

install_docker() {
  if command_exists docker; then
    log "Docker already installed: $(docker --version)"
    return
  fi

  log "Installing Docker..."

  install_system_package ca-certificates
  install_system_package curl
  install_system_package gnupg

  $SUDO install -m 0755 -d /etc/apt/keyrings

  if [[ ! -f /etc/apt/keyrings/docker.gpg ]]; then
    log "Adding Docker GPG key..."
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
      | $SUDO gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    $SUDO chmod a+r /etc/apt/keyrings/docker.gpg
  else
    log "Docker GPG key already exists"
  fi

  if [[ ! -f /etc/apt/sources.list.d/docker.list ]]; then
    log "Adding Docker apt repository..."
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

  if groups "$USER" | grep -q '\bdocker\b'; then
    log "User $USER is already in docker group"
  else
    log "Adding user $USER to docker group"
    $SUDO usermod -aG docker "$USER"
    log "IMPORTANT: run 'newgrp docker' or reconnect via SSH before using docker without sudo"
  fi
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

print_versions() {
  log "Final versions:"
  log "Python: $(python --version)"
  log "pip: $(python -m pip --version)"
  log "Docker: $(docker --version 2>/dev/null || echo 'not available')"
  log "Docker Compose: $(docker compose version 2>/dev/null || echo 'not available')"
  log "Django: $(python -c 'import django; print(django.get_version())' 2>/dev/null || echo 'not available')"
  log "torch: $(python -c 'import torch; print(torch.__version__)' 2>/dev/null || echo 'not available')"
  log "torchvision: $(python -c 'import torchvision; print(torchvision.__version__)' 2>/dev/null || echo 'not available')"
  log "pillow: $(python -c 'import PIL; print(PIL.__version__)' 2>/dev/null || echo 'not available')"
}

main() {
  : > "$LOG_FILE"
  require_sudo

  log "Starting development tools installation"
  log "Temporary directory: $TMPDIR"

  if ! command_exists apt-get; then
    log "ERROR: This script is designed for Ubuntu/Debian systems with apt."
    exit 1
  fi

  $SUDO apt-get update

  install_python
  create_virtualenv

  install_docker
  install_docker_compose

  install_python_package django Django
  install_python_package torch torch
  install_python_package torchvision torchvision
  install_python_package PIL pillow

  print_versions

  log "Installation finished successfully"
  log "To activate Python environment later, run:"
  log "source $VENV_DIR/bin/activate"
}

main "$@"
