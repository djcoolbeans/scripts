$recipient = Read-Host "Address?"
$startDateInput = Read-Host "Start time? (yyyy-MM-ddTHH:mm:ss)"
$endDateInput = Read-Host "End time? ('now' for current time)"

$startDate = [datetime]::ParseExact($startDateInput, "yyyy-MM-ddTHH:mm:ss", $null)

if ($endDateInput -eq "now") {
    $endDate = Get-Date
} else {
    $endDate = [datetime]::ParseExact($endDateInput, "yyyy-MM-ddTHH:mm:ss", $null)
}

$currentEndDate = Get-Date
$results = Get-MessageTrace -RecipientAddress $recipient -StartDate $startDate -EndDate $currentEndDate

$resultCount = $results.Count

Write-Output "$resultCount total messages found for $recipient from $startDate to $currentEndDate"

$results | Format-Table Received, SenderAddress, RecipientAddress, Subject, Status -AutoSize

