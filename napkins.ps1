### Vocabulary
$appVersion = "1.0.0.0"
$appName = "napkins"

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms

Add-Type @"
  using System;
  using System.Drawing;
  using System.Runtime.InteropServices;

  public class SystemWindowsFunctions {
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern int GetWindowLong(IntPtr hwnd, int index);

    [DllImport("user32.dll")]
    public static extern int SetWindowLong(IntPtr hwnd, int index, int newStyle);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern bool SetWindowText(IntPtr hWnd, string lpString);

    public static void BringToFront(IntPtr handle)
    {
        SetForegroundWindow(handle);
    }

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, uint pvParam, uint fWinIni);

    public const uint SPI_SETFOREGROUNDLOCKTIMEOUT = 0x2001;
    public const int SW_RESTORE = 9;
    public const int SW_SHOW = 5;

    public static void ForceBringToFront(IntPtr hWnd) {
        // Temporarily unlock foreground restriction
        SystemParametersInfo(SPI_SETFOREGROUNDLOCKTIMEOUT, 0, 0, 0);
        ShowWindow(hWnd, SW_RESTORE);
        SetForegroundWindow(hWnd);
    }
}
"@

if (-Not (Get-Variable psISE -ea 0)) {
    $null = $(Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);' -name Win32ShowWindowAsync -namespace Win32Functions -PassThru)::ShowWindowAsync((Get-Process -PID $pid).MainWindowHandle, 0) # Hide powershell console
    $ExecDir = $MyInvocation.MyCommand.Path.Substring(0,$($MyInvocation.MyCommand.Path.LastIndexOf("\")))
} else {
    $ExecDir = $psISE.CurrentFile.FullPath.Substring(0,$($psISE.CurrentFile.FullPath.LastIndexOf("\")))
}

# Make PowerShell Disappear
#$windowcode = '[DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);'
#$asyncwindow = Add-Type -MemberDefinition $windowcode -name Win32ShowWindowAsync -namespace Win32Functions -PassThru
#$null = $asyncwindow::ShowWindowAsync((Get-Process -PID $pid).MainWindowHandle, 0)

Class Record {
    [string[]]$Tag
    [string]$Task
    [string]$Content
}

# Основное окно
[xml]$XAMLWindowMain = @"
<Window
    x:Name="Window_Main"
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="napkins"
    Width="186"
    Height="32"
    ResizeMode="CanMinimize"
    WindowStyle="None"
    AllowsTransparency="True"
    Background="Transparent"
    Topmost="True"
    WindowStartupLocation="CenterScreen">

    <Border
        x:Name="WindowMain_Border"
        CornerRadius="16"
        BorderThickness="1"
        BorderBrush="#50FFFFFF">

        <Border.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">

                <GradientStop Color="#FFFFFF" Offset="0"/>
                <GradientStop Color="#FAFAFA" Offset="0.35"/>
                <GradientStop Color="#D5D5D5" Offset="0.85"/>
                <GradientStop Color="#B6B6B6" Offset="1"/>

            </LinearGradientBrush>
        </Border.Background>

        <Border.Effect>
            <DropShadowEffect
                BlurRadius="20"
                ShadowDepth="0"
                Opacity="0.20"
                Color="#000000"/>
        </Border.Effect>

        <Grid x:Name="WindowMain_Grid">

            <TextBox
                x:Name="TextboxPattern"
                Margin="15,0,15,0"
                BorderThickness="0"
                Background="Transparent"
                Foreground="#202020"
                FontSize="13"
                VerticalContentAlignment="Center"
                HorizontalContentAlignment="Left"
                TextWrapping="NoWrap"
                CaretBrush="#4C8DFF"/>

        </Grid>

    </Border>

</Window>
"@

try { $Window_main = [Windows.Markup.XamlReader]::Load($(New-Object System.Xml.XmlNodeReader $XAMLWindowMain)) } catch { Write-Warning $_.Exception ; throw }
$XAMLWindowMain.SelectNodes("//*[@*[contains(translate(name(.),'n','N'),'Name')]]") | % { New-Variable  -Name $_.Name -Value $Window_main.FindName($_.Name) -Force -ErrorAction SilentlyContinue}

#Окно результатов поиска
[xml]$XAMLWindowResults = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
xmlns:d="http://schemas.microsoft.com/expression/blend/2008"
xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"
Title="WindowResults" WindowStyle="None" BorderThickness="0" AllowsTransparency="True" Background="#FFFBF7F7" ResizeMode="CanResize" Visibility="Hidden">
    <Grid x:Name="WindowResultsBaseGrid" ShowGridLines="True" Margin="0,10,0,0">
        <ScrollViewer x:Name="WindowResultsScrollViewer">
            <Grid x:Name="WindowResultsChildGrid">
            </Grid>
        </ScrollViewer>
    </Grid>
</Window>
"@

try { $WindowResults = [Windows.Markup.XamlReader]::Load($(New-Object System.Xml.XmlNodeReader $XAMLWindowResults)) } catch { Write-Warning $_.Exception ; throw }
$XAMLWindowResults.SelectNodes("//*[@*[contains(translate(name(.),'n','N'),'Name')]]") | % { New-Variable  -Name $_.Name -Value $WindowResults.FindName($_.Name) -Force -ErrorAction SilentlyContinue}

# Включить перемещения окон мышью
$Window_main.add_MouseLeftButtonDown({$Window_main.DragMove()})
$WindowResults.add_MouseLeftButtonDown({$WindowResults.DragMove()})

$Window_main.Add_MouseWheel({ WindowMain_FadeAnimation -From $Window_main.Opacity -to 0 -DurationSec 0.4 })

$TextboxPattern.add_PreviewKeyDown({ 
    param(
      [Parameter(Mandatory)][Object]$sender,
      [Parameter(Mandatory)][Windows.Input.KeyEventArgs]$e
    )

    if ($e.Key -eq "ENTER") { # Enter - Поиск
        If ($Global:Matches.Count -ne 0) {
            $MarginTop = $WindowResultsBaseGrid.Margin.Top
            $Global:Matches | % {
                $NewTextBox = new-object System.Windows.Controls.TextBox
                $NewTextBox.Text = $_.Content
                $NewTextBox.VerticalAlignment = [System.Windows.VerticalAlignment]::Top
                $NewTextBox.TextWrapping = [System.Windows.TextWrapping]::Wrap
                $NewTextBox.Margin = "0,$MarginTop,0,0"
                $NewTextBox.add_PreviewKeyDown({ 
                    param(
                      [Parameter(Mandatory)][Object]$sender,
                      [Parameter(Mandatory)][Windows.Input.KeyEventArgs]$e
                    )

                    if ($e.Key -eq "Esc") { $WindowResultsChildGrid.Children.Clear() ; $WindowResults.Visibility = [System.Windows.Visibility]::Hidden }
                })
                $WindowResultsChildGrid.Children.Add($NewTextBox)
                $WindowResultsChildGrid.UpdateLayout()
                $MarginTop += $NewTextBox.ActualHeight
            }
            $WindowResults.Height = $MarginTop + $WindowResultsBaseGrid.Margin.Top
            $WindowResults.UpdateLayout()
            $WindowResults.Visibility = [System.Windows.Visibility]::Visible
        } else {
            $WindowResults.Visibility = [System.Windows.Visibility]::Hidden
            $WindowResultsChildGrid.Children.RemoveRange(0,$($WindowResultsChildGrid.Children.Count))
        }
    }

    if (($e.Key -eq "N") -and [System.Windows.Input.Keyboard]::IsKeyDown([System.Windows.Input.Key]::LeftCtrl)) { # Ctrl+N - Создание новой статьи

    }

})

$TextboxPattern.Add_TextChanged({
    $Global:Matches = @()

    if ($This.Text[0] -ne "#") { #Поиск по всем полям
        if ($This.Text.Length -ge 2) { #Если в строке больше поиска одного симвала
            [Record[]]$Global:Matches = $Global:Records | ? {($_.Task).ToLower().contains($This.Text) -or ($_.Content).ToLower().contains($This.Text.ToLower())}
        }
    } else { #Поиск только по полю Tag
        if ($This.Text.Length -ge 3) {
            [Record[]]$Global:Matches = $Global:Records | ? {$_.Tag -like "*$($This.Text.Substring(1))*"}
        }
    }
})

$WindowResults.add_PreviewKeyDown({ 
    param(
        [Parameter(Mandatory)][Object]$sender,
        [Parameter(Mandatory)][Windows.Input.KeyEventArgs]$e
    )

    if ($e.Key -eq "Esc") { $WindowResultsChildGrid.Children.Clear() ; $WindowResults.Visibility = [System.Windows.Visibility]::Hidden }
})

Function WindowMain_FadeAnimation {
    Param ($From,$To,$DurationSec)
    $Window_main.BeginAnimation([System.Windows.Window]::OpacityProperty, $([System.Windows.Media.Animation.DoubleAnimation]::new($From,$To,$(New-TimeSpan -Seconds $DurationSec))))
}

$Window_main.Add_MouseEnter({ If ($Window_main.Opacity -ne 1) { WindowMain_FadeAnimation -From $Window_main.Opacity -to 2 -DurationSec 0.6 } })

$Window_main.Add_MouseWheel({ WindowMain_FadeAnimation -From $Window_main.Opacity -to 0 -DurationSec 0.4 })

$Window_main.Add_MouseLeave({
    $Animation = [System.Windows.Media.Animation.DoubleAnimation]::new()
    $Animation.From = $Window_main.Opacity
    $Animation.To = 0.25
    $Animation.BeginTime = New-TimeSpan -Seconds 15
    $Animation.Duration = New-TimeSpan -Seconds 0.6
    $Window_main.BeginAnimation([System.Windows.Window]::OpacityProperty, $Animation)
})

[System.Reflection.Assembly]::LoadWithPartialName('System.Windows.Forms')    | out-null
[System.Reflection.Assembly]::LoadWithPartialName('presentationframework')   | out-null
[System.Reflection.Assembly]::LoadWithPartialName('System.Drawing')          | out-null
[System.Reflection.Assembly]::LoadWithPartialName('WindowsFormsIntegration') | out-null

$Main_Tool_Icon = New-Object System.Windows.Forms.NotifyIcon
$Main_Tool_Icon.Text = $appName + " v." + $appVersion
$Main_Tool_Icon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($($ExecDir + "\app_b.ico"))
$Main_Tool_Icon.Visible = $true

$Menu_Exit = New-Object System.Windows.Forms.MenuItem
$Menu_Exit.Text = "Exit"

$contextmenu = New-Object System.Windows.Forms.ContextMenu
$Main_Tool_Icon.ContextMenu = $contextmenu
$Main_Tool_Icon.contextMenu.MenuItems.AddRange($Menu_Exit)

$Main_Tool_Icon.Add_Click({
    If ($Window_Main.Opacity -eq -1) {
        [SystemWindowsFunctions]::SetForegroundWindow($Global:MainWindowHandle)
        WindowMain_FadeAnimation -From -1 -To 2 -DurationSec 0.6
    } else {
        WindowMain_FadeAnimation -From 2 -To -1 -DurationSec 0.6
    }
})

$Menu_Exit.add_Click({
    $Window_main.OwnedWindows | % {$_.Close()}
    $Window_main.Close()
    [Environment]::Exit(1)
})

$Window_main.Add_Loaded({
    $Window_main.Title += " v." + $appVersion
    $Global:MainWindowHandle = (Get-Process | ? {(($_.Name -eq "powershell")  -or ($_.Name -eq "powershell_ise") -or ($_.Name -eq "pwsh")) -and ($_.MainWindowTitle -eq $Window_main.Title)}).MainWindowHandle
    WindowMain_FadeAnimation -From 0 -to 1 -DurationSec 0.6
    $WindowResults.Show()
    $WindowResults.Visibility = [System.Windows.Visibility]::Hidden

    [Record[]]$Global:Records = @()
    [Record[]]$Global:Matches = @()
    $Data = Get-Content C:\Scripts\napkins\base.txt -raw -Encoding UTF8
    $Data -split "#<>`r`n" | % {
        If ($_) {
            $RecordObject = ($_.TrimEnd("`r`n")) -split "`r`n"
            $Global:Records += New-Object -TypeName Record -Property @{Tag = [String[]]((($RecordObject | ? {$_ -like "#@#*"}) -split "#@#") | ? {$_ -ne ""}) ; Task = [String](($RecordObject | ? {$_ -like "#-#*"}) -replace "#-#","") ; Content = [String](($RecordObject | ? {($_ -notlike "#@#*") -and ($_ -notlike "#-#*")}) -join "`r`n")}
        }
    }

    [Diagnostics.Stopwatch]$Global:timer = New-Object Diagnostics.Stopwatch

    $WindowResults.Owner = $Window_main
})
$Window_main.Activate() | Out-Null
$Window_main.Focus() | Out-Null
$Window_main.ShowDialog() | Out-Null