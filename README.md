# IT Admin PowerShell

PowerShell scripts for everyday IT administration: Active Directory, endpoints, and account lifecycle. Each script is built to be safe to run in a real environment, with read only reports by default and clear notes on what it needs.

I build these with AI assisted development (Claude): I define what the script needs to do from real support work, review the logic, test it, and document it.

## Scripts

| Script | What it does | Changes anything? |
| --- | --- | --- |
| [Get-StaleADAccounts.ps1](Get-StaleADAccounts.ps1) | Finds enabled user accounts with no sign in for a set number of days (and optionally ones that never signed in), then exports a CSV with title, department, and manager for offboarding review | No, read only |

## Get-StaleADAccounts.ps1

Stale accounts are a common security gap: people leave, change roles, or never use an account, and it stays enabled. This report gives IT a list to review with managers before disabling anything.

```powershell
# Accounts with no sign in for 90 days (default)
.\Get-StaleADAccounts.ps1

# 60 days, include accounts that never signed in, limit to one OU
.\Get-StaleADAccounts.ps1 -DaysInactive 60 -IncludeNeverLoggedOn -SearchBase "OU=Users,DC=contoso,DC=com"
```

Example output:

```
Found 2 account(s): 1 inactive for 90+ days, 1 never signed in.
Report saved to C:\Reports\StaleADAccounts_20261217_0930.csv
```

**Notes**

- Uses `lastLogonTimestamp`, which replicates to all domain controllers but can lag real sign ins by up to about 14 days. Good for finding stale accounts, not for exact sign in times.
- Skips new accounts that have not signed in yet, so new hires are not flagged.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7
- ActiveDirectory module (RSAT: Active Directory tools)
- Read access to user objects in AD

## Coming next

- BitLocker status report across domain computers
- New hire account setup from a CSV (with a `-WhatIf` dry run)
- Group membership audit for a user or security group
