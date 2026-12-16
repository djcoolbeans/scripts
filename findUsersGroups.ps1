<#
.SYNOPSIS
    Reports all group memberships, directory roles, and mailbox delegation for a single user.

.DESCRIPTION
    Read-only. Assumes you are ALREADY connected to both:
        Connect-MgGraph -Scopes "User.Read.All","Group.Read.All","Directory.Read.All","RoleManagement.Read.Directory"
        Connect-ExchangeOnline -UserPrincipalName you@example.com

    Reports:
        - Entra ID group memberships (direct + transitive)
        - Directory role assignments (active)
        - Exchange recipient group memberships: distribution lists, mail-enabled
          security groups, and Microsoft 365 groups (direct + nested)
        - Dynamic distribution group membership (filter is evaluated live)
        - Microsoft 365 group / DL ownership
        - Mailbox delegation: FullAccess, SendAs, SendOnBehalf

.PARAMETER UserPrincipalName
    UPN to report on. Prompts if omitted.

.PARAMETER IncludeAllMailboxTypes
    Scan user, room, and equipment mailboxes in addition to shared mailboxes.

.PARAMETER CsvFolder
    If supplied, writes one CSV per section into this folder.

.EXAMPLE
    ./Find-UserAccess.ps1 -UserPrincipalName user@example.com
#>

[CmdletBinding()]
param(
    [string]$UserPrincipalName,
    [switch]$IncludeAllMailboxTypes,
    [string]$CsvFolder
)

$ErrorActionPreference = 'Stop'

# ============================================================
# Preflight - fail loudly instead of returning empty sections
# ============================================================

function Assert-Connections {
    $problems = @()

    if (-not (Get-Command Get-MgContext -ErrorAction SilentlyContinue)) {
        $problems += "Microsoft.Graph module not loaded. Install-Module Microsoft.Graph -Scope CurrentUser"
    }
    else {
        $ctx = Get-MgContext
        if (-not $ctx) {
            $problems += 'Not connected to Microsoft Graph. Run: Connect-MgGraph -Scopes "User.Read.All","Group.Read.All","Directory.Read.All","RoleManagement.Read.Directory"'
        }
        else {
            $needed = @('User.Read.All','Group.Read.All','Directory.Read.All','RoleManagement.Read.Directory')
            $missing = $needed | Where-Object { $_ -notin $ctx.Scopes }
            if ($missing) {
                $problems += "Graph connected but missing scope(s): $($missing -join ', '). Reconnect with all required scopes."
            }
        }
    }

    if (-not (Get-Command Get-ConnectionInformation -ErrorAction SilentlyContinue)) {
        $problems += "ExchangeOnlineManagement module not loaded. Install-Module ExchangeOnlineManagement -Scope CurrentUser"
    }
    else {
        $exo = Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' }
        if (-not $exo) {
            $problems += 'Not connected to Exchange Online. Run: Connect-ExchangeOnline -UserPrincipalName <you>@example.com'
        }
    }

    if ($problems) {
        Write-Host ''
        Write-Host 'Preflight failed:' -ForegroundColor Red
        $problems | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
        Write-Host ''
        throw 'Required connections are not established. Nothing was queried.'
    }
}

Assert-Connections

if (-not $UserPrincipalName) {
    $UserPrincipalName = Read-Host -Prompt "Enter the user's UPN (email address)"
}
$UserPrincipalName = $UserPrincipalName.Trim()

# ============================================================
# Resolve the user in both directories
# ============================================================

$user = Get-MgUser -UserId $UserPrincipalName -Property Id,DisplayName,UserPrincipalName,Mail,AccountEnabled
$userId = $user.Id

$recipient = $null
try {
    $recipient = Get-Recipient -Identity $UserPrincipalName -ErrorAction Stop
}
catch {
    Write-Warning "No Exchange recipient found for $UserPrincipalName. Exchange sections will be limited."
}
$userDn = $recipient.DistinguishedName

# Identity strings any Exchange permission entry might use for this user
$userAliases = @(
    $UserPrincipalName
    $user.Mail
    $user.DisplayName
    $userId
    $recipient.Name
    $recipient.PrimarySmtpAddress
    $userDn
) | Where-Object { $_ } | Sort-Object -Unique

Write-Host "Resolved $($user.DisplayName) <$($user.UserPrincipalName)>" -ForegroundColor Cyan

# ============================================================
# Entra ID group memberships (direct + transitive)
# ============================================================

Write-Host 'Collecting Entra ID group memberships...' -ForegroundColor DarkGray

$directIds = (Get-MgUserMemberOf -UserId $userId -All |
    Where-Object { $_.AdditionalProperties['@odata.type'] -eq '#microsoft.graph.group' }).Id

