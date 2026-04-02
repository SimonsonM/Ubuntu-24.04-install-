#!/usr/bin/env bash
# =============================================================================
# Ubuntu 24.04 Desktop Setup — Mike Simonson
# Installs: Ollama, Claude Code, system hardening, network tools
# Run as a regular user with sudo privileges
# Usage: bash setup_desktop.sh [--skip-harden] [--skip-ollama] [--skip-network]
# =============================================================================

set -euo pipefail

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

log()  { echo -e "${GREEN}[✓]${RESET} $*"; }
info() { echo -e "${CYAN}[→]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
fail() { echo -e "${RED}[✗] ERROR: $*${RESET}"; exit 1; }
header() { echo -e "\n${BOLD}${CYAN}══ $* ══${RESET}\n"; }

# ── Flags ─────────────────────────────────────────────────────────────────────
SKIP_HARDEN=false
SKIP_OLLAMA=false
SKIP_NETWORK=false

for arg in "$@"; do
  case $arg in
    --skip-harden)  SKIP_HARDEN=true ;;
    --skip-ollama)  SKIP_OLLAMA=true ;;
    --skip-network) SKIP_NETWORK=true ;;
    *) warn "Unknown argument: $arg" ;;
  esac
done

# ── Sanity checks ─────────────────────────────────────────────────────────────
[[ $EUID -eq 0 ]] && fail "Do NOT run as root. Run as your regular user (sudo will be called as needed)."
command -v sudo &>/dev/null || fail "sudo is not available."

echo -e "\n${BOLD}Ubuntu 24.04 Desktop Setup${RESET}"
echo "=================================================="
echo -e "User:     ${BOLD}$(whoami)${RESET}"
echo -e "Home:     ${BOLD}$HOME${RESET}"
echo -e "Date:     ${BOLD}$(date)${RESET}"
echo "=================================================="
echo ""

# ── 1. System update ──────────────────────────────────────────────────────────
header "1 · System Update"
sudo apt-get update -y
sudo apt-get upgrade -y
sudo apt-get dist-upgrade -y
sudo apt-get autoremove -y
log "System updated"

# ── 2. Core dependencies ──────────────────────────────────────────────────────
header "2 · Core Dependencies"
sudo apt-get install -y \
  curl wget git unzip tar ca-certificates gnupg lsb-release \
  software-properties-common apt-transport-https \
  build-essential pkg-config \
  python3 python3-pip python3-venv \
  jq htop tmux vim neovim \
  ufw fail2ban auditd apparmor-utils \
  rkhunter chkrootkit lynis \
  libssl-dev libffi-dev
log "Core dependencies installed"

# ── 3. Node.js (LTS via NodeSource) ───────────────────────────────────────────
header "3 · Node.js (LTS)"
if ! command -v node &>/dev/null; then
  curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash -
  sudo apt-get install -y nodejs
  log "Node.js $(node --version) installed"
else
  log "Node.js already installed: $(node --version)"
fi

# ── 4. Claude Code ────────────────────────────────────────────────────────────
header "4 · Claude Code"
if ! command -v claude &>/dev/null; then
  sudo npm install -g @anthropic-ai/claude-code
  log "Claude Code installed: $(claude --version 2>/dev/null || echo 'installed')"
else
  log "Claude Code already installed"
  # Update to latest
  sudo npm update -g @anthropic-ai/claude-code
  log "Claude Code updated"
fi

# ── 5. Ollama ─────────────────────────────────────────────────────────────────
if [[ "$SKIP_OLLAMA" == "false" ]]; then
  header "5 · Ollama"
  if ! command -v ollama &>/dev/null; then
    curl -fsSL https://ollama.com/install.sh | sh
    log "Ollama installed"
  else
    log "Ollama already installed: $(ollama --version 2>/dev/null || echo 'present')"
  fi

  # Enable and start the Ollama service
  sudo systemctl enable ollama
  sudo systemctl start ollama
  log "Ollama service enabled and started"

  # Pull a default model (lightweight, good for tool-routing)
  info "Pulling qwen2.5:7b (default routing model — can change this)..."
  ollama pull qwen2.5:7b && log "qwen2.5:7b pulled" || warn "Model pull failed — run manually: ollama pull qwen2.5:7b"
