# 01 - Host PC: baseline checks, the StaffNet switch and FW01 (the OPNsense VM)
# Run on: the Hyper-V host PC, in PowerShell as Administrator

# --- Baseline before changing anything ---

# The host's LabNet adapter: 192.168.50.5 and no IPv4 gateway, so it never routes through the lab
Get-NetIPConfiguration -InterfaceAlias "vEthernet (LabNet)"

# Restore points for the existing lab before any firewall work
Checkpoint-VM -Name DC01, CLIENT01 -SnapshotName "Before firewall lab"

# --- StaffNet switch ---

# A Private switch: VMs only. The host PC is kept off it, so the only way in or out is through FW01.
New-VMSwitch -Name "StaffNet" -SwitchType Private

# Check: LabNet = Internal, StaffNet = Private, Default Switch = Internal
Get-VMSwitch | Select-Object Name, SwitchType

# --- FW01 ---
# FW01 was created in Hyper-V Manager (New -> Virtual Machine):
#   Generation 2, 2048 MB with Dynamic Memory off, 32 GB disk, OPNsense-26.7-dvd-amd64.iso
#   Network cards added in this order, because OPNsense names them hn0, hn1, hn2 in that order:
#     1. Default Switch (WAN)   2. LabNet (SERVERS)   3. StaffNet (STAFF)

# Check the cards and their MAC addresses (real MACs appear after the first start)
Get-VMNetworkAdapter -VMName FW01 | Select-Object SwitchName, MacAddress

# First boot fell back to PXE network boot. Check Secure Boot and the boot order:
Get-VMFirmware FW01 | Select-Object SecureBoot, @{n='FirstBoot';e={$_.BootOrder[0].Device}}
Get-VMDvdDrive FW01 | Select-Object Path

# Secure Boot was still on, so the firmware rejected FreeBSD's bootloader. Turn it off (VM must be off):
Set-VMFirmware FW01 -EnableSecureBoot Off

# After installing OPNsense to disk and halting: eject the ISO so FW01 can't boot back into the installer
Set-VMDvdDrive -VMName FW01 -Path $null
Start-VM FW01

# --- After the interfaces are assigned at the OPNsense console ---
# The console menu (option 1) was used to match each card by MAC: WAN = hn0, LAN (SERVERS) = hn1, OPT1 (STAFF) = hn2,
# then option 2 set 192.168.50.1/24 and 192.168.60.1/24 with no DHCP server on FW01.

# Check the host can reach FW01's web interface on LabNet (expected: TcpTestSucceeded True)
Test-NetConnection 192.168.50.1 -Port 443
