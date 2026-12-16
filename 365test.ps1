# Connect to Microsoft Graph with sufficient permissions to manage app roles
Connect-MgGraph -Scopes "Application.ReadWrite.All", "Directory.ReadWrite.All"

# Variables - replace with your Logic App managed identity name
$logicAppName = “365access-review”

# Get Logic App Managed Identity Service Principal
$logicAppSp = Get-MgServicePrincipal -Filter "displayName eq '$logicAppName'"

if (-not $logicAppSp) {
    Write-Error "Logic App Managed Identity service principal not found."
    exit
}

# Microsoft Graph App (fixed appId)
$graphApp = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"

if (-not $graphApp) {
    Write-Error "Microsoft Graph service principal not found."
    exit
}

# Permissions to assign
$permissionsToAdd = @("Directory.Read.All", "User.Read.All")

foreach ($perm in $permissionsToAdd) {
    $appRole = $graphApp.AppRoles | Where-Object { $_.Value -eq $perm -and $_.IsEnabled -eq $true }
    if (-not $appRole) {
        Write-Warning "AppRole $perm not found or not enabled."
        continue
    }

    # Check if already assigned
    $existingAssignment = Get-MgServicePrincipalAppRoleAssignment -ServicePrincipalId $logicAppSp.Id | Where-Object { $_.AppRoleId -eq $appRole.Id }
    if ($existingAssignment) {
        Write-Output "Permission $perm already assigned."
        continue
    }

    # Assign permission
    New-MgServicePrincipalAppRoleAssignment -ServicePrincipalId $logicAppSp.Id `
        -PrincipalId $logicAppSp.Id `
        -ResourceId $graphApp.Id `
        -AppRoleId $appRole.Id

    Write-Output "Assigned $perm permission."
}

Write-Output "Permissions assignment completed."

# Optional: Disconnect the Graph session
Disconnect-MgGraph
