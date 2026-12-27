# GS308Ev4 Exporter

Allows you to scrape a NETGEAR GS308Ev4 switch for Prometheus<br><br>
<b>Note: This has only been tested on the NETGEAR GS308Ev4 with firmware version V1.0.1.13</b>

# Install

The installer below creates a .venv, adds `exporter.py` to systemctl, and makes it auto start:

```bash
# pull the repo
git clone https://github.com/olmac116/GS308Ev4-exporter
cd GS308Ev4-exporter
# add .env
cp .env.example .env
nano .env
chmod +x install.sh
# read the installer before running!
less install.sh
# run the installer
./install.sh
```

## Prometheus File

Add this to your Prometheus scrape file:

```yaml
- job_name: "netgear-switch"
  static_configs:
      - targets:
            - "[EXPORTER IP/localhost]:[EXPORTER IP (inside .env)]"
```
