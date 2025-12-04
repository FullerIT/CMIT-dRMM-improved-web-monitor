<#
cmit-drmm-improved-web-monitor.ps1
pellis@cmitsolutions.com
2025-12-04-001

Improved web monitor with 404 detection capabilities
This is specifically to see if the site is up or not
The Datto script has a lot of false positives when a site rejects the request, even though the site is functional
Checking it multiple times usually produces at least one success.
On Successful response we abort and log it as the site being up.
We can also log other statuses:
404 Response
Text not matched (sometimes if the page changes)
No Response

Changelog: Removed icons from outputs

#>

# Define variables
$Url = $env:URL
$ExpectedText = $env:ExpectedText
$MaxRetries = $env:Retries
$RetryDelay = $env:RetryDelay
$Timeout = $env:Timeout

#Testing vars
#$Url = "https://testing.example.com"       # Replace with your target URL
#$ExpectedText = "Helpdesk"                     # Replace with the text you want to check
#$MaxRetries = 4
#$RetryDelay = 20
#$Timeout = 20

#Fixed Vars
$Attempt = 0
$Status = "Unknown"

while ($Attempt -lt $MaxRetries) {
    $Attempt++
    try {
        # Attempt to get the web page content
        $Response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $Timeout
        if ($Response.StatusCode -eq 200) {
            if ($Response.Content -match $ExpectedText) {
                Write-Host "Success: Expected text found on attempt $Attempt."
                $Status = "Success"
                break
            } else {
                Write-Host "Website responded but expected text not found (Attempt $Attempt)."
                $Status = "TextNotFound"
            }
        }
    } catch {
        # Check if the exception has a response with a status code
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode -eq 404) {
            Write-Host "404 Not Found (Attempt $Attempt)."
            $Status = "NotFound"
        } else {
            Write-Host "Website not responding (Attempt $Attempt)."
            $Status = "SiteDown"
        }
    }

    if ($Attempt -lt $MaxRetries) {
        Start-Sleep -Seconds $RetryDelay
    }
}

# Final decision block
switch ($Status) {
    "Success" {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: Success. Exiting with code 0."
        Write-Host '<-End Result->'
        #exit 0
    }
    "TextNotFound" {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: Website responded but expected text was not found after $MaxRetries attempts."
        Write-Host '<-End Result->'
        #exit 1
    }
    "NotFound" {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: 404 Not Found after $MaxRetries attempts."
        Write-Host '<-End Result->'
        #exit 1
    }
    "SiteDown" {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: Website did not respond after $MaxRetries attempts."
        Write-Host '<-End Result->'
        #exit 1
    }
    Default {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: Unknown error occurred."
        Write-Host '<-End Result->'
        #exit 1
    }
}