$entraGroups = Get-MgUserTransitiveMemberOf -UserId $userId -All |
    Where-Object { $_.AdditionalProperties['@odata.type'] -eq '#microsoft.graph.group' } |
    ForEach-Object {
        $p = $_.AdditionalProperties
        [PSCustomObject]@{
            DisplayName     = $p['displayName']
            Mail            = $p['mail']
            GroupTypes      = ($p['groupTypes'] -join ',')
            SecurityEnabled = $p['securityEnabled']
            MailEnabled     = $p['mailEnabled']
            Membership      = if ($_.Id -in $directIds) { 'Direct' } else { 'Nested' }
            Id              = $_.Id
        }
    } | Sort-Object DisplayName

# ============================================================
# Directory role assignments
# ============================================================

Write-Host 'Collecting directory role assignments...' -ForegroundColor DarkGray

$roles = Get-MgRoleManagementDirectoryRoleAssignment -Filter "principalId eq '$userId'" -ExpandProperty RoleDefinition -All |
    ForEach-Object {
        [PSCustomObject]@{
            RoleName    = $_.RoleDefinition.DisplayName
            Scope       = $_.DirectoryScopeId
            Description = $_.RoleDefinition.Description
        }
    } | Sort-Object RoleName

# ============================================================
# Exchange recipient groups: DLs, mail-enabled security groups,
# and Microsoft 365 groups. Direct plus nested expansion.
# ============================================================

$recipientGroups = @()

if ($userDn) {
    Write-Host 'Collecting distribution list / M365 group memberships...' -ForegroundColor DarkGray

    $seen    = [System.Collections.Generic.HashSet[string]]::new()
    $toCheck = [System.Collections.Generic.Queue[string]]::new()
    $toCheck.Enqueue($userDn)
    $depth = @{ $userDn = 0 }

    while ($toCheck.Count -gt 0) {
        $dn = $toCheck.Dequeue()
        $escaped = $dn -replace "'", "''"

        $parents = Get-Recipient -Filter "Members -eq '$escaped'" -ResultSize Unlimited -ErrorAction SilentlyContinue

        foreach ($g in $parents) {
            if (-not $seen.Add($g.DistinguishedName)) { continue }

            $lvl = $depth[$dn] + 1
            $depth[$g.DistinguishedName] = $lvl

            $recipientGroups += [PSCustomObject]@{
                DisplayName      = $g.DisplayName
                PrimarySmtp      = $g.PrimarySmtpAddress
                Type             = $g.RecipientTypeDetails
                Membership       = if ($lvl -eq 1) { 'Direct' } else { "Nested (level $lvl)" }
                ExternalId       = $g.ExternalDirectoryObjectId
            }

            $toCheck.Enqueue($g.DistinguishedName)
        }
    }

    $recipientGroups = $recipientGroups | Sort-Object Type, DisplayName
}

# ============================================================
# Dynamic distribution groups - membership is a live filter,
# so each one has to be previewed.
# ============================================================

Write-Host 'Evaluating dynamic distribution groups...' -ForegroundColor DarkGray

$dynamicGroups = @()
foreach ($ddg in (Get-DynamicDistributionGroup -ResultSize Unlimited)) {
    try {
        $members = Get-Recipient -RecipientPreviewFilter $ddg.RecipientFilter `
                                 -OrganizationalUnit $ddg.RecipientContainer `
                                 -ResultSize Unlimited -ErrorAction Stop
    }
    catch {
        Write-Warning "Could not evaluate dynamic group '$($ddg.DisplayName)': $($_.Exception.Message)"
        continue
    }

    if ($members.DistinguishedName -contains $userDn) {
        $dynamicGroups += [PSCustomObject]@{
            DisplayName = $ddg.DisplayName
            PrimarySmtp = $ddg.PrimarySmtpAddress
            Type        = 'DynamicDistributionGroup'
        }
    }
}

# ============================================================
# Ownership (M365 groups, DLs, security groups)
# ============================================================

Write-Host 'Collecting group ownership...' -ForegroundColor DarkGray

$ownedGroups = Get-MgUserOwnedObject -UserId $userId -All |
    Where-Object { $_.AdditionalProperties['@odata.type'] -eq '#microsoft.graph.group' } |
    ForEach-Object {
        [PSCustomObject]@{
            DisplayName = $_.AdditionalProperties['displayName']
            Mail        = $_.AdditionalProperties['mail']
            GroupTypes  = ($_.AdditionalProperties['groupTypes'] -join ',')
            Id          = $_.Id
        }
    } | Sort-Object DisplayName

# ============================================================
# Mailbox delegation: FullAccess, SendAs, SendOnBehalf
# ============================================================

$types = if ($IncludeAllMailboxTypes) {
    'SharedMailbox','UserMailbox','RoomMailbox','EquipmentMailbox'
} else {
    'SharedMailbox'
}

Write-Host "Scanning mailboxes ($($types -join ', ')) for delegation..." -ForegroundColor DarkGray

