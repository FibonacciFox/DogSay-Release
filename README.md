# DogSay — Self-Hosted Release

Self-hosted voice, screen-sharing, and text messenger with automatic HTTPS (Caddy), LiveKit SFU voice/60 FPS streaming, and an embedded web admin panel.

## Download Clients

Grab the latest release from [**Releases**](https://github.com/FibonacciFox/DogSay-Release/releases/latest):

- **Windows (x64):** `DogSay-Setup-win-x64-*.exe` (installer with `dogsay://` invite links) or `DogSay-win-x64-*.zip` (portable).
- **macOS (Apple Silicon & Intel):** `DogSay-macos-arm64-*.zip` (M1–M4) or `DogSay-macos-x64-*.zip` (Intel). Unzip `DogSay.app` into `/Applications`. Because test builds are not notarized with an Apple Developer certificate, run this once before the first launch:
  ```bash
  xattr -cr /Applications/DogSay.app && codesign --force --deep --sign - /Applications/DogSay.app
  ```
- **Linux (x64):** `DogSay-linux-x64-*.tar.gz` — extract and run `./DogSay.Desktop`.
- **Android (arm64-v8a):** `DogSay-android-arm64-*.apk`.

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
