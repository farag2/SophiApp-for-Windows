<#
	.SYNOPSIS
	Download the latest SophiApp for Windows version

	.DESCRIPTION
	SophiApp for Windows is one file. It is saved to the "SophiApp" folder in the Downloads folder: the app keeps its license and logs next to itself
	If the folder already exists, only the app is replaced

	.EXAMPLE
	iwr https://app.sophia.team -useb | iex

	.NOTES
	Current user
#>

Clear-Host

if ($PSVersionTable.PSVersion.Major -eq 5)
{
	# Progress bar can significantly impact cmdlet performance
	# https://github.com/PowerShell/PowerShell/issues/2138
	$Script:ProgressPreference = "SilentlyContinue"

	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
}

# SophiApp for Windows has no Arm version
if ((Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_Processor | Select-Object -First 1).Architecture -eq 12)
{
	Write-Warning -Message "SophiApp for Windows doesn't support Arm processors. Use Sophia Script for Windows instead: https://github.com/farag2/Sophia-Script-for-Windows"

	Write-Verbose -Message "https://t.me/sophia_chat" -Verbose
	Write-Verbose -Message "https://discord.gg/sSryhaEv79" -Verbose

	# Stop silently: "exit" would close the console
	throw [System.Management.Automation.PipelineStoppedException]::new()
}

$ProductName = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name ProductName
$BuildNumber = [int](Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_OperatingSystem).BuildNumber

# Windows 11 26H2 and higher, or Windows 11 Enterprise LTSC 2024
if (-not (($BuildNumber -ge 26300) -or (($BuildNumber -eq 26100) -and ($ProductName -match "LTSC 2024"))))
{
	Write-Warning -Message "SophiApp for Windows supports Windows 11 26H2 and higher, and Windows 11 Enterprise LTSC 2024. Update your Windows and try again."

	# Check for updates
	& "$env:SystemRoot\System32\UsoClient.exe" StartInteractiveScan

	# Open the "Windows Update" page
	Start-Process -FilePath "ms-settings:windowsupdate"

	Write-Verbose -Message "https://t.me/sophia_chat" -Verbose
	Write-Verbose -Message "https://discord.gg/sSryhaEv79" -Verbose

	# Stop silently: "exit" would close the console
	throw [System.Management.Automation.PipelineStoppedException]::new()
}

$DownloadsFolder = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{374DE290-123F-4565-9164-39C4925E467B}"
$AppFolder       = "$DownloadsFolder\SophiApp"

# Windows doesn't replace a file of a running app
if (Get-Process -Name SophiApp2 -ErrorAction Ignore)
{
	Write-Warning -Message "SophiApp for Windows is running. Close it and try again."

	# Stop silently: "exit" would close the console
	throw [System.Management.Automation.PipelineStoppedException]::new()
}

if (-not (Test-Path -Path $AppFolder))
{
	New-Item -Path $AppFolder -ItemType Directory -Force | Out-Null
}

try
{
	# https://github.com/farag2/SophiApp-for-Windows/blob/main/SophiApp_Releases.json
	$Parameters = @{
		Uri             = "https://raw.githubusercontent.com/farag2/SophiApp-for-Windows/main/SophiApp_Releases.json"
		UseBasicParsing = $true
		Verbose         = $true
		ErrorAction     = "Stop"
	}
	$LatestRelease = (Invoke-RestMethod @Parameters).SophiApp_release

	# The file gets its name only when it is downloaded completely, so a lost connection doesn't damage the app that is already there
	$Parameters = @{
		Uri             = "https://github.com/farag2/SophiApp-for-Windows/releases/download/$LatestRelease/SophiApp2.exe"
		OutFile         = "$AppFolder\SophiApp2.exe.download"
		UseBasicParsing = $true
		Verbose         = $true
		ErrorAction     = "Stop"
	}
	Invoke-WebRequest @Parameters

	Move-Item -Path "$AppFolder\SophiApp2.exe.download" -Destination "$AppFolder\SophiApp2.exe" -Force -ErrorAction Stop
}
catch
{
	# 0 if there was no answer at all
	$StatusCode = [int]$_.Exception.Response.StatusCode

	Write-Information -MessageData "" -InformationAction Continue

	if ($StatusCode -eq 404)
	{
		# The site has answered: there is no such file
		Write-Warning -Message "SophiApp for Windows $LatestRelease isn't released yet. Follow the news: https://t.me/sophianews"
	}
	elseif ($_.Exception -is [System.IO.IOException] -or $_.Exception -is [System.UnauthorizedAccessException])
	{
		Write-Warning -Message "Cannot save the app to `"$AppFolder`". $($_.Exception.Message)"
	}
	else
	{
		Write-Warning -Message "$($Parameters.Uri) is unreachable. Please check Internet connection or change your DNS servers."
		Write-Information -MessageData "" -InformationAction Continue

		$InterfaceIndex = (Find-NetRoute -RemoteIPAddress "1.1.1.1" -ErrorAction Ignore | Select-Object -First 1).InterfaceIndex
		if ($InterfaceIndex)
		{
			$DNS = (Get-DnsClientServerAddress -InterfaceIndex $InterfaceIndex -AddressFamily IPv4).ServerAddresses
			Write-Warning -Message "You're using $($DNS -join ', ') DNS servers"
		}
	}

	Write-Verbose -Message "https://t.me/sophia_chat" -Verbose
	Write-Verbose -Message "https://discord.gg/sSryhaEv79" -Verbose

	Remove-Item -Path "$AppFolder\SophiApp2.exe.download" -Force -ErrorAction Ignore

	# Remove the folder if nothing was saved to it
	if (-not (Get-ChildItem -Path $AppFolder -Force))
	{
		Remove-Item -Path $AppFolder -Force
	}

	# Stop silently: "exit" would close the console
	throw [System.Management.Automation.PipelineStoppedException]::new()
}

Write-Information -MessageData "" -InformationAction Continue
Write-Verbose -Message "SophiApp for Windows $LatestRelease was saved to `"$AppFolder`"" -Verbose

Invoke-Item -Path $AppFolder
Set-Location -Path $AppFolder
