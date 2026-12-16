Get-DistributionGroup |
Where-Object {
    $_.ModerationEnabled -eq $true -or
    $_.MemberJoinRestriction -ne "Closed" -or
    $_.RequireSenderAuthenticationEnabled -eq $false -or
    $_.AcceptMessagesOnlyFrom.Count -gt 0 -or
    $_.AcceptMessagesOnlyFromDLMembers.Count -gt 0
} |
Format-List Name,
    ModerationEnabled,
    ModeratedBy,
    BypassModerationFromSendersOrMembers,
    MemberJoinRestriction,
    MemberDepartRestriction,
    RequireSenderAuthenticationEnabled,
    AcceptMessagesOnlyFrom,
    AcceptMessagesOnlyFromDLMembers
