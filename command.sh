#!/bin/bash
# ==========================================================
# Wazuh-VT-ThreatCheck — Full Command Reference
# Integrated Framework for Automated Threat Intelligence
# & Incident Response (Wazuh v4.14.0 on Kali Linux 2026.2)
# ==========================================================
# NOTE: This script documents ALL commands used in the project,
# in order. Review each section before running — some steps
# require manual edits (API keys, dashboard UI steps) and are
# marked accordingly. Do not blindly execute end-to-end.
# ==========================================================


# ----------------------------------------------------------
# 1. SYSTEM UPDATE
# ----------------------------------------------------------
sudo apt update && sudo apt upgrade -y


# ----------------------------------------------------------
# 2. DOCKER ENGINE INSTALLATION (Kali Linux)
# Kali is Debian-based — must use Debian "bookworm" repo,
# NOT the standard Ubuntu Docker repo.
# ----------------------------------------------------------

# Step 1: Install prerequisites
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg libxml2-utils
sudo install -m 0755 -d /etc/apt/keyrings

# Step 2: Add Docker GPG key
curl -fsSL https://download.docker.com/linux/debian/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Step 3: Add Docker repository (pinned to Debian bookworm)
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/debian bookworm stable" | \
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Step 4: Install Docker
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Step 5: Start and enable Docker
sudo systemctl enable --now docker
sudo docker version

# Step 6: Fix DNS for Docker containers
sudo nano /etc/docker/daemon.json
# --- Add the following content inside the file, then save & exit ---
# {
#   "dns": ["8.8.8.8", "8.8.4.4"]
# }
sudo systemctl restart docker


# ----------------------------------------------------------
# 3. GIT INSTALLATION & WAZUH REPOSITORY CLONE
# ----------------------------------------------------------
sudo apt-get install -y git
git clone https://github.com/wazuh/wazuh-docker.git -b v4.14.0
cd wazuh-docker/single-node/


# ----------------------------------------------------------
# 4. SSL CERTIFICATE GENERATION
# Wazuh uses mutual TLS between components — certs must be
# generated before starting the stack.
# ----------------------------------------------------------
sudo docker compose -f generate-indexer-certs.yml run --rm generator
sudo ls config/wazuh_indexer_ssl_certs/
# Expected output: admin.pem, admin-key.pem, root-ca.pem,
# wazuh.manager.pem, wazuh.indexer.pem, wazuh.dashboard.pem
# + corresponding key files


# ----------------------------------------------------------
# 5. DEPLOY THE WAZUH STACK
# ----------------------------------------------------------
sudo docker compose up -d
sudo docker ps
# Confirm 3 containers show STATUS 'Up':
#   single-node-wazuh.manager-1
#   single-node-wazuh.indexer-1
#   single-node-wazuh.dashboard-1

# Access dashboard: https://localhost
# Default login -> Username: admin | Password: SecretPassword
# ⚠️ CHANGE THIS IMMEDIATELY: Dashboard -> Security -> Internal Users -> admin


# ----------------------------------------------------------
# 6. WAZUH AGENT DEPLOYMENT (Linux host: jupiter)
# ----------------------------------------------------------
# --- Manual UI steps (Wazuh Dashboard) ---
# 1. Click "Deploy new agent" on the Overview page
# 2. Select OS: Linux | Package: DEB amd64
# 3. Set server address: 127.0.0.1
# 4. Set agent name: jupiter
# 5. Copy the generated install command (example format below)
#    and run it on the agent host:

wget https://packages.wazuh.com/4.x/apt/pool/main/w/wazuh-agent/wazuh-agent_4.14.0-1_amd64.deb
sudo WAZUH_MANAGER='127.0.0.1' dpkg -i ./wazuh-agent_4.14.0-1_amd64.deb

# 6. Enable and start the agent
sudo systemctl daemon-reload
sudo systemctl enable wazuh-agent
sudo systemctl start wazuh-agent
sudo systemctl status wazuh-agent

# Verify in Dashboard -> Endpoints:
# ID: 001 | Name: jupiter | OS: Kali GNU/Linux 2026.2 | Status: Active (green)


# ----------------------------------------------------------
# 7. FILE INTEGRITY MONITORING (FIM) SETUP
# Edit on AGENT host: /var/ossec/etc/ossec.conf
# ----------------------------------------------------------
# --- Add inside <syscheck> block (manual edit) ---
# <syscheck>
#   <frequency>300</frequency>
#   <scan_on_start>yes</scan_on_start>
#   <directories check_all="yes">/etc</directories>
#   <directories check_all="yes">/root</directories>
#   <directories check_all="yes">/usr/bin</directories>
#   <ignore>/etc/mtab</ignore>
#   <ignore>/etc/hosts.deny</ignore>
# </syscheck>

# Restart agent after config change
sudo systemctl restart wazuh-agent

# Test FIM detection — create a test file in a monitored directory
echo "X5O!P%@AP[4\PZX54(P^)7CC)7}\$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!\$H+H*" | sudo tee /root/eicar.com.txt

# Check FIM logs (troubleshooting)
sudo tail -f /var/ossec/logs/ossec.log | grep -i "syscheck\|fim"

