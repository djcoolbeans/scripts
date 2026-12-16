# Pull all user mailboxes (add SharedMailbox if you want those too)
$mailboxes = Get-EXOMailbox -RecipientTypeDetails UserMailbox -ResultSize Unlimited `
  -Properties DisplayName,PrimarySmtpAddress

$results = foreach ($mbx in $mailboxes) {
  $calIdentity = "$($mbx.PrimarySmtpAddress):\Calendar"

  try {
    $perms = Get-MailboxFolderPermission -Identity $calIdentity -ErrorAction Stop

    foreach ($p in $perms) {
      # Normalize fields
      $grantee = $p.User.ToString()
      $rights  = ($p.AccessRights -join ",")

      # Some builds include SharingPermissionFlags; if not present, keep blank
      $flags = $null
      if ($p.PSObject.Properties.Name -contains "SharingPermissionFlags") {
        $flags = $p.SharingPermissionFlags
      }

      # Attempt to detect SMTP address if present in the grantee string
      $smtp = $null
      if ($grantee -match '([A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,})') {
        $smtp = $matches[1].ToLower()
      }

      [pscustomobject]@{
        Mailbox                = $mbx.PrimarySmtpAddress.ToString()
        DisplayName            = $mbx.DisplayName
        CalendarFolder         = $calIdentity
        FolderName             = $p.FolderName
        Grantee                = $grantee              # includes Default / Anonymous / explicit users
        SmtpDetected           = $smtp                 # helpful for spotting external addresses quickly
        AccessRights           = $rights               # AvailabilityOnly / LimitedDetails / Reviewer / etc.
        SharingPermissionFlags = $flags
      }
    }
  }
  catch {
    [pscustomobject]@{
      Mailbox                = $mbx.PrimarySmtpAddress.ToString()
      DisplayName            = $mbx.DisplayName
      CalendarFolder         = $calIdentity
      FolderName             = $null
      Grantee                = $null
      SmtpDetected           = $null
      AccessRights           = $null
      SharingPermissionFlags = $null
    }
  }
}

# Export everything
$results | Export-Csv .\CalendarPermissions_ALL.csv -NoTypeInformation -Encoding UTF8

# Optional: quick view for a specific mailbox (example user)
$results | Where-Object { $_.Mailbox -eq "user@example.com" } |
  Sort-Object Grantee | Format-Table -AutoSize
