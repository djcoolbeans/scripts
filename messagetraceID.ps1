$recipient = Read-Host "Enter the recipient email address"
$startDateInput = Read-Host "Enter start date (yyyy-MM-ddTHH:mm:ss)"
$endDateInput = Read-Host "Enter end date (yyyy-MM-ddTHH:mm:ss)"

$startDate = [datetime]::ParseExact($startDateInput, "yyyy-MM-ddTHH:mm:ss", $null)
$endDate = [datetime]::ParseExact($endDateInput, "yyyy-MM-ddTHH:mm:ss", $null)

# Retrieve messages for the recipient in the specified time frame
$messages = Get-MessageTrace -RecipientAddress $recipient -StartDate $startDate -EndDate $endDate
$messages | Format-Table Received, Subject, Status, MessageTraceId

