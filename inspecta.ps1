
# inspecta v3
# Windows PowerShell 5.1
# Single-file Minecraft moderation inspection utility

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

[System.Windows.Forms.Application]::EnableVisualStyles()

$script:BasePath = Join-Path $env:APPDATA ".minecraft"
$script:White = [System.Drawing.Color]::White
$script:Dark = [System.Drawing.Color]::FromArgb(35,35,35)
$script:Green = [System.Drawing.Color]::FromArgb(220,245,225)
$script:Red = [System.Drawing.Color]::FromArgb(255,225,225)
$script:Gray = [System.Drawing.Color]::FromArgb(240,240,240)

function Get-HashValue($Path) {
    try {
        return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    } catch {
        return "Unavailable"
    }
}

function Get-MinecraftRoot {
    $path = Join-Path $env:APPDATA ".minecraft"
    if (Test-Path -LiteralPath $path) { return $path }
    return $null
}

function Show-Details($Item) {
    if ($null -eq $Item) { return }

    $details = @()
    foreach ($property in $Item.PSObject.Properties) {
        $details += "$($property.Name): $($property.Value)"
    }

    [System.Windows.Forms.MessageBox]::Show(
        ($details -join "`r`n"),
        "inspecta - details",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
}

function Set-Grid($Grid, $Rows) {
    $Grid.DataSource = $null
    $Grid.DataSource = @($Rows)
    $Grid.ClearSelection()
}

function New-Grid {
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Dock = "Fill"
    $grid.ReadOnly = $true
    $grid.AllowUserToAddRows = $false
    $grid.AllowUserToDeleteRows = $false
    $grid.AutoSizeColumnsMode = "Fill"
    $grid.SelectionMode = "FullRowSelect"
    $grid.MultiSelect = $false
    $grid.RowHeadersVisible = $false
    $grid.BackgroundColor = [System.Drawing.Color]::White
    $grid.BorderStyle = "None"
    $grid.EnableHeadersVisualStyles = $false
    $grid.ColumnHeadersDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(245,245,245)
    $grid.ColumnHeadersDefaultCellStyle.ForeColor = $script:Dark
    $grid.DefaultCellStyle.SelectionBackColor = [System.Drawing.Color]::FromArgb(220,235,250)
    $grid.DefaultCellStyle.SelectionForeColor = $script:Dark
    $grid.Font = New-Object System.Drawing.Font("Segoe UI", 9)

    $grid.add_CellDoubleClick({
        if ($this.CurrentRow -and $this.CurrentRow.DataBoundItem) {
            Show-Details $this.CurrentRow.DataBoundItem
        }
    })

    $grid.add_RowPrePaint({
        param($sender, $e)
        try {
            $row = $sender.Rows[$e.RowIndex]
            if ($row.DataBoundItem -and $row.DataBoundItem.PSObject.Properties["Status"]) {
                $status = [string]$row.DataBoundItem.Status
                if ($status -eq "metadata found") {
                    $row.DefaultCellStyle.BackColor = $script:Green
                } elseif ($status -eq "review") {
                    $row.DefaultCellStyle.BackColor = $script:Red
                } else {
                    $row.DefaultCellStyle.BackColor = $script:Gray
                }
            }
        } catch {}
    })

    return $grid
}

function New-Button($Text, $Action) {
    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Width = 125
    $button.Height = 32
    $button.FlatStyle = "Flat"
    $button.BackColor = [System.Drawing.Color]::White
    $button.ForeColor = $script:Dark
    $button.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $button.Add_Click($Action)
    return $button
}

function New-TopPanel {
    $panel = New-Object System.Windows.Forms.FlowLayoutPanel
    $panel.Dock = "Top"
    $panel.Height = 45
    $panel.Padding = New-Object System.Windows.Forms.Padding(8,6,8,4)
    $panel.BackColor = [System.Drawing.Color]::White
    return $panel
}

# Main window
$form = New-Object System.Windows.Forms.Form
$form.Text = "inspecta"
$form.Size = New-Object System.Drawing.Size(1050,650)
$form.MinimumSize = New-Object System.Drawing.Size(800,500)
$form.StartPosition = "CenterScreen"
$form.BackColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font("Segoe UI",9)

$header = New-Object System.Windows.Forms.Panel
$header.Dock = "Top"
$header.Height = 52
$header.BackColor = [System.Drawing.Color]::White

$brand = New-Object System.Windows.Forms.Label
$brand.Text = "inspecta"
$brand.Font = New-Object System.Drawing.Font("Segoe UI",16,[System.Drawing.FontStyle]::Bold)
$brand.ForeColor = $script:Dark
$brand.AutoSize = $true
$brand.Location = New-Object System.Drawing.Point(16,10)
$header.Controls.Add($brand)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "minecraft inspection utility"
$subtitle.Font = New-Object System.Drawing.Font("Segoe UI",9)
$subtitle.ForeColor = [System.Drawing.Color]::Gray
$subtitle.AutoSize = $true
$subtitle.Location = New-Object System.Drawing.Point(125,20)
$header.Controls.Add($subtitle)

$form.Controls.Add($header)

$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Dock = "Fill"
$tabs.Font = New-Object System.Drawing.Font("Segoe UI",9)

$fileTab = New-Object System.Windows.Forms.TabPage
$fileTab.Text = "file search"
$fileTab.BackColor = $script:White

$mcTab = New-Object System.Windows.Forms.TabPage
$mcTab.Text = "minecraft"
$mcTab.BackColor = $script:White

$binTab = New-Object System.Windows.Forms.TabPage
$binTab.Text = "recycle bin"
$binTab.BackColor = $script:White

$logsTab = New-Object System.Windows.Forms.TabPage
$logsTab.Text = "logs"
$logsTab.BackColor = $script:White

$tabs.TabPages.AddRange(@($fileTab,$mcTab,$binTab,$logsTab))
$form.Controls.Add($tabs)
$tabs.BringToFront()

# FILE SEARCH
$fileTop = New-TopPanel
$fileInput = New-Object System.Windows.Forms.TextBox
$fileInput.Width = 300
$fileInput.Height = 28
$fileInput.Font = New-Object System.Drawing.Font("Segoe UI",10)
$fileInput.PlaceholderText = "search file name..."
$fileButton = New-Button "search" {
    $query = $fileInput.Text.Trim()
    if ([string]::IsNullOrWhiteSpace($query)) { return }

    $results = @()
    $root = Get-MinecraftRoot
    if ($root) {
        try {
            $results = @(Get-ChildItem -LiteralPath $root -File -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like "*$query*" } |
                Select-Object Name, FullName, Length, LastWriteTime)
        } catch {}
    }
    Set-Grid $fileGrid $results
    $fileInfo.Text = "$($results.Count) files found"
}
$fileTop.Controls.Add($fileInput)
$fileTop.Controls.Add($fileButton)

