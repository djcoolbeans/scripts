# run as ./gpoMapping.ps1 -GroupObjectId "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Install modules if not present
$modules = @(
    "Microsoft.Graph.Authentication",
    "Microsoft.Graph.Groups",
    "Microsoft.Graph.DeviceManagement",
    "Microsoft.Graph.DeviceManagement.Enrollment",
    "Microsoft.Graph.Identity.SignIns"
)

foreach ($m in $modules) {
    if (-not (Get-Module -ListAvailable -Name $m)) {
        Install-Module $m -Scope CurrentUser -Force
    }
    Import-Module $m
}

# Connect to Graph with broad read scopes
Connect-MgGraph -Scopes `
    "Group.Read.All",
    "DeviceManagementConfiguration.Read.All",
    "DeviceManagementApps.Read.All",
    "Policy.Read.All",
    "Policy.Read.ConditionalAccess"

$results = @()

Write-Host "🔎 Checking group $GroupObjectId ..."

# Device Configurations
$deviceConfigs = Get-MgDeviceManagementDeviceConfiguration -All
foreach ($config in $deviceConfigs) {
    $assignments = Get-MgDeviceManagementDeviceConfigurationAssignment -DeviceConfigurationId $config.Id -All
    foreach ($a in $assignments) {
        if ($a.Target.GroupId -eq $GroupObjectId) {
            $includeOrExclude = if ($a.Target.'@odata.type' -like "*exclusion*") { "Exclude" } else { "Include" }
            $results += [pscustomobject]@{
                PolicyName = $config.DisplayName
                PolicyType = "Device Configuration"
                Assignment = $includeOrExclude
            }
        }
    }
}

# Compliance Policies
$compliancePolicies = Get-MgDeviceManagementDeviceCompliancePolicy -All
foreach ($policy in $compliancePolicies) {
    $assignments = Get-MgDeviceManagementDeviceCompliancePolicyAssignment -DeviceCompliancePolicyId $policy.Id -All
    foreach ($a in $assignments) {
        if ($a.Target.GroupId -eq $GroupObjectId) {
            $includeOrExclude = if ($a.Target.'@odata.type' -like "*exclusion*") { "Exclude" } else { "Include" }
            $results += [pscustomobject]@{
                PolicyName = $policy.DisplayName
                PolicyType = "Compliance Policy"
                Assignment = $includeOrExclude
            }
        }
    }
}

# App Configuration Policies
$appConfigs = Get-MgDeviceAppManagementMobileAppConfiguration -All
foreach ($policy in $appConfigs) {
    $assignments = Get-MgDeviceAppManagementMobileAppConfigurationAssignment -ManagedDeviceMobileAppConfigurationId $policy.Id -All
    foreach ($a in $assignments) {
        if ($a.Target.GroupId -eq $GroupObjectId) {
            $includeOrExclude = if ($a.Target.'@odata.type' -like "*exclusion*") { "Exclude" } else { "Include" }
            $results += [pscustomobject]@{
                PolicyName = $policy.DisplayName
                PolicyType = "App Configuration"
                Assignment = $includeOrExclude
            }
        }
    }
}

# App Protection Policies
$appProtections = Get-MgDeviceAppManagementIosManagedAppProtection -All
$appProtections += Get-MgDeviceAppManagementAndroidManagedAppProtection -All
foreach ($policy in $appProtections) {
    $assignments = Get-MgDeviceAppManagementTargetedManagedAppPolicyAssignment -TargetedManagedAppPolicyId $policy.Id -All
    foreach ($a in $assignments) {
        if ($a.Target.GroupId -eq $GroupObjectId) {
            $includeOrExclude = if ($a.Target.'@odata.type' -like "*exclusion*") { "Exclude" } else { "Include" }
            $results += [pscustomobject]@{
                PolicyName = $policy.DisplayName
                PolicyType = "App Protection"
                Assignment = $includeOrExclude
            }
        }
    }
}

# Conditional Access Policies
$caPolicies = Get-MgIdentityConditionalAccessPolicy -All
foreach ($policy in $caPolicies) {
    if ($policy.Conditions.Users.IncludeGroups -contains $GroupObjectId) {
        $results += [pscustomobject]@{
            PolicyName = $policy.DisplayName
            PolicyType = "Conditional Access"
            Assignment = "Include"
        }
    }
    if ($policy.Conditions.Users.ExcludeGroups -contains $GroupObjectId) {
        $results += [pscustomobject]@{
            PolicyName = $policy.DisplayName
            PolicyType = "Conditional Access"
            Assignment = "Exclude"
        }
    }
}

# Export Results
if ($results.Count -gt 0) {
    $results | Sort-Object PolicyType, PolicyName | Export-Csv -Path $OutputFile -NoTypeInformation -Force
    Write-Host "✅ Results exported to $OutputFile"
} else {
    Write-Host "⚠️ No policies found targeting this group."
}

