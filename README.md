# ubuntu-desktop-setup

A single-script fresh install configurator for **Ubuntu 24.04 LTS** — installs AI tooling, network/security tools, and hardens the system in one pass.

Built for developers, security practitioners, and AI/ML workloads.

---

## What It Does

| Section | Details |
|---|---|
| System Update | Full apt upgrade before anything else |
| Core Dependencies | build-essential, Python 3, git, curl, tmux, vim, and more |
| Node.js LTS | Installed via NodeSource |
| Claude Code | Anthropic's CLI coding agent (`claude`) |
| Ollama | Local LLM runtime — runs as a systemd service, pulls `qwen2.5:7b` by default |
| Network & Security Tools | nmap, wireshark, tcpdump, nikto, gobuster, hydra, sqlmap, aircrack-ng, sslscan, wireguard, proxychains, and more |
| System Hardening | UFW, fail2ban, sysctl kernel hardening, AppArmor, auditd, SSH lockdown, unattended security upgrades, rkhunter baseline |
| Dev Extras | Docker, docker-compose, GitHub CLI, SQLite, PostgreSQL client |
| Shell Setup | Oh My Bash + useful aliases |

---

## Requirements

- Ubuntu 24.04 LTS (fresh install recommended)
- A regular user account with `sudo` privileges
- Internet connection

> Do **not** run as root. The script calls `sudo` internally where needed.

---

## Usage

### Basic

```bash
chmod +x setup_desktop.sh
bash setup_desktop.sh
```

### With logging

```bash
bash setup_desktop.sh | tee setup_log.txt
```

### Skip sections

```bash
bash setup_desktop.sh --skip-ollama     # Skip Ollama install
bash setup_desktop.sh --skip-harden     # Skip system hardening
bash setup_desktop.sh --skip-network    # Skip network/security tools
```

Flags can be combined:

```bash
bash setup_desktop.sh --skip-ollama --skip-network
```

---

## After Running

1. **Log out and back in** (or reboot) — required for Docker and Wireshark group memberships to take effect
2. **Authenticate Claude Code** — run `claude` and follow the login prompt
3. **Verify Ollama** — run `ollama list` to confirm models
4. **Check firewall** — run `sudo ufw status`
5. **Pull additional models** — `ollama pull <model>` (e.g. `llama3`, `mistral`, `phi3`)

---

## Hardening Notes

### Firewall (UFW)
- Default: **deny incoming**, allow outgoing
- SSH (port 22) is explicitly allowed

### Fail2ban
- SSH brute-force protection enabled
- Ban threshold: 5 failed attempts within 10 minutes → 1 hour ban

### Sysctl
- Reverse path filtering, SYN cookies, ICMP broadcast ignore
- ASLR enabled (`randomize_va_space = 2`)
- Kernel pointer and dmesg restrictions

### USB Storage
USB storage is **disabled by default** as part of hardening.
To re-enable:
```bash
sudo rm /etc/modprobe.d/disable-usb-storage.conf
```

### SSH
Root login disabled, max auth tries set to 3, X11 forwarding off. Config written to `/etc/ssh/sshd_config.d/99-hardening.conf` — your original config is backed up as `sshd_config.bak`.

---

## Installed Network Tools

| Tool | Purpose |
|---|---|
| `nmap` / `masscan` | Port and network scanning |
| `wireshark` / `tshark` / `tcpdump` | Packet capture and analysis |
| `nikto` | Web server vulnerability scanner |
| `gobuster` | Directory/DNS brute-force |
| `hydra` | Network login brute-force |
| `sqlmap` | SQL injection testing |
| `sslscan` / `sslyze` | TLS/SSL analysis |
| `aircrack-ng` | Wireless security auditing |
| `arp-scan` / `arpwatch` | ARP network discovery |
| `mtr` / `traceroute` | Network path diagnostics |
| `proxychains4` | Route traffic through proxies |
| `wireguard` / `openvpn` | VPN support |

---

## Shell Aliases Added

```bash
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
```

---

## Tested On

- Ubuntu 24.04 LTS (Noble Numbat) — desktop and server

---

## License

MIT — see [LICENSE](LICENSE)

---

## Author

**Mike Simonson**  
[linkedin.com/in/simonsonmba](https://linkedin.com/in/simonsonmba) · [github.com/SimonsonM](https://github.com/SimonsonM)
