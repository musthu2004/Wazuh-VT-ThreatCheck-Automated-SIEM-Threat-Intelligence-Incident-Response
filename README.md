# Wazuh-VT-ThreatCheck-Automated-SIEM-Threat-Intelligence-Incident-Response

An integrated open-source SIEM framework combining Wazuh, VirusTotal, AlienVault OTX, and MITRE ATT&amp;CK to deliver automated threat detection, enrichment, and real-time incident response. Deployed via Docker on Kali Linux and validated using EICAR test files and FIM-triggered alerts.

📖 Overview

Modern cybersecurity threats are increasingly sophisticated, automated, and global in scope. Traditional reactive security approaches are no longer sufficient. Wazuh-VT-ThreatCheck addresses this by deploying Wazuh as a core SIEM platform and enriching it with multiple external threat intelligence and automation layers — creating a system capable of detecting threats ranging from malicious files and file-system tampering to suspicious network connections and known attacker techniques.

Key Components                                   Component	Purpose

Wazuh Manager / Indexer / Dashboard	Core         SIEM stack for log analysis, correlation, and visualization
VirusTotal Integration	                         Automatic file-hash analysis against 70+ antivirus engines
AlienVault OTX Integration	                     Real-time IP reputation checks via a custom Python script
MITRE ATT&CK Mapping	                           Tags alerts with adversarial tactics & techniques
File Integrity Monitoring (FIM)	                 Detects unauthorized file/directory changes
Active Response	                                 Automated firewall-based threat containment

🎯 Objectives

Deploy a fully functional Wazuh SIEM environment (v4.14.0) using Docker on Kali Linux
Install and configure a Wazuh Agent (jupiter) with secure manager communication
Integrate VirusTotal for automated malware detection on monitored endpoints
Integrate AlienVault OTX for real-time IP reputation checks
Enable MITRE ATT&CK mapping for contextual alert analysis
Configure FIM on critical Linux directories
Configure Active Response to auto-execute firewall-drop on confirmed threats
Validate all integrations via controlled simulated attacks (EICAR test file, file modifications)


🏗️ Architecture
                ┌─────────────────────────┐
                │   Wazuh Dashboard (UI)  │
                └────────────┬────────────┘
                             │
                ┌────────────▼────────────┐
                │   Wazuh Indexer (OS)    │
                └────────────┬────────────┘
                             │
                ┌────────────▼────────────┐
                │      Wazuh Manager      │◄──── VirusTotal API
                │  (Docker, single-node)  │◄──── AlienVault OTX API
                │                         │◄──── MITRE ATT&CK DB
                └────────────┬────────────┘
                             │ (agent comms)
                ┌────────────▼────────────┐
                │   Wazuh Agent: jupiter   │
                │   (Kali Linux 2026.2)   │
                │  FIM · Active Response  │
                └─────────────────────────┘

⚙️ Tech Stack

SIEM Platform: Wazuh v4.14.0
Containerization: Docker Engine + Docker Compose
Host OS: Kali Linux 2026.2
Scripting: Python 3 (custom AlienVault OTX integration)
Threat Intel APIs: VirusTotal API, AlienVault OTX API
Framework Reference: MITRE ATT&CK

🚀 Setup Summary

Install Docker Engine on Kali Linux (Debian bookworm repo)
Clone the Wazuh Docker repo (wazuh/wazuh-docker, branch v4.14.0)
Generate SSL certificates for mutual TLS between Wazuh components
Deploy the stack with docker compose up -d
Deploy the Wazuh Agent on the jupiter host and connect to the manager
Configure FIM on /etc, /root, /usr/bin
Integrate VirusTotal via the manager's ossec.conf
Integrate AlienVault OTX using a custom Python script
Enable MITRE ATT&CK mapping in the manager configuration
Configure Active Response to trigger firewall-drop on high-severity alerts

🧪 Testing & Validation

Testing was performed using controlled, simulated threats:

EICAR standard test file — validated VirusTotal detection and alerting
File system changes — validated FIM detection within the configured scan interval
Malicious IP lookups — validated AlienVault OTX reputation queries
Suspicious command execution (whoami, id, netstat, ps aux) — validated MITRE ATT&CK tactic mapping

✅ Conclusion

This project demonstrates that open-source tools, properly integrated and configured, can deliver enterprise-grade threat detection and response capabilities — combining five distinct security layers into a single automated pipeline without requiring costly commercial SIEM tools.

              
