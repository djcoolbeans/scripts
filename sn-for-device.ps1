$deviceId = "00000000-0000-0000-0000-000000000000"
$autopilotRecord = Get-MgDeviceManagementWindowsAutopilotDeviceIdentity -Filter "azureActiveDirectoryDeviceId eq '$deviceId'"

