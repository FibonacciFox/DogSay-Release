# DogSay — Self-Hosted Release

Self-hosted voice, screen-sharing, and text messenger with automatic HTTPS (Caddy), LiveKit SFU voice/60 FPS streaming, and an embedded web admin panel.

## Download Desktop Client (Windows)

Download the latest Windows installer (`DogSay-Setup-win-x64.exe`, registers `dogsay://` invite links) or portable archive (`DogSay-win-x64.zip`) from [**Releases**](https://github.com/FibonacciFox/DogSay-Release/releases/latest).

## Install Server on a Linux VPS (1 command)

Requirements: Ubuntu / Debian VPS (1+ vCPU, 1+ GB RAM) with ports `80/tcp`, `443/tcp`, `443/udp`, `3478/udp`, and `7882/udp` open.

```bash
curl -fsSL https://raw.githubusercontent.com/FibonacciFox/DogSay-Release/main/install.sh | sudo bash
```

1. Enter your domain name (or press **Enter** to use an automatic `<ip>.sslip.io` domain with free Let's Encrypt HTTPS).
2. Copy the 6-digit `setup.token` printed at the end of installation.
3. Open `https://<your-domain>/setup` in a browser to complete the 5-step setup wizard.

## Update Server

```bash
sudo /opt/dogsay/update.sh
```
