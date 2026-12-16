# Install the Microsoft Graph PowerShell module if not already installed
if (-not (Get-Module -ListAvailable -Name Microsoft.Graph)) {
    Install-Module -Name Microsoft.Graph -Scope CurrentUser -Force
}

# Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.Read.All", "Group.Read.All", "Directory.Read.All", "Policy.Read.All"

# Define the Group Object ID
$groupId = Read-Host -Prompt "Enter the Group Object ID"

# Retrieve Group Information
$group = Get-MgGroup -GroupId $groupId

# Retrieve Conditional Access Policies affecting the group
$caPolicies = Get-MgIdentityConditionalAccessPolicy | Where-Object { $_.Conditions.Users.IncludeGroups -contains $groupId }

# Retrieve Device Compliance Policies affecting the group
$deviceCompliancePolicies = Get-MgDeviceManagementDeviceCompliancePolicy | Where-Object { $_.Assignments -contains $groupId }

# Retrieve App Protection Policies affecting the group
$appProtectionPolicies = Get-MgDeviceAppManagementManagedAppPolicy | Where-Object { $_.Assignments -contains $groupId }

# Retrieve Intune Configuration Profiles affecting the group
$intuneConfigProfiles = Get-MgDeviceManagementDeviceConfiguration | Where-Object { $_.Assignments -contains $groupId }

# Retrieve Role Assignments affecting the group
$roleAssignments = Get-MgRoleManagementDirectoryRoleAssignment | Where-Object { $_.PrincipalId -eq $groupId }

# Output Results
Write-Output "Group Information:"
Write-Output $group

Write-Output "Conditional Access Policies affecting the group:"
Write-Output $caPolicies

Write-Output "Device Compliance Policies affecting the group:"
Write-Output $deviceCompliancePolicies

Write-Output "App Protection Policies affecting the group:"
Write-Output $appProtectionPolicies

Write-Output "Intune Configuration Profiles affecting the group:"
Write-Output $intuneConfigProfiles

Write-Output "Role Assignments affecting the group:"
Write-Output $roleAssignments


