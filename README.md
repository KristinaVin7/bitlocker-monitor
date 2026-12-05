# BitLocker Monitor

A small read-only Windows PowerShell/WPF desktop utility for tracking BitLocker **decryption** progress on drives with letters. It queries `Get-BitLockerVolume` in a worker runspace, shows progress per drive and estimates remaining time from recent samples.

## Requirements

- Windows 11 with the BitLocker PowerShell module and WPF
- Windows PowerShell 5.1 (STA); administrator rights may be needed to read BitLocker status

## Run

```powershell
powershell.exe -NoProfile -STA -File .\BitLocker-Monitor-GUI.ps1 -IntervalSeconds 10
```

The refresh interval is configurable from 3 to 120 seconds. The interface is currently in Russian. The script does not change BitLocker settings or retrieve recovery keys. ETA is approximate and depends on observed progress. The percentage shown is decryption progress, not the percentage encrypted.

## Status

Development preview. Source reviewed, but Windows/WPF execution has not been validated in this preparation environment. Test on a Windows machine before releasing. Known areas for improvement: removable-drive card refresh, status transitions, accessibility, localization and unit tests for the ETA algorithm.

Please do not include recovery keys, device names, or sensitive screenshots in issue reports.
