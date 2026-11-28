# 02 - DC01: send the server network's traffic through FW01
# Run on: DC01, in PowerShell as Administrator

# --- Before ---

# Known-good baseline: Jane's account is enabled again (it was disabled in the first lab)
Get-ADUser jsmith | Select-Object Name, Enabled

# No default gateway yet, and DNS points at DC01 itself (correct for a DNS server)
Get-NetIPConfiguration -InterfaceAlias "Ethernet"

# No forwarders yet. UseRootHint True means DC01 falls back to the internet's root DNS servers.
Get-DnsServerForwarder

# --- Default gateway ---
# 0.0.0.0/0 = "anything I have no better route for". -NextHop sends it to FW01's SERVERS address.
New-NetRoute -InterfaceAlias "Ethernet" -DestinationPrefix "0.0.0.0/0" -NextHop 192.168.50.1

# --- DNS forwarder ---
# Internet names DC01 can't answer go to FW01's Unbound resolver
Add-DnsServerForwarder -IPAddress 192.168.50.1

# --- Gateway in the LabNet DHCP scope ---
Set-DhcpServerv4OptionValue -ScopeId 192.168.50.0 -Router 192.168.50.1

# --- Tests ---
Get-NetRoute -DestinationPrefix "0.0.0.0/0"   # 0.0.0.0/0 -> 192.168.50.1
Test-NetConnection 1.1.1.1                     # PingSucceeded True: DC01 -> FW01 -> Default Switch -> internet
Resolve-DnsName microsoft.com                  # A and AAAA records: DNS works through the forwarder
Get-DnsServerForwarder                         # 192.168.50.1, with root hints as a backup
