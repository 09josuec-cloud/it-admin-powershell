<#
.SYNOPSIS
    Reports enabled Active Directory user accounts that have not signed in recently.

.DESCRIPTION
    Read only. This script makes no changes to Active Directory.

    It finds enabled user accounts whose last logon is older than the number of days
    you choose, plus enabled accounts that have never signed in, and exports the
    results to a CSV file for review before offboarding or cleanup.

    It uses the lastLogonTimestamp attribute, which replicates to every domain
    controller but can lag the real last logon by up to about 14 days. That makes it
    right for finding stale accounts, not for exact sign in times.

.PARAMETER DaysInactive
    Accounts with no logon in this many days are reported. Default is 90.

.PARAMETER SearchBase
    Optional OU to limit the search, for example "OU=Users,DC=contoso,DC=com".

.PARAMETER IncludeNeverLoggedOn
    Also report enabled accounts that have never signed in and are older than DaysInactive.

.PARAMETER OutputPath
    Where to save the CSV. Defaults to a timestamped file in the current folder.

.EXAMPLE
    .\Get-StaleADAccounts.ps1 -DaysInactive 60 -IncludeNeverLoggedOn

.NOTES
    Requires the ActiveDirectory module (RSAT) and read access to user objects.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 3650)]
    [int]$DaysInactive = 90,

    [string]$SearchBase,

    [switch]$IncludeNeverLoggedOn,

    [string]$OutputPath = (Join-Path -Path (Get-Location) -ChildPath ("StaleADAccounts_{0}.csv" -f (Get-Date -Format 'yyyyMMdd_HHmm')))
)

if (-not (Get-Module -ListAvailable -Name ActiveDirectory)) {
    Write-Error "The ActiveDirectory module was not found. Install RSAT: Active Directory tools and try again."
    exit 1
}
Import-Module ActiveDirectory -ErrorAction Stop

$cutoff = (Get-Date).AddDays(-$DaysInactive)
Write-Verbose "Looking for enabled users with no logon since $($cutoff.ToString('yyyy-MM-dd'))"

$properties = 'lastLogonTimestamp', 'whenCreated', 'Department', 'Title', 'Manager', 'EmailAddress', 'Description'
$query = @{
    Filter     = 'Enabled -eq $true'
    Properties = $properties
}
if ($SearchBase) { $query.SearchBase = $SearchBase }

$users = Get-ADUser @query

$results = foreach ($user in $users) {
    $lastLogon = if ($user.lastLogonTimestamp) { [DateTime]::FromFileTime($user.lastLogonTimestamp) } else { $null }

    $isStale = $lastLogon -and $lastLogon -lt $cutoff
    $isNeverUsed = $IncludeNeverLoggedOn -and -not $lastLogon -and $user.whenCreated -lt $cutoff

    if ($isStale -or $isNeverUsed) {
        $managerName = if ($user.Manager) { (Get-ADUser -Identity $user.Manager).Name } else { $null }

        [PSCustomObject]@{
            Name              = $user.Name
            SamAccountName    = $user.SamAccountName
            Email             = $user.EmailAddress
            Title             = $user.Title
            Department        = $user.Department
            Manager           = $managerName
            LastLogon         = if ($lastLogon) { $lastLogon.ToString('yyyy-MM-dd') } else { 'Never' }
            DaysSinceLogon    = if ($lastLogon) { [int]((Get-Date) - $lastLogon).TotalDays } else { $null }
            Created           = $user.whenCreated.ToString('yyyy-MM-dd')
            DistinguishedName = $user.DistinguishedName
        }
    }
}

$results = @($results | Sort-Object -Property @{ Expression = 'DaysSinceLogon'; Descending = $true }, Name)

if ($results.Count -eq 0) {
    Write-Host "No stale accounts found for a $DaysInactive day window." -ForegroundColor Green
    return
}

$results | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8

$neverCount = @($results | Where-Object { $_.LastLogon -eq 'Never' }).Count
Write-Host ("Found {0} account(s): {1} inactive for {2}+ days, {3} never signed in." -f $results.Count, ($results.Count - $neverCount), $DaysInactive, $neverCount) -ForegroundColor Yellow
Write-Host "Report saved to $OutputPath"