$mailboxes = Get-EXOMailbox -RecipientTypeDetails $types -ResultSize Unlimited `
                            -Properties GrantSendOnBehalfTo,PrimarySmtpAddress,RecipientTypeDetails

$total = @($mailboxes).Count
$i = 0
$mailboxAccess = @()

foreach ($mbx in $mailboxes) {
    $i++
    Write-Progress -Activity 'Checking mailbox delegation' -Status "$i of $total : $($mbx.PrimarySmtpAddress)" `
                   -PercentComplete (($i / [math]::Max($total,1)) * 100)

    # Skip the user's own mailbox
    if ($mbx.ExternalDirectoryObjectId -eq $userId) { continue }

    $full = Get-EXOMailboxPermission -Identity $mbx.Identity -ErrorAction SilentlyContinue |
        Where-Object {
            -not $_.IsInherited -and
            $_.User -in $userAliases -and
            ($_.AccessRights -contains 'FullAccess')
        }

    $sendAs = Get-EXORecipientPermission -Identity $mbx.Identity -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Trustee -in $userAliases -and
            ($_.AccessRights -contains 'SendAs')
        }

    $sendOnBehalf = $false
    if ($mbx.GrantSendOnBehalfTo) {
        foreach ($t in $mbx.GrantSendOnBehalfTo) {
            if ($t -in $userAliases) { $sendOnBehalf = $true; break }
        }
        if (-not $sendOnBehalf) {
            # GrantSendOnBehalfTo can come back as canonical names - resolve them
            foreach ($t in $mbx.GrantSendOnBehalfTo) {
                $r = Get-Recipient -Identity $t -ErrorAction SilentlyContinue
                if ($r -and $r.ExternalDirectoryObjectId -eq $userId) { $sendOnBehalf = $true; break }
            }
        }
    }

    if ($full -or $sendAs -or $sendOnBehalf) {
        $mailboxAccess += [PSCustomObject]@{
            Mailbox      = $mbx.PrimarySmtpAddress
            Type         = $mbx.RecipientTypeDetails
            FullAccess   = [bool]$full
            SendAs       = [bool]$sendAs
            SendOnBehalf = $sendOnBehalf
        }
    }
}
Write-Progress -Activity 'Checking mailbox delegation' -Completed

# ============================================================
# Output
# ============================================================

function Write-Section([string]$Title) {
    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
    Write-Host $Title -ForegroundColor Cyan
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
}

function Show-Or-None($Data, $Props) {
    if (-not $Data -or @($Data).Count -eq 0) {
        Write-Host '  (none)' -ForegroundColor DarkGray
    }
    else {
        $Data | Format-Table $Props -AutoSize | Out-String -Width 200 | Write-Host
    }
}

Write-Section 'User Information'
$user | Format-List DisplayName, UserPrincipalName, Mail, AccountEnabled, Id | Out-String | Write-Host

Write-Section "Entra ID Group Memberships ($(@($entraGroups).Count))"
Show-Or-None $entraGroups @('DisplayName','Membership','GroupTypes','SecurityEnabled','MailEnabled','Mail')

Write-Section "Directory Role Assignments ($(@($roles).Count))"
Show-Or-None $roles @('RoleName','Scope')

Write-Section "Distribution Lists / Mail-Enabled Security / M365 Groups ($(@($recipientGroups).Count))"
Show-Or-None $recipientGroups @('DisplayName','PrimarySmtp','Type','Membership')

Write-Section "Dynamic Distribution Groups ($(@($dynamicGroups).Count))"
Show-Or-None $dynamicGroups @('DisplayName','PrimarySmtp')

Write-Section "Group Ownership ($(@($ownedGroups).Count))"
Show-Or-None $ownedGroups @('DisplayName','Mail','GroupTypes')

Write-Section "Mailbox Delegation ($(@($mailboxAccess).Count))"
Show-Or-None $mailboxAccess @('Mailbox','Type','FullAccess','SendAs','SendOnBehalf')

# ============================================================
# Optional CSV export
# ============================================================

if ($CsvFolder) {
    if (-not (Test-Path $CsvFolder)) { New-Item -ItemType Directory -Path $CsvFolder -Force | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $slug  = ($UserPrincipalName -replace '[^a-zA-Z0-9]', '_')

    $entraGroups     | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-entra-groups.csv")     -NoTypeInformation
    $roles           | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-directory-roles.csv")  -NoTypeInformation
    $recipientGroups | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-exchange-groups.csv")  -NoTypeInformation
    $dynamicGroups   | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-dynamic-groups.csv")   -NoTypeInformation
    $ownedGroups     | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-owned-groups.csv")     -NoTypeInformation
    $mailboxAccess   | Export-Csv (Join-Path $CsvFolder "$slug-$stamp-mailbox-access.csv")   -NoTypeInformation

    Write-Host "CSVs written to $CsvFolder" -ForegroundColor Green
}
