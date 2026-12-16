Import-Csv "./users.csv" | ForEach-Object {
    Set-Mailbox -Identity $_.email -HiddenFromAddressListsEnabled $true
}
