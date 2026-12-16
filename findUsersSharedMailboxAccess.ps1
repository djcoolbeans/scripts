
<# 
.SYNOPSIS
  Reports which shared mailboxes a given user can access (FullAccess / SendAs / SendOnBehalf).
.DESCRIPTION
  - Full Access is found via Get-EXOMailboxPermission
  - Send As is found via Get-EXORecipientPermission
  - Send on Behalf is found via GrantSendOnBehalfTo on the mailbox object
.NOTES
  Requires ExchangeOnlineManagement module + connected session.
  Microsoft recommends EXO cmdlets in Exchange Online PowerShell. 
#>

param(
  [Parameter(Mandatory=$true)]
  [string]$UserUPN,

  [string]$OutCsv = ".\SharedMailboxAccess_$((Get-Date).ToString('yyyyMMdd_HHmmss')).csv",

  # If set, will attempt to resolve group-based assignments by expanding the user's group memberships (Entra).
  [switch]$IncludeGroupInheritance
)

# Connect if not connected
if (-not (Get-Command Get-EXOMailbox -ErrorAction SilentlyContinue)) {
  throw "EXO cmdlets not found. Install/Import ExchangeOnlineManagement and run Connect-ExchangeOnline."
}

Write-Host "Gathering shared mailboxes..." -ForegroundColor Cyan
$shared = Get-EXOMailbox -ResultSize Unlimited -RecipientTypeDetails SharedMailbox `
  -Properties DisplayName,PrimarySmtpAddress,GrantSendOnBehalfTo

# Optional: gather user's group memberships for inheritance checks
$UserGroups = @()
if ($IncludeGroupInheritance) {
  try {
    # Works if Microsoft Graph PowerShell is available; otherwise we skip gracefully.
    if (Get-Command Get-MgUserMemberOf -ErrorAction SilentlyContinue) {
      $mgUser = Get-MgUser -UserId $UserUPN -ErrorAction Stop
      $UserGroups = Get-MgUserMemberOf -UserId $mgUser.Id -All |
        ForEach-Object { $_.AdditionalProperties["mail"] } |
        Where-Object { $_ } |
        Select-Object -Unique
      Write-Host "Resolved $($UserGroups.Count) group(s) for inheritance checks." -ForegroundColor Cyan
    } else {
      Write-Host "Graph cmdlets not found; group inheritance expansion skipped." -ForegroundColor Yellow
      $IncludeGroupInheritance = $false
    }
  } catch {
    Write-Host "Could not resolve group memberships; inheritance expansion skipped. $($_.Exception.Message)" -ForegroundColor Yellow
    $IncludeGroupInheritance = $false
  }
}

$results = New-Object System.Collections.Generic.List[object]

Write-Host "Checking permissions (FullAccess / SendAs / SendOnBehalf)..." -ForegroundColor Cyan

foreach ($mbx in $shared) {

  $mbxId    = $mbx.ExternalDirectoryObjectId
  $mbxName  = $mbx.DisplayName
  $mbxSmtp  = $mbx.PrimarySmtpAddress

  # --- Full Access ---
  $fa = Get-EXOMailboxPermission -Identity $mbxId -ErrorAction SilentlyContinue |
    Where-Object {
      $_.User -and
      $_.User.ToString() -notmatch "NT AUTHORITY\\SELF" -and
      $_.IsInherited -eq $false -and
      $_.AccessRights -contains "FullAccess"
    }

  $faHits = $fa | Where-Object { $_.User.ToString() -ieq $UserUPN }

  # group inheritance for FullAccess (if you granted FullAccess to a group)
  if ($IncludeGroupInheritance -and $UserGroups.Count -gt 0) {
    $faGroupHits = $fa | Where-Object { $UserGroups -contains $_.User.ToString() }
  } else {
    $faGroupHits = @()
  }

  if ($faHits) {
    $results.Add([pscustomobject]@{
      SharedMailbox = $mbxSmtp
      DisplayName   = $mbxName
      AccessType    = "FullAccess"
      GrantedTo     = $UserUPN
      ViaGroup      = $false
    })
  }

  foreach ($g in $faGroupHits) {
    $results.Add([pscustomobject]@{
      SharedMailbox = $mbxSmtp
      DisplayName   = $mbxName
      AccessType    = "FullAccess"
      GrantedTo     = $g.User.ToString()
      ViaGroup      = $true
    })
  }

  # --- Send As ---
  # Send As lives in recipient permissions; use EXORecipientPermission when available. [2](https://www.meetingroom365.com/blog/get-recipientpermission-powershell/)
  $sa = Get-EXORecipientPermission -Identity $mbxSmtp -ErrorAction SilentlyContinue |
    Where-Object { $_.AccessRights -contains "SendAs" }

  $saHits = $sa | Where-Object { $_.Trustee.ToString() -ieq $UserUPN }

  if ($IncludeGroupInheritance -and $UserGroups.Count -gt 0) {
    $saGroupHits = $sa | Where-Object { $UserGroups -contains $_.Trustee.ToString() }
  } else {
    $saGroupHits = @()
  }

  if ($saHits) {
    $results.Add([pscustomobject]@{
      SharedMailbox = $mbxSmtp
      DisplayName   = $mbxName
      AccessType    = "SendAs"
      GrantedTo     = $UserUPN
      ViaGroup      = $false
    })
  }

  foreach ($g in $saGroupHits) {
    $results.Add([pscustomobject]@{
      SharedMailbox = $mbxSmtp
      DisplayName   = $mbxName
      AccessType    = "SendAs"
      GrantedTo     = $g.Trustee.ToString()
      ViaGroup      = $true
    })
  }

  # --- Send on Behalf ---
  # Send on Behalf is stored in GrantSendOnBehalfTo on the mailbox object. [1](https://learn.microsoft.com/en-us/exchange/recipients-in-exchange-online/manage-permissions-for-recipients)[3](https://learn.microsoft.com/en-us/powershell/module/exchangepowershell/get-mailbox?view=exchange-ps)
  $sobList = @()
  if ($mbx.GrantSendOnBehalfTo) { $sobList = @($mbx.GrantSendOnBehalfTo) }

  # Direct
  if ($sobList -contains $UserUPN) {
    $results.Add([pscustomobject]@{
      SharedMailbox = $mbxSmtp
      DisplayName   = $mbxName
      AccessType    = "SendOnBehalf"
      GrantedTo     = $UserUPN
      ViaGroup      = $false
    })
  }

  # Via group (if GrantSendOnBehalfTo contains groups and you expand user membership)
  if ($IncludeGroupInheritance -and $UserGroups.Count -gt 0) {
    foreach ($grp in $UserGroups) {
      if ($sobList -contains $grp) {
        $results.Add([pscustomobject]@{
          SharedMailbox = $mbxSmtp
          DisplayName   = $mbxName
          AccessType    = "SendOnBehalf"
          GrantedTo     = $grp
          ViaGroup      = $true
        })
      }
    }
  }
}

$resultsSorted = $results | Sort-Object SharedMailbox, AccessType, ViaGroup

Write-Host "`nResults:" -ForegroundColor Green
$resultsSorted | Format-Table -AutoSize

Write-Host "`nExporting to $OutCsv" -ForegroundColor Cyan
$resultsSorted | Export-Csv -NoTypeInformation -Path $OutCsv

Write-Host "Done." -ForegroundColor Green

