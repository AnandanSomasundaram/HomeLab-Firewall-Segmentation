# Firewall and Network Segmentation Home Lab (OPNsense)

I added an OPNsense firewall to my [Hyper-V Active Directory home lab](https://github.com/AnandanSomasundaram/HomeLab-Active-Directory) and split it into a server network and a staff network. Staff PCs reach only the domain services they need on the domain controller, plus the internet. Everything else between the networks is blocked and logged.

**Skills:** OPNsense · firewall rules · default deny · least privilege · network segmentation · routing · NAT · DHCP relay · DNS forwarding · AD sites and subnets · reading firewall logs · change rollback · Hyper-V · PowerShell

**One-page summary:** [Firewall and Network Segmentation Lab (PDF)](https://anandansomasundaram.github.io/files/Firewall-Segmentation-Lab-Summary.pdf)

## Lab design

```mermaid
flowchart TB
    INTERNET["Internet"] --- HOST["Host PC: Windows 11 Pro, Hyper-V<br/>Default Switch (NAT)"]
    HOST -- "WAN (hn0), DHCP" --- FW01["FW01<br/>OPNsense 26.7.10<br/>Routes and filters between all three networks<br/>NAT, Unbound DNS, DHCP relay, logging"]
    subgraph SERVERS["SERVERS: LabNet (Internal switch), 192.168.50.0/24"]
        DC01["DC01<br/>Windows Server 2025<br/>192.168.50.10<br/>AD DS, DNS, DHCP, file share"]
        ADMIN["Host PC on LabNet<br/>192.168.50.5<br/>Manages FW01"]
    end
    subgraph STAFF["STAFF: StaffNet (Private switch), 192.168.60.0/24"]
        CLIENT01["CLIENT01 (Jane)<br/>Windows 11 Enterprise<br/>192.168.60.100 via DHCP relay"]
    end
    FW01 -- "LAN (hn1)<br/>192.168.50.1" --- SERVERS
    FW01 -- "OPT1 (hn2)<br/>192.168.60.1" --- STAFF
    CLIENT01 -. "Domain ports only, through FW01.<br/>RDP, ping and scans to servers: blocked and logged" .-> DC01
```

| Machine | Role | Network | Address | vCPU / RAM / Disk |
| --- | --- | --- | --- | --- |
| FW01 (new) | Firewall and router | Default Switch, LabNet, StaffNet | WAN by DHCP, 192.168.50.1, 192.168.60.1 | 2 / 2 GB fixed / 32 GB |
| DC01 | AD, DNS, DHCP, Finance share | LabNet | 192.168.50.10 | 2 / 4 GB / 60 GB |
| CLIENT01 | Staff PC (Jane) | StaffNet (moved from LabNet) | 192.168.60.100 via DHCP relay | 2 / 4 GB / 64 GB |
| Host PC | Hyper-V host and admin | Home network, LabNet | 192.168.50.5 on LabNet | i7-9700K, 32 GB |

| | Before this lab | After this lab |
| --- | --- | --- |
| Lab internet | None | Through FW01 |
| DC01 gateway | None | 192.168.50.1 (FW01) |
| CLIENT01 | LabNet, next to DC01 | StaffNet, separated |
| CLIENT01 to DC01 | Everything, direct | Domain ports only, through FW01 |
| Staff RDP, ping or scans to servers | Allowed | Blocked and logged |
| DHCP on the staff network | — | DC01, relayed by FW01 |

- **StaffNet is a Private switch,** so the host PC isn't on it and the only way in or out is through FW01
- **Checkpoints** taken before the lab and after every stage, so any mistake could be rolled back

## What I built

1. **StaffNet switch:** a new Private Hyper-V switch for staff PCs. A firewall can only check traffic that passes through it, so staff and servers need separate networks.
2. **FW01:** a Generation 2 VM with three network cards (Default Switch, LabNet, StaffNet, in that order) and 2 GB of fixed memory. Installed OPNsense 26.7 from the ISO, then updated straight to 26.7.10 to fix known Hyper-V crashes.
3. **Interfaces at the console:** assigned each card by MAC address (WAN, LAN = SERVERS, OPT1 = STAFF) and gave FW01 fixed addresses `192.168.50.1` and `192.168.60.1`.
4. **Web setup:** hostname `FW01.homelab.local`, Adelaide time zone, the Unbound DNS resolver turned on, and FW01's own DHCP left off so it can't clash with DC01.
5. **Server network through the firewall:** gave DC01 a default route to FW01, made FW01 its DNS forwarder, and added FW01 as the gateway in the LabNet DHCP scope.
6. **Staff network with DHCP relay:** created a StaffNet DHCP scope on DC01, registered both subnets in AD Sites and Services, and turned on FW01's DHCP relay so staff broadcasts reach DC01.
7. **Moved CLIENT01** onto StaffNet. It got `192.168.60.100` from DC01 through the relay, and sign-in, Group Policy, the F: drive and websites all still worked.
8. **Segmentation rules:** replaced a temporary allow-all rule with five least privilege rules (below), using aliases.

All PowerShell is in [`scripts/`](scripts/), in the order it was run. The firewall itself was set up in the OPNsense console and web interface.

## Firewall rules (STAFF interface, top to bottom)

| # | Action | Protocol | Source | Destination | Port | Log | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Pass | UDP | any | any | DHCP_Server (67) | No | A PC asking for an address has no IP yet, and lease renewals go straight to DC01 |
| 2 | Pass | TCP/UDP | STAFF net | DC01 | AD_Ports | No | Sign-in, DNS, Group Policy and the F: drive. Nothing else on DC01 |
| 3 | Pass | ICMP | STAFF net | STAFF address | — | No | Staff can ping their gateway (192.168.60.1) only, not servers |
| 4 | Block | any | STAFF net | PrivateNets | — | **Yes** | Everything else internal is dropped and logged for investigation |
| 5 | Pass | any | STAFF net | any | — | No | Internet. Safe as "any" only because rule 4 above has already blocked private addresses |

| Alias | Type | Content |
| --- | --- | --- |
| DC01 | Host | 192.168.50.10 |
| AD_Ports | Ports | 53, 88, 123, 135, 389, 445, 464, 636, 3268, 3269, 49152:65535 |
| PrivateNets | Networks | 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 |
| DHCP_Server | Port | 67 |

The firewall is **stateful** (replies to allowed connections pass automatically), **first match wins**, and anything matching no rule is **denied by default**. Rule order is the security: move rule 5 above rule 4 and the segmentation disappears with no error. The temporary allow-all rule was deleted, not just disabled, once the five rules were tested.

## Helpdesk tickets

Worked using **Firewall → Log Files → Live View**, filtered to CLIENT01's address.

| # | Ticket | What I checked | Cause | Fix |
| --- | --- | --- | --- | --- |
| 1 | "Can I still work normally?" | `whoami`, `whoami /groups` (Medium, not elevated), `gpresult /r`, F: drive and websites | — | Least privilege broke nothing staff need. `nltest /dsgetsite` confirmed the site, though gpresult showed an old "N/A" |
| 2 | "I can't remote into the server" | `Test-NetConnection 192.168.50.10 -Port 3389` failed. Live View: blocks by rule 4, with retries at 1, 2, 4 and 8 seconds (TCP backoff) | 3389 isn't in AD_Ports, so rule 4 blocks it | None: working as designed. Remote Desktop from staff PCs is how attackers move sideways; admins use a jump host |
| 3 | "I can't ping the server, is it down?" | `ping` timed out, but `Test-NetConnection -Port 445` succeeded | Rule 3 allows ICMP to the gateway only | None. A failed ping doesn't mean a server is down: test the real service on its port |
| 4 | "My new PC gets a 169.254 address" | Disabled the relay, `ipconfig /release` then `/renew`: timed out, APIPA address, no gateway | Broadcasts can't cross FW01 without the relay | Re-enabled the relay, `ipconfig /renew` → 192.168.60.100 again |
| 5 | "Websites won't load but the F: drive works" | Pointed DC01 at a dead forwarder with root hints off. `Test-NetConnection 1.1.1.1` worked, `Resolve-DnsName wikipedia.org` → SERVFAIL, internal names worked | DC01 reached, but its upstream DNS failed | `Set-DnsServerForwarder -IPAddress 192.168.50.1 -UseRootHint $true` |
| 6 | "A firewall change broke sign-ins" | Disabled rule 2. DNS timed out, `gpupdate` hung, Live View showed blocks on 53 and 135. **System → Configuration → History** showed what changed, when and from which address | An allow rule above the block rule had been turned off | Reverted to the backup taken before the change, clicked **Apply**, then retested: all passed |

Ticket 5 vs 6 shows how to read DNS errors: **SERVFAIL** means the DNS server was reached but its upstream failed; a **timeout** means the server wasn't reached at all, so the problem is the network path.

## Real problems I solved along the way

- **FW01 fell back to PXE network boot.** `Get-VMFirmware` showed Secure Boot still on, so the firmware rejected FreeBSD's bootloader. Fixed with `Set-VMFirmware FW01 -EnableSecureBoot Off`.
- **Interfaces assigned the wrong way round.** OPNsense made the Default Switch card the LAN. Reassigned all three at the console by matching MAC addresses.
- **The setup wizard re-enabled DHCP on LAN.** Caught before saving: a second DHCP server on LabNet could have handed out FW01 as DNS and broken domain lookups. Unticked it and confirmed Dnsmasq had no DHCP ranges.
- **The rule form wouldn't accept port 67.** OPNsense 26.x's port box searches names and aliases, and has no DHCP entry. Created a `DHCP_Server` port alias.
- **Only Computer Policy applied.** The test window was elevated, so it ran as Administrator, not Jane. Retested in a normal window and confirmed with `whoami /groups`.
- **Removing the DNS forwarder wouldn't have broken anything.** Root hints would quietly take over, so I simulated a dead forwarder with root hints off and cleared the caches.
- **A rollback looked done but a test still failed.** The saved config was restored but the running rules hadn't reloaded. Saved config is not running config: Apply, wait, then prove it from the user's side.

## Screenshots

| | |
| --- | --- |
| ![STAFF firewall rules in order](screenshots/09-staff-rules-in-order.png) | ![Live View showing blocked Remote Desktop attempts](screenshots/11-ticket2-live-view-rdp-blocked.png) |
| The STAFF rules in order, built behind the temporary allow-all rule at the top, which was then disabled, tested and deleted | Ticket 2: Live View shows rule 4 blocking Remote Desktop to DC01, with TCP retries 1, 2, 4 and 8 seconds apart |
| ![CLIENT01 ipconfig on the staff network](screenshots/06-client01-ipconfig-staffnet.png) | ![Configuration history diff](screenshots/16-ticket6-config-history-diff.png) |
| `ipconfig /all` on CLIENT01: 192.168.60.100 from DC01 (DHCP server 192.168.50.10), so the relay works | Ticket 6: System → Configuration → History shows rule 2 disabled at 17:00:53 by root from the host PC |

More in [`screenshots/`](screenshots/).

## What I'd add next

- **Next lab:** connecting the domain to Microsoft Entra ID with hybrid identity, so CLIENT01 is managed by Intune as well as Group Policy
- A named admin account on FW01, so the change history shows who made each change
- Split rule 2 into separate TCP and UDP rules with their own port aliases (tighter least privilege)
- A guest network that reaches only the internet
- Central logging to a syslog server
- A reverse DNS lookup zone on DC01

---

All names, the domain and IP addresses are made up for this lab. No passwords or firewall configuration backups are stored in this repository, because a backup file contains password hashes.
