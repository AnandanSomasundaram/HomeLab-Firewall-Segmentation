# 04 - Move CLIENT01 onto the staff network and test it through the firewall

# --- Run on: the Hyper-V host PC (with CLIENT01 shut down) ---
# Like moving its network cable to another switch
Connect-VMNetworkAdapter -VMName CLIENT01 -SwitchName StaffNet

# --- Run on: CLIENT01, signed in as Jane ---
ipconfig /all
# Expected: IPv4 192.168.60.100, gateway 192.168.60.1, DNS 192.168.50.10,
# and DHCP Server 192.168.50.10: the address came from DC01 on another network, so the relay worked

nslookup homelab.local                         # 192.168.50.10: DNS to DC01 across FW01
Test-NetConnection 192.168.50.10 -Port 389     # True: LDAP crosses FW01
gpupdate /force                                # Group Policy downloads from DC01
# Use a normal (not elevated) window: an elevated one runs as the admin and refreshes the wrong user's policy

# --- Run on: DC01 ---
Get-DhcpServerv4Lease -ScopeId 192.168.60.0    # 192.168.60.100 leased to CLIENT01.homelab.local
