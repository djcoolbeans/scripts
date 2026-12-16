$userToOffboard = "user@example.com"
$CustomerDefaultDomainname = "yourtenant.onmicrosoft.com"

# Install necessary modules
Install-Module Microsoft.Graph
Install-Module ExchangeOnlineManagement

# Set Execution Policy (win only)
# Set-ExecutionPolicy -ExecutionPolicy Unrestricted -Scope CurrentUser

# Import Microsoft Graph module for authentication
Import-Module Microsoft.Graph.Authentication

# Logging in to Entra
Write-Host "Logging into Entra." -ForegroundColor Green
Connect-MgGraph -Scopes "User.ReadWrite.All"

# Connecting to Exchange Online
Write-Host "Connecting to Exchange Online" -ForegroundColor Green
Connect-ExchangeOnline

# Remove user from Azure AD Groups
Write-Host "Removing user from Azure AD Groups" -ForegroundColor Green
$MemberID = (Get-MgUser -UserId $userToOffboard).Id  # **Changed from 'ObjectId' to 'Id'**
Get-MgUserMemberOf -UserId $MemberID | Where-Object { $_.OdataType -eq "#microsoft.graph.group" } | ForEach-Object {
    Write-Host "    Removing user from $($_.DisplayName)" -ForegroundColor Green  # **Changed 'displayname' to 'DisplayName'**
    Remove-MgGroupMember -GroupId $_.Id -UserId $MemberID  # **Changed 'Remove-AzureADGroupMember' to 'Remove-MgGroupMember' and 'ObjectID' to 'Id'**
}

# Remove user from Unified Groups and Teams
Write-Host "Removing user from Unified Groups and Teams" -ForegroundColor Green
$OffboardingDN = (Get-Mailbox -Identity $userToOffboard -IncludeInactiveMailbox).DistinguishedName
Get-Recipient -Filter "Members -eq '$OffboardingDN'" -RecipientTypeDetails 'GroupMailbox' | ForEach-Object {
    Write-Host "    Removing user from $($_.Name)" -ForegroundColor Green  # **Changed 'name' to 'Name'**
    Remove-UnifiedGroupLinks -Identity $_.ExternalDirectoryObjectId -Links $userToOffboard -LinkType Member -Confirm:$false
}

# Remove user from Distribution Groups
Write-Host "Removing user from Distribution Groups" -ForegroundColor Green
Get-Recipient -Filter "Members -eq '$OffboardingDN'" | ForEach-Object {
    Write-Host "    Removing user from $($_.Name)" -ForegroundColor Green  # **Changed 'name' to 'Name'**
    Remove-DistributionGroupMember -Identity $_.ExternalDirectoryObjectId -Member $userToOffboard -BypassSecurityGroupManagerCheck -Confirm:$false
}

# Set mailbox to Shared Mailbox
Write-Host "Setting mailbox to Shared Mailbox" -ForegroundColor Green
Set-Mailbox $userToOffboard -Type Shared

# Hiding user from GAL
Write-Host "Hiding user from GAL" -ForegroundColor Green
Set-Mailbox $userToOffboard -HiddenFromAddressListsEnabled $true

# Removing License from user
Write-Host "Removing License from user." -ForegroundColor Green
$AssignedLicensesTable = Get-MgUserLicenseDetail -UserId $userToOffboard | Select-Object @{Name = "License"; Expression = { $_.SkuPartNumber }}  # **Changed 'Get-MgUser -UserID' to 'Get-MgUserLicenseDetail' and adjusted property names**
if ($AssignedLicensesTable) {
    $body = @{
        addLicenses    = @()
        removeLicenses = @($AssignedLicensesTable.SkuId)  # **Changed 'skuid' to 'SkuId'**
    }
    Set-AzureADUserLicense -ObjectId $userToOffboard -AssignedLicenses $body
}
Write-Host "Removed licenses:"
$AssignedLicensesTable