# Alerts visible in: Dashboard -> File Integrity Monitoring -> Events


# ----------------------------------------------------------
# 8. VIRUSTOTAL INTEGRATION SETUP
# Edit on MANAGER container: /var/ossec/etc/ossec.conf
# ----------------------------------------------------------

# Step 1: Access the manager container shell
sudo docker exec -it single-node-wazuh.manager-1 /bin/bash

# Step 2: Add integration block to ossec.conf
# ⚠️ Replace YOUR_VT_API_KEY with your actual VirusTotal API key
sed -i 's|</ossec_config>|<localfile>\n  <log_format>syslog</log_format>\n  <location>/var/ossec/logs/active-responses.log</location>\n</localfile>\n\n<integration>\n  <name>virustotal</name>\n  <api_key>YOUR_VT_API_KEY</api_key>\n  <group>syscheck</group>\n  <alert_format>json</alert_format>\n</integration>\n\n</ossec_config>|' /var/ossec/etc/ossec.conf

# Step 3: Restart the manager
/var/ossec/bin/wazuh-control restart

# Expected: Rule ID 87105 (Level 12) alerts when FIM detects EICAR file
# Alerts visible in: Dashboard -> Threat Hunting -> Events (rule.id: 87105)


# ----------------------------------------------------------
# 9. ALIENVAULT OTX INTEGRATION SETUP
# Custom Python script inside MANAGER container
# ----------------------------------------------------------

# Step 1: Create the custom integration script
cd /var/ossec/integrations/
cat > custom-alienvault.py << 'EOF'
#!/usr/bin/env python3
import sys, json, urllib.request

OTX_API_KEY = "YOUR_OTX_API_KEY"
OTX_URL = "https://otx.alienvault.com/api/v1/indicators/IPv4/{}/general"

def check_otx(ip):
    req = urllib.request.Request(OTX_URL.format(ip),
          headers={"X-OTX-API-KEY": OTX_API_KEY})
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read().decode())
    except Exception as e:
        print(f"Error: {e}")
        return None

def main():
    alert = json.load(open(sys.argv[1])) if len(sys.argv) > 1 else json.load(sys.stdin)
    ip = alert.get("data", {}).get("srcip")
    if not ip:
        print("No IP found")
        return
    d = check_otx(ip)
    if not d:
        return
    pulses = d.get("pulse_info", {}).get("count", 0)
    print(f"OTX Check for {ip}: Pulses={pulses}, Country={d.get('country_name', '?')}")
    print(f"OTX Alert: found in {pulses} pulses" if pulses > 0 else "OTX Clean: not found")

if __name__ == "__main__":
    main()
EOF

# Step 2: Set permissions
chmod 750 custom-alienvault.py
chown root:wazuh custom-alienvault.py

# Step 3: Add integration block to ossec.conf
sed -i 's|</ossec_config>|<integration>\n  <name>custom-alienvault</name>\n  <hook_url></hook_url>\n  <level>3</level>\n  <alert_format>json</alert_format>\n</integration>\n\n</ossec_config>|' /var/ossec/etc/ossec.conf

# Step 4: Restart the manager
/var/ossec/bin/wazuh-control restart


# ----------------------------------------------------------
# 10. MITRE ATT&CK INTEGRATION
# Built into Wazuh — verify/enable in manager config
# ----------------------------------------------------------

# Check if MITRE module is already enabled
grep -A3 'mitre' /var/ossec/etc/ossec.conf

# If not present, add it
sed -i 's|</ossec_config>|<mitre>\n  <enabled>yes</enabled>\n</mitre>\n\n</ossec_config>|' /var/ossec/etc/ossec.conf
/var/ossec/bin/wazuh-control restart

# Generate MITRE-tagged alerts (run on AGENT host for testing)
whoami && id && cat /etc/passwd && netstat -an && ps aux

# Alerts visible in: Dashboard -> MITRE ATT&CK -> Overview
# Tactics observed: Defense Evasion, Privilege Escalation, Initial Access, Persistence


# ----------------------------------------------------------
# 11. ACTIVE RESPONSE SETUP
# Auto-executes firewall-drop when VirusTotal Rule 87105 fires
# ----------------------------------------------------------
sed -i 's|</ossec_config>|<active-response>\n  <command>firewall-drop</command>\n  <location>local</location>\n  <rules_id>87105</rules_id>\n  <timeout>600</timeout>\n</active-response>\n\n</ossec_config>|' /var/ossec/etc/ossec.conf
/var/ossec/bin/wazuh-control restart

# Verify Active Response logs after EICAR trigger
tail -f /var/ossec/logs/active-responses.log


# ----------------------------------------------------------
# 12. VALIDATION / TESTING SUMMARY
# ----------------------------------------------------------
# a) EICAR test file    -> triggers VirusTotal + Active Response
# b) File system changes -> triggers FIM alerts (within ~5 min)
# c) Malicious IP lookup -> triggers AlienVault OTX enrichment
# d) whoami/id/netstat/ps -> triggers MITRE ATT&CK tagging

echo "Wazuh-VT-ThreatCheck setup and validation complete."