else
  warn "Skipping Ollama (--skip-ollama)"
fi

# ── 6. Network & Security Tools ───────────────────────────────────────────────
if [[ "$SKIP_NETWORK" == "false" ]]; then
  header "6 · Network & Security Tools"
  sudo apt-get install -y \
    nmap masscan netcat-traditional \
    tcpdump wireshark tshark \
    traceroute mtr-tiny \
    arp-scan arpwatch \
    net-tools iproute2 \
    dnsutils bind9-dnsutils \
    whois \
    nikto dirb gobuster \
    hydra \
    sqlmap \
    netstat-nat \
    iftop nethogs bmon \
    aircrack-ng \
    sslscan sslyze \
    openvpn wireguard \
    proxychains4 \
    curl wget httpie

  # Add current user to wireshark group (capture without sudo)
  sudo usermod -aG wireshark "$USER"
  log "Network & security tools installed"
  log "Added $USER to wireshark group (logout/login to activate)"
else
  warn "Skipping network tools (--skip-network)"
fi

# ── 7. System Hardening ───────────────────────────────────────────────────────
if [[ "$SKIP_HARDEN" == "false" ]]; then
  header "7 · System Hardening"

  # UFW firewall
  info "Configuring UFW firewall..."
  sudo ufw --force reset
  sudo ufw default deny incoming
  sudo ufw default allow outgoing
  sudo ufw allow ssh
  sudo ufw --force enable
  log "UFW enabled (deny incoming, allow outgoing, SSH allowed)"

  # Fail2ban
  info "Configuring Fail2ban..."
  sudo systemctl enable fail2ban
  sudo systemctl start fail2ban
  # Create a local jail config
  sudo tee /etc/fail2ban/jail.local > /dev/null <<'EOF'
[DEFAULT]
bantime  = 3600
findtime = 600
maxretry = 5
backend  = systemd

[sshd]
enabled = true
port    = ssh
logpath = %(sshd_log)s
EOF
  sudo systemctl restart fail2ban
  log "Fail2ban configured and started"

  # Kernel / sysctl hardening
  info "Applying sysctl hardening..."
  sudo tee /etc/sysctl.d/99-hardening.conf > /dev/null <<'EOF'
# Network hardening
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.log_martians = 1

# Memory hardening
kernel.randomize_va_space = 2
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2

# Core dump restriction
fs.suid_dumpable = 0
EOF
  sudo sysctl --system > /dev/null
  log "Sysctl hardening applied"

  # Disable USB storage (optional — comment out if you use USB drives)
  info "Disabling USB storage kernel module..."
  echo "install usb-storage /bin/false" | sudo tee /etc/modprobe.d/disable-usb-storage.conf > /dev/null
  warn "USB storage disabled — to re-enable: sudo rm /etc/modprobe.d/disable-usb-storage.conf"

  # SSH hardening (if sshd is installed)
  if sudo systemctl is-active --quiet ssh 2>/dev/null || sudo systemctl is-active --quiet sshd 2>/dev/null; then
    info "Hardening SSH config..."
    sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
    sudo tee /etc/ssh/sshd_config.d/99-hardening.conf > /dev/null <<'EOF'