$fileInfo = New-Object System.Windows.Forms.Label
$fileInfo.Text = "search inside .minecraft"
$fileInfo.AutoSize = $true
$fileInfo.Padding = New-Object System.Windows.Forms.Padding(8,9,0,0)
$fileTop.Controls.Add($fileInfo)

$fileGrid = New-Grid
$fileTab.Controls.Add($fileGrid)
$fileTab.Controls.Add($fileTop)

# MINECRAFT
$mcTop = New-TopPanel
$mcButton = New-Button "scan mods" {
    $root = Get-MinecraftRoot
    if (!$root) {
        [System.Windows.Forms.MessageBox]::Show("Minecraft folder was not found.")
        return
    }

    $modsPath = Join-Path $root "mods"
    if (!(Test-Path -LiteralPath $modsPath)) {
        [System.Windows.Forms.MessageBox]::Show("The mods folder was not found.")
        return
    }

    $results = @()
    $files = @(Get-ChildItem -LiteralPath $modsPath -File -Recurse -ErrorAction SilentlyContinue)

    foreach ($file in $files) {
        $status = "unknown"
        $metadata = "No recognized mod metadata found"

        if ($file.Extension -ieq ".jar") {
            $zip = $null
            try {
                $zip = [System.IO.Compression.ZipFile]::OpenRead($file.FullName)
                $entries = @($zip.Entries | ForEach-Object { $_.FullName })

                $found = @($entries | Where-Object {
                    $_ -match '(^|/)fabric\.mod\.json$' -or
                    $_ -match '(^|/)mods\.toml$' -or
                    $_ -match '(^|/)mcmod\.info$'
                })

                if ($found.Count -gt 0) {
                    $status = "metadata found"
                    $metadata = $found -join ", "
                } else {
                    $status = "review"
                    $metadata = "No common mod metadata file found"
                }
            } catch {
                $status = "review"
                $metadata = "Could not read JAR archive"
            } finally {
                if ($zip) { $zip.Dispose() }
            }
        }

        $results += [PSCustomObject]@{
            Name = $file.Name
            Status = $status
            Metadata = $metadata
            Size = $file.Length
            Modified = $file.LastWriteTime
            SHA256 = Get-HashValue $file.FullName
            Path = $file.FullName
        }
    }

    Set-Grid $mcGrid $results
    $mcInfo.Text = "$($results.Count) files scanned"
}
$mcTop.Controls.Add($mcButton)

