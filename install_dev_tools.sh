#!/usr/bin/env bash
set -e

# Check if the script is run as root or if sudo is required
if [ "$EUID" -eq 0 ]; then
    SUDO=""
else
    SUDO="sudo"
fi

# Flag to avoid running apt-get update multiple times
APT_UPDATED=false
update_apt() {
    if [ "$APT_UPDATED" = false ]; then
        echo "Updating package lists..."
        $SUDO apt-get update -y
        APT_UPDATED=true
    fi
}

echo "=== Checking and installing dev tools ==="

# 1. Install Docker
if command -v docker &> /dev/null; then
    echo "[OK] Docker is already installed: $(docker --version)"
else
    echo "[*] Docker not found. Installing Docker from the official repository..."
    update_apt
    $SUDO apt-get install -y ca-certificates curl gnupg

    # Read OS information (ubuntu or debian)
    . /etc/os-release

    $SUDO install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "https://download.docker.com/linux/${ID}/gpg" | $SUDO gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    $SUDO chmod a+r /etc/apt/keyrings/docker.gpg

    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${ID} \
      ${VERSION_CODENAME} stable" | $SUDO tee /etc/apt/sources.list.d/docker.list > /dev/null

    $SUDO apt-get update -y
    $SUDO apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # Add the current user to the docker group (takes effect after re-login)
    if [ -n "$SUDO" ]; then
        $SUDO usermod -aG docker "$USER"
    fi
    echo "[OK] Docker successfully installed: $(docker --version)"
fi

# 2. Install Docker Compose
if docker compose version &> /dev/null || command -v docker-compose &> /dev/null; then
    echo "[OK] Docker Compose is already installed."
else
    echo "[*] Docker Compose not found. Installing..."
    update_apt
    # Try installing the modern plugin first, or fall back to the standalone docker-compose package
    if apt-cache show docker-compose-plugin &> /dev/null; then
        $SUDO apt-get install -y docker-compose-plugin
    else
        $SUDO apt-get install -y docker-compose
    fi
    echo "[OK] Docker Compose successfully installed."
fi

# 3. Install Python (>= 3.9) and pip
NEED_PYTHON=false
if command -v python3 &> /dev/null; then
    if python3 -c 'import sys; exit(0 if sys.version_info >= (3, 9) else 1)'; then
        echo "[OK] $(python3 --version) is already installed (meets >= 3.9 requirement)."
    else
        echo "[!] Found $(python3 --version), but version 3.9 or newer is required."
        NEED_PYTHON=true
    fi
else
    echo "[*] Python 3 not found."
    NEED_PYTHON=true
fi

if [ "$NEED_PYTHON" = true ]; then
    echo "[*] Installing Python 3..."
    update_apt
    $SUDO apt-get install -y python3 python3-pip
    # Verify the version again after installation
    if ! python3 -c 'import sys; exit(0 if sys.version_info >= (3, 9) else 1)'; then
        echo "[!] Error: the system repository installed a Python version older than 3.9."
        exit 1
    fi
    echo "[OK] Installed $(python3 --version)."
fi

# Separate check for pip (Ubuntu often comes with python3 preinstalled, but without pip)
if python3 -m pip --version &> /dev/null; then
    echo "[OK] pip is already installed: $(python3 -m pip --version)"
else
    echo "[*] pip not found. Installing python3-pip..."
    update_apt
    $SUDO apt-get install -y python3-pip
    echo "[OK] pip successfully installed."
fi

# 4. Install Django via pip
if python3 -m django --version &> /dev/null; then
    echo "[OK] Django is already installed (version $(python3 -m django --version))."
else
    echo "[*] Installing Django via pip..."
    # Ubuntu 24.04 / Debian 12 enforces PEP 668, so check if --break-system-packages flag is supported
    if python3 -m pip install --help | grep -q -- "--break-system-packages"; then
        python3 -m pip install --break-system-packages django
    else
        python3 -m pip install django
    fi
    echo "[OK] Django successfully installed (version $(python3 -m django --version))."
fi

echo "=== All tools are ready to use! ==="