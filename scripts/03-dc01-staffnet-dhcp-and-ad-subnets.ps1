# 03 - DC01: DHCP scope and AD subnets for the new staff network
# Run on: DC01, in PowerShell as Administrator
# FW01's DHCP relay (Services -> DHCRelay: interface STAFF, destination DC01) forwards staff broadcasts to this scope.

# --- StaffNet DHCP scope ---
Add-DhcpServerv4Scope -Name "StaffNet" -StartRange 192.168.60.100 -EndRange 192.168.60.200 -SubnetMask 255.255.255.0

# Gateway must be on the PC's own network, so it's FW01's STAFF address (192.168.60.1), not 192.168.50.1.
# DNS is DC01, reached through FW01.
Set-DhcpServerv4OptionValue -ScopeId 192.168.60.0 -Router 192.168.60.1 -DnsServer 192.168.50.10 -DnsDomain "homelab.local"

# Check options 3 (router), 6 (DNS servers), 15 (domain name) and 51 (lease: 8 days)
Get-DhcpServerv4OptionValue -ScopeId 192.168.60.0

# --- AD Sites and Services ---
# A PC finds its AD site by matching its IP to these subnets
New-ADReplicationSubnet -Name "192.168.50.0/24" -Site "Default-First-Site-Name"
New-ADReplicationSubnet -Name "192.168.60.0/24" -Site "Default-First-Site-Name"
Get-ADReplicationSubnet -Filter * | Select-Object Name, Site