PermitRootLogin no
PasswordAuthentication yes
MaxAuthTries 3
LoginGraceTime 20
X11Forwarding no
AllowAgentForwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
EOF
    sudo systemctl restart sshd 2>/dev/null || sudo systemctl restart ssh 2>/dev/null || true
    log "SSH hardened"
  fi

  # Enable AppArmor
  info "Ensuring AppArmor is active..."
  sudo systemctl enable apparmor
  sudo systemctl start apparmor
  log "AppArmor active"

  # Enable auditd
  info "Enabling audit daemon..."
  sudo systemctl enable auditd
  sudo systemctl start auditd
  log "auditd active"

  # Automatic security updates
  info "Enabling unattended security upgrades..."
  sudo apt-get install -y unattended-upgrades
  sudo dpkg-reconfigure --priority=low unattended-upgrades <<< "yes" 2>/dev/null || true
  log "Unattended upgrades enabled"

  # Run rkhunter baseline
  info "Building rkhunter baseline (takes ~30s)..."
  sudo rkhunter --update --quiet || true
  sudo rkhunter --propupd --quiet
  log "rkhunter baseline set"

else
  warn "Skipping hardening (--skip-harden)"
fi

# ── 8. Dev extras (optional but useful) ──────────────────────────────────────
header "8 · Dev Extras"
sudo apt-get install -y \
  docker.io docker-compose \
  postgresql-client \
  sqlite3 \
  redis-tools \
  gh   # GitHub CLI

# Docker: add user to docker group
sudo usermod -aG docker "$USER"
sudo systemctl enable docker
sudo systemctl start docker
log "Docker installed — added $USER to docker group"
log "GitHub CLI installed"

# ── 9. Shell & dotfile niceties ───────────────────────────────────────────────
header "9 · Shell Setup"
# Install Oh My Bash (lightweight — comment out if you prefer bare bash)
if [[ ! -d "$HOME/.oh-my-bash" ]]; then
  bash -c "$(curl -fsSL https://raw.githubusercontent.com/ohmybash/oh-my-bash/master/tools/install.sh)" --unattended 2>/dev/null || warn "Oh My Bash install skipped"
fi

# Useful aliases appended to ~/.bashrc
cat >> "$HOME/.bashrc" <<'EOF'

# ── Setup-script additions ──────────────────────────────────────────────────
alias ll='ls -alF'
alias la='ls -A'
alias gs='git status'
alias gp='git pull'
alias dc='docker-compose'
alias ports='ss -tulpn'
alias mounts='mount | column -t'
alias myip='curl -s https://api.ipify.org && echo'
alias update='sudo apt update && sudo apt upgrade -y'
alias scan='nmap -sV -O'
EOF

log "Shell aliases added to ~/.bashrc"

# ── Summary ───────────────────────────────────────────────────────────────────
header "Setup Complete"

echo -e "${BOLD}What was installed:${RESET}"
echo -e "  ${GREEN}✓${RESET} System updated"
echo -e "  ${GREEN}✓${RESET} Node.js $(node --version) + npm"
echo -e "  ${GREEN}✓${RESET} Claude Code  (claude)"
[[ "$SKIP_OLLAMA"  == "false" ]] && echo -e "  ${GREEN}✓${RESET} Ollama + qwen2.5:7b"
[[ "$SKIP_NETWORK" == "false" ]] && echo -e "  ${GREEN}✓${RESET} Network/security tools (nmap, wireshark, nikto, hydra, etc.)"
[[ "$SKIP_HARDEN"  == "false" ]] && echo -e "  ${GREEN}✓${RESET} Hardening (UFW, fail2ban, sysctl, AppArmor, auditd, SSH)"
echo -e "  ${GREEN}✓${RESET} Docker, GitHub CLI, dev extras"
echo ""
echo -e "${YELLOW}⚠ IMPORTANT — requires logout/login to take effect:${RESET}"
echo -e "  • docker group membership  (run docker without sudo)"
echo -e "  • wireshark group membership  (capture without sudo)"
echo ""
echo -e "${CYAN}Next steps:${RESET}"
echo -e "  1. Log out and back in (group memberships)"
echo -e "  2. Run: claude  (then authenticate with your Anthropic account)"
echo -e "  3. Run: ollama list  (verify models)"
echo -e "  4. Run: sudo ufw status  (verify firewall rules)"
echo -e "  5. Pull more Ollama models as needed: ollama pull <model>"
echo ""
log "Done. Reboot recommended."
