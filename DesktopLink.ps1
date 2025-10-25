Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase

# ========= CONFIG =========
$appPath  = "C:\Users\Spivak\Desktop\Spotify.lnk"                    # מה להפעיל בלחיצה
$iconPath = "C:\Users\Spivak\Desktop\Logo.png"                    # אייקון שקוף (PNG)
$size     = 56                                       # גודל הלוגו בפיקסלים
$margin   = 6                                        # מרחק מהשוליים
$cfgDir   = Join-Path $env:APPDATA "FloatingEdgeIcon"
$cfgFile  = Join-Path $cfgDir "config.json"
# =========================

# Ensure cfg dir
if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory -Path $cfgDir | Out-Null }

# Load previous position if exists
$pos = @{ Left = [double]::NaN; Top = [double]::NaN }
if (Test-Path $cfgFile) {
    try { $pos = Get-Content $cfgFile -Raw | ConvertFrom-Json } catch {}
}

# Build window
$win = New-Object Windows.Window
$win.Width  = $size
$win.Height = $size
$win.WindowStyle = 'None'
$win.ResizeMode  = 'NoResize'
$win.AllowsTransparency = $true
$win.Background = [Windows.Media.Brushes]::Transparent
$win.Topmost = $true
$win.ShowInTaskbar = $false

# Initial placement (center-right if no config)
$work = [System.Windows.SystemParameters]::WorkArea
if ([double]::IsNaN($pos.Left) -or [double]::IsNaN($pos.Top)) {
    $win.Left = $work.Right - $size - $margin
    $win.Top  = $work.Top + ($work.Height - $size)/2
} else {
    $win.Left = [double]$pos.Left
    $win.Top  = [double]$pos.Top
}

# Content (image button)
$img = New-Object Windows.Controls.Image
$img.Stretch = 'Uniform'
$img.Margin = 0
$img.Source = (New-Object Windows.Media.Imaging.BitmapImage([uri]("file:///$($iconPath -replace '\\','/')" )))
$border = New-Object Windows.Controls.Border
$border.CornerRadius = 12
$border.Background = [Windows.Media.Brushes]::Transparent
$border.Child = $img

# Subtle hover effect
$border.Effect = New-Object Windows.Media.Effects.DropShadowEffect
$border.Effect.BlurRadius = 8
$border.Effect.Opacity   = 0.0

$win.Content = $border

# Right-click context menu
$menu = New-Object Windows.Controls.ContextMenu
$miRun  = New-Object Windows.Controls.MenuItem; $miRun.Header  = "Run"
$miExit = New-Object Windows.Controls.MenuItem; $miExit.Header = "Exit"
$menu.Items.Add($miRun)  | Out-Null
$menu.Items.Add($miExit) | Out-Null

$miRun.Add_Click({ Start-Process $appPath })
$miExit.Add_Click({ $win.Close() })

$isDragging = $false
$dragStart  = [System.Windows.Point]::new(0,0)

# Click/drag logic
$win.Add_MouseLeftButtonDown({
    $isDragging = $true
    $dragStart = [System.Windows.Input.Mouse]::GetPosition($win)
    $win.DragMove()
})

$invokeIfClick = {
    # If small movement -> treat as click
    $posNow = [System.Windows.Input.Mouse]::GetPosition($win)
    $dx = [math]::Abs($posNow.X - $dragStart.X)
    $dy = [math]::Abs($posNow.Y - $dragStart.Y)
    if ($dx -lt 3 -and $dy -lt 3) { Start-Process $appPath }
}

$win.Add_MouseLeftButtonUp({
    # Snap to closest edge
    $w  = [System.Windows.SystemParameters]::WorkArea
    $L  = $win.Left; $T = $win.Top
    $R  = $w.Right - $size - $margin
    $B  = $w.Bottom - $size - $margin
    $Lmin = $w.Left + $margin; $Tmin = $w.Top + $margin

    # distances to edges
    $dLeft   = [math]::Abs($L - $Lmin)
    $dRight  = [math]::Abs($L - $R)
    $dTop    = [math]::Abs($T - $Tmin)
    $dBottom = [math]::Abs($T - $B)

    $min = [System.Linq.Enumerable]::Min([double[]]@($dLeft,$dRight,$dTop,$dBottom))
    if    ($min -eq $dLeft)   { $win.Left = $Lmin }
    elseif($min -eq $dRight)  { $win.Left = $R }
    elseif($min -eq $dTop)    { $win.Top  = $Tmin }
    else                      { $win.Top  = $B }

    $isDragging = $false
    & $invokeIfClick

    # Save position
    @{ Left = $win.Left; Top = $win.Top } | ConvertTo-Json | Set-Content -Path $cfgFile -Encoding UTF8
})

# Right-click opens menu (anywhere on window)
$win.Add_MouseRightButtonUp({
    $menu.IsOpen = $true
})

# Hover glow
$win.Add_MouseEnter({ $border.Effect.Opacity = 0.6 })
$win.Add_MouseLeave({ $border.Effect.Opacity = 0.0 })

# Persist on move (e.g., via keyboard nudges)
$win.Add_LocationChanged({
    if (-not $isDragging) {
        @{ Left = $win.Left; Top = $win.Top } | ConvertTo-Json | Set-Content -Path $cfgFile -Encoding UTF8
    }
})

$win.ShowDialog() | Out-Null
