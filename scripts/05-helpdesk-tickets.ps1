# 05 - Helpdesk tickets: the commands used to investigate each one
# Firewall evidence came from OPNsense: Firewall -> Log Files -> Live View, filtered to 192.168.60.100

# --- Ticket 1: "Can I still work normally?" (CLIENT01, as Jane, normal window) ---
whoami                                   # homelab\jsmith
whoami /groups | findstr Label           # Medium Mandatory Level = not elevated
gpresult /r                              # Staff Restrictions and Drive Maps applied from DC01
nltest /dsgetsite                        # Default-First-Site-Name: the AD subnet works

# --- Ticket 2: "I can't remote into the server" (CLIENT01) ---
Test-NetConnection 192.168.50.10 -Port 3389
# Fails by design: 3389 isn't in AD_Ports, so rule 4 blocks it (Live View shows the retries)

# --- Ticket 3: "I can't ping the server, is it down?" (CLIENT01) ---
ping 192.168.50.10                       # Times out: rule 3 allows ICMP to the gateway only
Test-NetConnection 192.168.50.10 -Port 445   # True: the server is up, test the real service

# --- Ticket 4: "My new PC gets a 169.254 address" (CLIENT01, admin Command Prompt) ---
# Broken by disabling the DHCP relay on FW01 first
ipconfig /release
ipconfig /renew                          # Times out: broadcasts can't cross FW01 without the relay
ipconfig                                 # 169.254.x.x (APIPA), no gateway
# Fixed by re-enabling the relay, then:
ipconfig /renew                          # 192.168.60.100 again

# --- Ticket 5: "Websites won't load but the F: drive works" ---
# Run on: DC01. Simulate a dead forwarder with root hints off, so nothing quietly takes over
Set-DnsServerForwarder -IPAddress 192.168.50.99 -UseRootHint $false
Clear-DnsServerCache -Force

# Run on: CLIENT01 (PowerShell)
Clear-DnsClientCache
Test-NetConnection 1.1.1.1               # True: the internet path works
Resolve-DnsName wikipedia.org            # DNS server failure (SERVFAIL): DC01 reached, its upstream failed
Resolve-DnsName dc01.homelab.local       # Works: DC01 is authoritative for homelab.local

# Fix (DC01)
Set-DnsServerForwarder -IPAddress 192.168.50.1 -UseRootHint $true

# --- Ticket 6: "A firewall change broke sign-ins" ---
# Before: System -> Configuration -> Backups -> Download configuration (never publish this file)
# Broken by disabling rule 2 on FW01. Then on CLIENT01:
Test-NetConnection 192.168.50.10 -Port 445   # Fails
Test-NetConnection 192.168.50.10 -Port 389   # Fails
Resolve-DnsName dc01.homelab.local           # Timeout: DC01 not reached at all (compare Ticket 5's SERVFAIL)
gpupdate /force                              # Hangs on "Updating policy..."
# Proved with System -> Configuration -> History (the diff shows what changed, when and from where),
# fixed by reverting to the earlier configuration and clicking Apply, then re-running the tests above.
