
# Function to convert custom date format to DateTime
function Convert-CustomDate {
    param (
        [string]$CustomDate
    )
    
    if ($CustomDate -eq 'now') {
        return Get-Date
    } else {
        try {
            return [datetime]::ParseExact($CustomDate, 'MM/dd/yyyy-HH:mm:ss', $null)
        } catch {
            Write-Error "Invalid date format. Please use 'MM/DD/YYYY-HH:MM:SS' or 'now'."
            exit
        }
    }
}

# Prompt user for the start time
$StartTimeInput = Read-Host "Enter the start time (in format 'MM/DD/YYYY-HH:MM:SS')"
$StartDate = Convert-CustomDate $StartTimeInput

# Prompt user for the end time
$EndTimeInput = Read-Host "Enter the end time (in format 'MM/DD/YYYY-HH:MM:SS' or 'now' for current time)"
$EndDate = Convert-CustomDate $EndTimeInput

# Define your domain to filter outbound messages
$Domain = "yourdomain.com" # Replace with your actual domain

# Run Get-MessageTrace for messages sent from your domain in the specified time range
$OutboundMessages = Get-MessageTrace -StartDate $StartDate -EndDate $EndDate | Where-Object {
    $_.SenderAddress -like "*@$Domain" -and $_.RecipientAddress -notlike "*@$Domain"
}

# Display the results
if ($OutboundMessages) {
    Write-Output "Outbound Messages to External Recipients from $StartDate to $EndDate :"
    $OutboundMessages | Format-Table -Property Received, SenderAddress, RecipientAddress, Subject, Status
} else {
    Write-Output "No outbound messages to external recipients found between $StartDate and $EndDate."
}


