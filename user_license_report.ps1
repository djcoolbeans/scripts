# Define the license SKUs for F1, F3, and E3
$licenseSkus = @("F1", "F3", "E3")

# Get all active users
$users = Get-MgUser -Filter "accountEnabled eq true" -Property DisplayName, UserPrincipalName, AssignedLicenses

# Create an empty array to hold the user details
$filteredUsers = @()

# Loop through each user and check their assigned licenses
foreach ($user in $users) {
    # Get the SKU part number for each assigned license
    $licenses = $user.AssignedLicenses | ForEach-Object { $_.SkuPartNumber }
    
    # Check if any of the assigned licenses match F1, F3, or E3
    foreach ($license in $licenseSkus) {
        if ($licenses -contains $license) {
            # Add the user to the filtered list if they have a matching license
            $filteredUsers += [pscustomobject]@{
                DisplayName       = $user.DisplayName
                UserPrincipalName = $user.UserPrincipalName
                License           = $license
            }
        }
    }
}

# Export the filtered users to a CSV file
$filteredUsers | Export-Csv -Path "active_users_report.csv" -NoTypeInformation

Write-Host "CSV report generated: active_users_report.csv"
