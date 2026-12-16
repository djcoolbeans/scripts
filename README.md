# pwsh-scripts

Admin scripts I keep around for Microsoft 365, Entra ID, Intune and Exchange Online work. Mostly PowerShell, plus a few odds and ends.

Emails, tenant names, device IDs and tokens have been replaced with placeholders (`user@example.com`, `yourtenant`, `##APITOKENHERE##`). Fill in your own before running.

Most scripts expect an existing `Connect-MgGraph` and/or `Connect-ExchangeOnline` session unless noted.

## Entra ID / Graph

| Script | What it does |
| --- | --- |
| `365test.ps1` | Grants Graph app roles (`Directory.Read.All`, `User.Read.All`) to a Logic App's managed identity. Skips roles already assigned. **Makes changes.** |
| `findUsersGroups.ps1` | Read-only access report for one user: Entra groups (direct and nested), directory roles, DLs / mail-enabled security / M365 groups, dynamic DLs, group ownership, and mailbox delegation. Optional CSV export with `-CsvFolder`. |
| `findgroupconnections.ps1` | Prompts for a group object ID and lists what references it: Conditional Access, compliance policies, app protection, config profiles, role assignments. |
| `getCAPolicies.ps1` | Exports Conditional Access policies, named locations, auth methods policy and cross-tenant access defaults to JSON in `~/Desktop/ca-export`. |
| `user_license_report.ps1` | Lists enabled users holding F1, F3 or E3 licenses and writes `active_users_report.csv`. |

## Intune / Autopilot

| Script | What it does |
| --- | --- |
| `gpoMapping.ps1` | For a given group object ID, finds every Intune device config, compliance, app config, app protection and Conditional Access policy that includes or excludes it, then exports to CSV. |
| `sn-for-device.ps1` | Looks up the Autopilot record for an Entra device ID. |

## Exchange Online

| Script | What it does |
| --- | --- |
| `findAlias.ps1` | Prompts for an address and finds which recipient owns that alias. |
| `findDistroGroupSettings.ps1` | Lists distribution groups with non-default settings: moderation, open join, unauthenticated senders allowed, or sender restrictions. |
| `findUsersSharedMailboxAccess.ps1` | Reports which shared mailboxes a user has FullAccess, SendAs or SendOnBehalf on. `-IncludeGroupInheritance` also checks access granted through groups. Exports CSV. |
| `GetCalendarSharingPermissions.ps1` | Dumps calendar folder permissions for every user mailbox to `CalendarPermissions_ALL.csv`. |
| `mailtrace.ps1` | Prompts for a recipient and start time, then runs a message trace up to now. |
| `messagetraceID.ps1` | Message trace for a recipient between two timestamps, including the MessageTraceId. |
| `outboundReview.ps1` | Message trace of mail sent from your domain to external recipients in a time window. Set `$Domain` first. |
| `RemoveGAL.ps1` | Hides every mailbox listed in `users.csv` (column `email`) from the address list. **Makes changes.** |
| `offboarding.ps1` | Offboards one user: removes group, Teams and DL memberships, converts the mailbox to shared, hides it from the GAL, removes licenses. **Makes changes.** |

## SharePoint

| Script | What it does |
| --- | --- |
| `sharepointSizeBreakdown.ps1` | Exports every document library with size, file count and folder count for one site, a CSV of sites, or the whole tenant. Needs PnP.PowerShell. |

## Other

| Script | What it does |
| --- | --- |
| `jiraExport.py` | Python. Pulls Jira Cloud config (projects, issue types, fields, workflow/screen/permission/notification schemes) through the REST API and saves each as JSON and CSV. |
| `pingall.sh` | Pings each IP in `~/list.txt` and prints which are up or down. |
| `desktop switcher.ahk` | AutoHotkey v1. Maps F1 to F4 to Windows virtual desktops 1 to 4. |

## Credits

Not everything here is mine. Adding these here for my own use so I don't have to dig for them again in the future.

- `sharepointSizeBreakdown.ps1`: Full credit goes to AdminDroid / o365reports.com. Source: https://o365reports.com/2024/06/25/list-all-document-library-in-spo-using-powershell/
- `desktop switcher.ahk`: Full credit goes to pmb6tz/windows-desktop-switcher (MIT). Source: https://github.com/pmb6tz/windows-desktop-switcher
- `offboarding.ps1`: Based on Kelvin Tegelaar's CyberDrain offboarding script, updated to use Microsoft Graph cmdlets. Source: https://cyberdrain.com/automating-with-powershell-quickly-offboarding-a-m365-user/