$mcInfo = New-Object System.Windows.Forms.Label
$mcInfo.Text = "inspect mod files and archive metadata"
$mcInfo.AutoSize = $true
$mcInfo.Padding = New-Object System.Windows.Forms.Padding(8,9,0,0)
$mcTop.Controls.Add($mcInfo)

$mcGrid = New-Grid
$mcTab.Controls.Add($mcGrid)
$mcTab.Controls.Add($mcTop)

# RECYCLE BIN
$binTop = New-TopPanel
$binButton = New-Button "scan recycle bin" {
    $results = @()
    try {
        $shell = New-Object -ComObject Shell.Application
        $recycle = $shell.Namespace(0xA)

        if ($recycle) {
            foreach ($item in $recycle.Items()) {
                $original = $item.ExtendedProperty("System.RecycleBin.OriginalLocation")
                $deleted = $item.ExtendedProperty("System.RecycleBin.DateDeleted")
                $full = "$original\$($item.Name)"

                if ($full -match '(?i)\.minecraft|minecraft|\.jar|mods') {
                    $results += [PSCustomObject]@{
                        Name = $item.Name
                        OriginalLocation = $original
                        DeletedDate = $deleted
                        Size = $item.Size
                        Status = "unknown"
                    }
                }
            }
        }
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Could not read Recycle Bin information.")
    }

    Set-Grid $binGrid $results
    $binInfo.Text = "$($results.Count) Minecraft-related items found"
}
$binTop.Controls.Add($binButton)

$binInfo = New-Object System.Windows.Forms.Label
$binInfo.Text = "show matching items still present in Recycle Bin"
$binInfo.AutoSize = $true
$binInfo.Padding = New-Object System.Windows.Forms.Padding(8,9,0,0)
$binTop.Controls.Add($binInfo)

$binGrid = New-Grid
$binTab.Controls.Add($binGrid)
$binTab.Controls.Add($binTop)

# LOGS
$logsTop = New-TopPanel
$logsButton = New-Button "scan logs" {
    $root = Get-MinecraftRoot
    if (!$root) {
        [System.Windows.Forms.MessageBox]::Show("Minecraft folder was not found.")
        return
    }

    $paths = @(
        (Join-Path $root "logs"),
        (Join-Path $root "crash-reports")
    )

    $results = @()
    foreach ($path in $paths) {
        if (Test-Path -LiteralPath $path) {
            $results += @(Get-ChildItem -LiteralPath $path -File -Recurse -ErrorAction SilentlyContinue |
                Select-Object Name, FullName, Length, LastWriteTime,
                    @{Name="Status";Expression={"unknown"}})
        }
    }

    Set-Grid $logsGrid $results
    $logsInfo.Text = "$($results.Count) log files found"
}
$logsTop.Controls.Add($logsButton)

$logsInfo = New-Object System.Windows.Forms.Label
$logsInfo.Text = "scan logs and crash-reports folders"
$logsInfo.AutoSize = $true
$logsInfo.Padding = New-Object System.Windows.Forms.Padding(8,9,0,0)
$logsTop.Controls.Add($logsInfo)

$logsGrid = New-Grid
$logsTab.Controls.Add($logsGrid)
$logsTab.Controls.Add($logsTop)

# Footer
$footer = New-Object System.Windows.Forms.Label
$footer.Dock = "Bottom"
$footer.Height = 25
$footer.TextAlign = "MiddleLeft"
$footer.Padding = New-Object System.Windows.Forms.Padding(10,0,0,0)
$footer.ForeColor = [System.Drawing.Color]::Gray
$footer.Text = "inspecta v3  |  double-click a row to view details"
$form.Controls.Add($footer)
$footer.BringToFront()

[void]$form.ShowDialog()
