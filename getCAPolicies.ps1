$out = "$HOME/Desktop/ca-export"
New-Item -ItemType Directory -Force -Path $out | Out-Null

Get-MgIdentityConditionalAccessPolicy -All |
  ConvertTo-Json -Depth 20 | Set-Content "$out/ca-policies.json"

Get-MgIdentityConditionalAccessNamedLocation -All |
  ConvertTo-Json -Depth 20 | Set-Content "$out/named-locations.json"

Get-MgPolicyAuthenticationMethodPolicy |
  ConvertTo-Json -Depth 20 | Set-Content "$out/auth-methods.json"

Get-MgPolicyCrossTenantAccessPolicyDefault |
  ConvertTo-Json -Depth 20 | Set-Content "$out/xtap-default.json"
