<#
cmit-drmm-improved-web-monitor.ps1
pellis@cmitsolutions.com
2026-11-03-001

Improved web monitor with 404 detection capabilities
This is specifically to see if the site is up or not
The Datto script has a lot of false positives when a site rejects the request, even though the site is functional
Checking it multiple times usually produces at least one success.
On Successful response we abort and log it as the site being up.
We can also log other statuses:
404 Response
429 Rate Limited (only when TreatRateLimitAsUp = true)
Text not matched (sometimes if the page changes)
No Response

Changelog:
2026-11-03-001 - Added optional TreatRateLimitAsUp variable. When "true", an HTTP 429
                 (e.g. Envoy "local_rate_limited") is treated as the site being up, and
                 Retry-After is honored between attempts (capped at 60s).
                 When unset/blank/false, 429 is handled as before (SiteDown).
               - Defaults for Retries/RetryDelay/Timeout if a variable is blank
               - Log actual HTTP status code / error message on failures
               - Enable TLS 1.2 without disabling other protocols
2025-12-04-001 - Removed icons from outputs
#>

# Enable TLS 1.2 (adds to existing protocols rather than replacing them)
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

# Define variables
$Url          = $env:URL
$ExpectedText = $env:ExpectedText
$MaxRetries   = if ($env:Retries)    { [int]$env:Retries }    else { 4 }
$RetryDelay   = if ($env:RetryDelay) { [int]$env:RetryDelay } else { 20 }
$Timeout      = if ($env:Timeout)    { [int]$env:Timeout }    else { 20 }

# Opt-in only: anything other than "true" (including unset) keeps legacy behavior
$TreatRateLimitAsUp = ($env:TreatRateLimitAsUp -eq 'true')
$MaxRateLimitWait   = 60

#Testing vars
#$Url = "https://testing.example.com"       # Replace with your target URL
#$ExpectedText = "Helpdesk"                 # Replace with the text you want to check
#$MaxRetries = 4
#$RetryDelay = 20
#$Timeout = 20
#$TreatRateLimitAsUp = $true

#Fixed Vars
$Attempt = 0
$Status = "Unknown"

while ($Attempt -lt $MaxRetries) {
    $Attempt++
    $WaitSeconds = $RetryDelay
    try {
        # Attempt to get the web page content
        $Response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $Timeout -ErrorAction Stop
        if ($Response.StatusCode -eq 200) {
            if ($Response.Content -match $ExpectedText) {
                Write-Host "Success: Expected text found on attempt $Attempt."
                $Status = "Success"
                break
            } else {
                Write-Host "Website responded but expected text not found (Attempt $Attempt)."
                $Status = "TextNotFound"
            }
        } else {
            Write-Host "Website responded with HTTP $($Response.StatusCode) (Attempt $Attempt)."
        }
    } catch {
        $HttpResponse = $_.Exception.Response
        $StatusCode   = if ($HttpResponse) { [int]$HttpResponse.StatusCode } else { $null }

        if ($StatusCode -eq 404) {
            Write-Host "404 Not Found (Attempt $Attempt)."
            $Status = "NotFound"
        } elseif ($StatusCode -eq 429 -and $TreatRateLimitAsUp) {
            Write-Host "429 Rate Limited - site is responding but throttling this probe (Attempt $Attempt)."
            $Status = "RateLimited"
            # Honor Retry-After (seconds) if it's longer than our normal delay, capped
            try {
                $RetryAfter = 0
                if ([int]::TryParse([string]$HttpResponse.Headers['Retry-After'], [ref]$RetryAfter) -and $RetryAfter -gt $WaitSeconds) {
                    $WaitSeconds = [math]::Min($RetryAfter, $MaxRateLimitWait)
                }
            } catch { }
        } elseif ($StatusCode) {
            Write-Host "Website not responding - HTTP $StatusCode (Attempt $Attempt)."
            $Status = "SiteDown"
        } else {
            Write-Host "Website not responding - $($_.Exception.Message) (Attempt $Attempt)."
            $Status = "SiteDown"
        }
    }

    if ($Attempt -lt $MaxRetries) {
        Start-Sleep -Seconds $WaitSeconds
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
    "RateLimited" {
        Write-Host '<-Start Result->'
        Write-Host "Final Result: Website is up but rate limited this probe (HTTP 429). Treated as up."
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