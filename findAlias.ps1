$alias = Read-Host "Enter the alias (email address) you want to search for"

# Search across mailboxes
$results = Get-Recipient -ResultSize Unlimited | Where-Object {
    $_.EmailAddresses -match $alias
}

if ($results) {
    $results | Select-Object Name, RecipientType, PrimarySmtpAddress, EmailAddresses
} else {
    Write-Host "No matching alias found." -ForegroundColor Yellow
}

