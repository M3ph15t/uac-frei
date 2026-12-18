# UAC-Frei – Oberfläche (WPF)
# Verknüpfung auswählen -> geplante Aufgabe mit höchsten Privilegien anlegen -> Verknüpfung umschreiben.
# Start über die Desktop-Verknüpfung oder „UAC-Frei starten.cmd“.
#
# -Design auto|hell|dunkel   auto folgt der Windows-Einstellung für Apps
# -OhneAnzeige               baut alles auf, zeigt aber kein Fenster (für Prüfungen)

[CmdletBinding()]
param(
    [ValidateSet('auto', 'hell', 'dunkel')][string]$Design = 'auto',
    [switch]$OhneAnzeige
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'kern.ps1')

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

if (-not ('UacFrei.Zeile' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace UacFrei {
    public static class Native {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern uint PrivateExtractIcons(string file, int index, int cx, int cy, IntPtr[] icons, uint[] ids, uint count, uint flags);
        [DllImport("user32.dll")]
        public static extern bool DestroyIcon(IntPtr handle);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
        [DllImport("dwmapi.dll")]
        public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);
    }
    // Eine Karte in der Liste (eigene Klasse, damit die Datenbindung von WPF sicher greift)
    public class Zeile {
        public string Name { get; set; }
        public string Programm { get; set; }
        public string Lnk { get; set; }
        public string Zustand { get; set; }
        public string Angelegt { get; set; }
        public string Hinweis { get; set; }
        public object Bild { get; set; }
        public object ZustandBg { get; set; }
        public object ZustandFg { get; set; }
        public object Eintrag { get; set; }
    }
}
'@
}

# Eigene Anwendungskennung, bevor das erste Fenster entsteht: Ohne sie ordnet Windows das Fenster
# in der Taskleiste anderen powershell.exe-Verknüpfungen zu und zeigt deren Symbol.
try { [void][UacFrei.Native]::SetCurrentProcessExplicitAppUserModelID('UACFrei.App') } catch { }

# ---------------------------------------------------------------- Design

function Test-DunklesDesign {
    try {
        $w = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop
        return ($w.AppsUseLightTheme -eq 0)
    } catch { return $false }
}

$script:Dunkel = if ($Design -eq 'auto') { Test-DunklesDesign } else { $Design -eq 'dunkel' }

if ($script:Dunkel) {
    $FARBEN = @{
        Bg = '#18181B'; Flaeche = '#232328'; FlaecheHover = '#2C2C33'; Rand = '#36363E'
        Text = '#F4F4F5'; Gedaempft = '#A1A1AA'
        Akzent = '#4C8DF6'; AkzentHover = '#6AA1F8'; AkzentText = '#FFFFFF'; Auswahl = '#1F2C44'
        OkBg = '#173524'; OkFg = '#6FD896'; WarnBg = '#3A2E10'; WarnFg = '#F5C451'
        FehlerBg = '#42201F'; FehlerFg = '#F59B94'; Rollbalken = '#4A4A54'
    }
} else {
    $FARBEN = @{
        Bg = '#F4F5F7'; Flaeche = '#FFFFFF'; FlaecheHover = '#F0F2F6'; Rand = '#DDE0E6'
        Text = '#18181B'; Gedaempft = '#6B7280'
        Akzent = '#2563EB'; AkzentHover = '#1D4FD8'; AkzentText = '#FFFFFF'; Auswahl = '#E8EFFD'
        OkBg = '#E2F5E8'; OkFg = '#1B7A3D'; WarnBg = '#FFF3CC'; WarnFg = '#7A5500'
        FehlerBg = '#FDE8E7'; FehlerFg = '#B42318'; Rollbalken = '#C3C7CF'
    }
}

# Gemeinsame Pinsel und Stile; wird in jedes Fenster eingesetzt ({{Ressourcen}})
$script:RessourcenXaml = @'
<SolidColorBrush x:Key="Bg" Color="{{Bg}}"/>
<SolidColorBrush x:Key="Flaeche" Color="{{Flaeche}}"/>
<SolidColorBrush x:Key="FlaecheHover" Color="{{FlaecheHover}}"/>
<SolidColorBrush x:Key="Rand" Color="{{Rand}}"/>
<SolidColorBrush x:Key="Text" Color="{{Text}}"/>
<SolidColorBrush x:Key="Gedaempft" Color="{{Gedaempft}}"/>
<SolidColorBrush x:Key="Akzent" Color="{{Akzent}}"/>
<SolidColorBrush x:Key="AkzentHover" Color="{{AkzentHover}}"/>
<SolidColorBrush x:Key="AkzentText" Color="{{AkzentText}}"/>
<SolidColorBrush x:Key="Auswahl" Color="{{Auswahl}}"/>
<SolidColorBrush x:Key="OkBg" Color="{{OkBg}}"/>
<SolidColorBrush x:Key="OkFg" Color="{{OkFg}}"/>
<SolidColorBrush x:Key="WarnBg" Color="{{WarnBg}}"/>
<SolidColorBrush x:Key="WarnFg" Color="{{WarnFg}}"/>
<SolidColorBrush x:Key="FehlerBg" Color="{{FehlerBg}}"/>
<SolidColorBrush x:Key="FehlerFg" Color="{{FehlerFg}}"/>
<SolidColorBrush x:Key="Rollbalken" Color="{{Rollbalken}}"/>
<FontFamily x:Key="Symbole">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>

<Style x:Key="Knopf" TargetType="Button">
    <Setter Property="Foreground" Value="{StaticResource Text}"/>
    <Setter Property="Background" Value="{StaticResource Flaeche}"/>
    <Setter Property="BorderBrush" Value="{StaticResource Rand}"/>
    <Setter Property="BorderThickness" Value="1"/>
    <Setter Property="Padding" Value="14,0"/>
    <Setter Property="Height" Value="36"/>
    <Setter Property="Cursor" Value="Hand"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="Template">
        <Setter.Value>
            <ControlTemplate TargetType="Button">
                <Border x:Name="R" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                        BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="{TemplateBinding Padding}"/>
                </Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="R" Property="Background" Value="{StaticResource FlaecheHover}"/>
                    </Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True">
                        <Setter TargetName="R" Property="BorderBrush" Value="{StaticResource Akzent}"/>
                    </Trigger>
                    <Trigger Property="IsPressed" Value="True">
                        <Setter TargetName="R" Property="Opacity" Value="0.75"/>
                    </Trigger>
                    <Trigger Property="IsEnabled" Value="False">
                        <Setter Property="Opacity" Value="0.4"/>
                    </Trigger>
                </ControlTemplate.Triggers>
            </ControlTemplate>
        </Setter.Value>
    </Setter>
</Style>

<Style x:Key="KnopfHaupt" TargetType="Button">
    <Setter Property="Foreground" Value="{StaticResource AkzentText}"/>
    <Setter Property="Background" Value="{StaticResource Akzent}"/>
    <Setter Property="Padding" Value="18,0"/>
    <Setter Property="Height" Value="38"/>
    <Setter Property="FontWeight" Value="SemiBold"/>
    <Setter Property="Cursor" Value="Hand"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="Template">
        <Setter.Value>
            <ControlTemplate TargetType="Button">
                <Border x:Name="R" Background="{TemplateBinding Background}" CornerRadius="8"
                        BorderThickness="2" BorderBrush="Transparent">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="{TemplateBinding Padding}"/>
                </Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="R" Property="Background" Value="{StaticResource AkzentHover}"/>
                    </Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True">
                        <Setter TargetName="R" Property="BorderBrush" Value="{StaticResource AkzentHover}"/>
                    </Trigger>
                    <Trigger Property="IsPressed" Value="True">
                        <Setter TargetName="R" Property="Opacity" Value="0.8"/>
                    </Trigger>
                    <Trigger Property="IsEnabled" Value="False">
                        <Setter Property="Opacity" Value="0.4"/>
                    </Trigger>
                </ControlTemplate.Triggers>
            </ControlTemplate>
        </Setter.Value>
    </Setter>
</Style>

<Style x:Key="Zeichen" TargetType="TextBlock">
    <Setter Property="FontFamily" Value="{StaticResource Symbole}"/>
    <Setter Property="FontSize" Value="14"/>
    <Setter Property="VerticalAlignment" Value="Center"/>
    <Setter Property="Margin" Value="0,1,8,0"/>
</Style>

<Style x:Key="Kasten" TargetType="Border">
    <Setter Property="Background" Value="{StaticResource Flaeche}"/>
    <Setter Property="BorderBrush" Value="{StaticResource Rand}"/>
    <Setter Property="BorderThickness" Value="1"/>
    <Setter Property="CornerRadius" Value="10"/>
    <Setter Property="Padding" Value="16,10"/>
</Style>

<Style x:Key="Greifer" TargetType="Thumb">
    <Setter Property="Template">
        <Setter.Value>
            <ControlTemplate TargetType="Thumb">
                <Border Background="{StaticResource Rollbalken}" CornerRadius="3"/>
            </ControlTemplate>
        </Setter.Value>
    </Setter>
</Style>
<Style TargetType="ScrollBar">
    <Setter Property="Width" Value="10"/>
    <Setter Property="MinWidth" Value="10"/>
    <Setter Property="Background" Value="Transparent"/>
    <Setter Property="Template">
        <Setter.Value>
            <ControlTemplate TargetType="ScrollBar">
                <Grid Background="Transparent">
                    <Track x:Name="PART_Track" IsDirectionReversed="True">
                        <Track.Thumb>
                            <Thumb Style="{StaticResource Greifer}" Margin="2,0"/>
                        </Track.Thumb>
                    </Track>
                </Grid>
            </ControlTemplate>
        </Setter.Value>
    </Setter>
</Style>

<Style TargetType="ToolTip">
    <Setter Property="Background" Value="{StaticResource Flaeche}"/>
    <Setter Property="Foreground" Value="{StaticResource Text}"/>
    <Setter Property="BorderBrush" Value="{StaticResource Rand}"/>
    <Setter Property="Padding" Value="10,6"/>
</Style>

<Style x:Key="Karte" TargetType="ListBoxItem">
    <Setter Property="Margin" Value="0,0,4,8"/>
    <Setter Property="Padding" Value="14,12"/>
    <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
    <Setter Property="ToolTip" Value="{Binding Hinweis}"/>
    <Setter Property="Template">
        <Setter.Value>
            <ControlTemplate TargetType="ListBoxItem">
                <Border x:Name="R" Background="{StaticResource Flaeche}" BorderBrush="{StaticResource Rand}"
                        BorderThickness="1" CornerRadius="10" Padding="{TemplateBinding Padding}">
                    <ContentPresenter/>
                </Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="R" Property="Background" Value="{StaticResource FlaecheHover}"/>
                    </Trigger>
                    <Trigger Property="IsSelected" Value="True">
                        <Setter TargetName="R" Property="Background" Value="{StaticResource Auswahl}"/>
                        <Setter TargetName="R" Property="BorderBrush" Value="{StaticResource Akzent}"/>
                    </Trigger>
                </ControlTemplate.Triggers>
            </ControlTemplate>
        </Setter.Value>
    </Setter>
</Style>
'@
foreach ($k in $FARBEN.Keys) { $script:RessourcenXaml = $script:RessourcenXaml.Replace("{{$k}}", $FARBEN[$k]) }

$FENSTER_KOPF = @'
xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="13.5" UseLayoutRounding="True"
'@

# ---------------------------------------------------------------- Bilder

# Symbol aus einer EXE/DLL als WPF-Bild; 64 Pixel, damit es auch bei 150 % Skalierung scharf bleibt
function Hole-Bild([string]$Datei, [int]$Index = 0, [int]$Groesse = 64) {
    try {
        $Datei = [Environment]::ExpandEnvironmentVariables($Datei)
        if (-not (Test-Path -LiteralPath $Datei -PathType Leaf)) { return $null }
        $griffe = New-Object IntPtr[] 1
        $ids = New-Object uint32[] 1
        $n = [UacFrei.Native]::PrivateExtractIcons($Datei, $Index, $Groesse, $Groesse, $griffe, $ids, 1, 0)
        if ($n -lt 1 -or $n -eq [uint32]::MaxValue -or $griffe[0] -eq [IntPtr]::Zero) { return $null }
        try {
            $bild = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($griffe[0], [Windows.Int32Rect]::Empty,
                [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
            $bild.Freeze()
            return $bild
        } finally { [void][UacFrei.Native]::DestroyIcon($griffe[0]) }
    } catch { return $null }
}

$script:Symbol = Hole-Bild (Join-Path $env:WINDIR 'System32\imageres.dll') 73   # UAC-Schild

# Bild einer Verknüpfung: ihr eigenes Symbol ("Datei,Index"), sonst das des Programms
function Hole-VerknuepfungsBild([string]$Symbolangabe, [string]$Programm) {
    $bild = $null
    if ($Symbolangabe -match '^\s*(.+?)\s*,\s*(-?\d+)\s*$') { $bild = Hole-Bild $Matches[1] ([int]$Matches[2]) }
    if (-not $bild -and $Programm) { $bild = Hole-Bild $Programm 0 }
    if (-not $bild) { $bild = $script:Symbol }
    $bild
}

# ---------------------------------------------------------------- Fenster-Grundlagen

$script:Fenster = $null
$script:DialogHaken = $null   # nur für Prüfungen: ersetzt ShowDialog

function Neues-Fenster([string]$Xaml) {
    $x = $Xaml.Replace('{{Kopf}}', $FENSTER_KOPF).Replace('{{Ressourcen}}', $script:RessourcenXaml)
    $f = [Windows.Markup.XamlReader]::Parse($x)
    if ($script:Symbol) { $f.Icon = $script:Symbol }
    # dunkle Titelleiste passend zum Design (DWMWA_USE_IMMERSIVE_DARK_MODE = 20)
    $f.Add_SourceInitialized({
        try {
            $griff = (New-Object Windows.Interop.WindowInteropHelper $this).Handle
            $an = [int][bool]$script:Dunkel
            [void][UacFrei.Native]::DwmSetWindowAttribute($griff, 20, [ref]$an, 4)
        } catch { }
    })
    $f
}

function Oeffne-Dialog($F) {
    if ($script:DialogHaken) { & $script:DialogHaken $F; return }
    if ($script:Fenster -and $script:Fenster.IsVisible) {
        $F.Owner = $script:Fenster
        $F.WindowStartupLocation = 'CenterOwner'
    } else {
        $F.WindowStartupLocation = 'CenterScreen'
    }
    [void]$F.ShowDialog()
}

# Schließt das Fenster des geklickten Knopfs und merkt sich die Antwort in Tag
$SCHLIESSE_JA   = { $f = [Windows.Window]::GetWindow($this); $f.Tag = $true;  $f.Close() }
$SCHLIESSE_NEIN = { $f = [Windows.Window]::GetWindow($this); $f.Tag = $false; $f.Close() }

# ---------------------------------------------------------------- Meldungen

$MELDUNG_XAML = @'
<Window {{Kopf}} Width="470" SizeToContent="Height" ResizeMode="NoResize" ShowInTaskbar="False"
        Background="{DynamicResource Bg}" Foreground="{DynamicResource Text}">
    <Window.Resources>{{Ressourcen}}</Window.Resources>
    <Grid Background="{StaticResource Bg}">
        <Grid Margin="24,22,24,20">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <TextBlock x:Name="Zeichen" FontFamily="{StaticResource Symbole}" FontSize="26" VerticalAlignment="Top" Margin="0,2,16,0"/>
                <StackPanel Grid.Column="1">
                    <TextBlock x:Name="Kopfzeile" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
                    <TextBlock x:Name="Inhalt" TextWrapping="Wrap" Margin="0,8,0,0" LineHeight="20" Foreground="{StaticResource Gedaempft}"/>
                </StackPanel>
            </Grid>
            <StackPanel Grid.Row="1" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,24,0,0">
                <Button x:Name="BtnNein" Style="{StaticResource Knopf}" MinWidth="100" Height="38" IsCancel="True"/>
                <Button x:Name="BtnJa" Style="{StaticResource KnopfHaupt}" MinWidth="100" Margin="8,0,0,0" IsDefault="True"/>
            </StackPanel>
        </Grid>
    </Grid>
</Window>
'@

# Liefert $true bei Ja/OK. Ohne -Nein gibt es nur einen Knopf.
function Zeige-Meldung {
    param(
        [string]$Text,
        [string]$Kopf = 'UAC-Frei',
        [ValidateSet('Info', 'Fehler', 'Frage', 'Warnung')][string]$Art = 'Info',
        [string]$Ja = 'OK',
        [string]$Nein = ''
    )
    $f = Neues-Fenster $MELDUNG_XAML
    $f.Title = 'UAC-Frei'
    $f.Tag = $false
    $z = $f.FindName('Zeichen')
    switch ($Art) {
        'Fehler'  { $z.Text = [string][char]0xEA39; $z.Foreground = $f.FindResource('FehlerFg') }
        'Warnung' { $z.Text = [string][char]0xE7BA; $z.Foreground = $f.FindResource('WarnFg') }
        'Frage'   { $z.Text = [string][char]0xE9CE; $z.Foreground = $f.FindResource('Akzent') }
        default   { $z.Text = [string][char]0xE946; $z.Foreground = $f.FindResource('Akzent') }
    }
    $f.FindName('Kopfzeile').Text = $Kopf
    $f.FindName('Inhalt').Text = $Text
    # eigene Namen: $ja/$nein wären dieselben Variablen wie die Parameter -Ja/-Nein (Groß/Klein ist egal)
    $knopfJa = $f.FindName('BtnJa'); $knopfNein = $f.FindName('BtnNein')
    $knopfJa.Content = $Ja
    $knopfJa.Add_Click($SCHLIESSE_JA)
    if ($Nein) { $knopfNein.Content = $Nein; $knopfNein.Add_Click($SCHLIESSE_NEIN) }
    else { $knopfNein.Visibility = 'Collapsed'; $knopfJa.IsCancel = $true }
    Oeffne-Dialog $f
    [bool]$f.Tag
}

# ---------------------------------------------------------------- Hauptfenster

$HAUPT_XAML = @'
<Window {{Kopf}} Title="UAC-Frei" Width="1000" Height="700" MinWidth="800" MinHeight="540"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource Bg}" Foreground="{DynamicResource Text}">
    <Window.Resources>
        {{Ressourcen}}
        <DataTemplate x:Key="ZeilenVorlage">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Image Source="{Binding Bild}" Width="36" Height="36" Margin="2,0,16,0" VerticalAlignment="Center"
                       RenderOptions.BitmapScalingMode="HighQuality"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="{Binding Name}" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                    <TextBlock Text="{Binding Programm}" Foreground="{StaticResource Gedaempft}" FontSize="12.5"
                               Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                    <TextBlock Text="{Binding Lnk}" Foreground="{StaticResource Gedaempft}" FontSize="12.5"
                               Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                </StackPanel>
                <StackPanel Grid.Column="2" VerticalAlignment="Center" Margin="18,0,2,0">
                    <Border Background="{Binding ZustandBg}" CornerRadius="11" Padding="12,3,12,4" HorizontalAlignment="Right">
                        <TextBlock Text="{Binding Zustand}" Foreground="{Binding ZustandFg}" FontSize="12" FontWeight="SemiBold"/>
                    </Border>
                    <TextBlock Text="{Binding Angelegt}" Foreground="{StaticResource Gedaempft}" FontSize="11.5"
                               HorizontalAlignment="Right" Margin="0,6,3,0"/>
                </StackPanel>
            </Grid>
        </DataTemplate>
    </Window.Resources>

    <Grid Background="{StaticResource Bg}">
        <Grid Margin="26,22,26,14">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <!-- Kopf -->
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Image x:Name="KopfBild" Width="44" Height="44" Margin="0,0,16,0" VerticalAlignment="Center"
                       RenderOptions.BitmapScalingMode="HighQuality"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="UAC-Frei" FontFamily="Segoe UI Variable Display, Segoe UI" FontSize="23" FontWeight="SemiBold"/>
                    <TextBlock x:Name="Untertitel" Foreground="{StaticResource Gedaempft}" Margin="0,2,0,0"/>
                </StackPanel>
                <Button x:Name="BtnWaehlen" Grid.Column="2" Style="{StaticResource KnopfHaupt}" VerticalAlignment="Center">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Style="{StaticResource Zeichen}" Text="&#xE710;" FontSize="13"/>
                        <TextBlock Text="App aus dem Startmenü" FontWeight="SemiBold" VerticalAlignment="Center"/>
                    </StackPanel>
                </Button>
            </Grid>

            <!-- Hinweis ohne Adminrechte -->
            <Border x:Name="AdminHinweis" Grid.Row="1" Background="{StaticResource WarnBg}" CornerRadius="10"
                    Padding="14,10" Margin="0,18,0,0" Visibility="Collapsed">
                <StackPanel Orientation="Horizontal">
                    <TextBlock Style="{StaticResource Zeichen}" Text="&#xE7BA;" Foreground="{StaticResource WarnFg}" FontSize="16"/>
                    <TextBlock Foreground="{StaticResource WarnFg}" VerticalAlignment="Center"
                               Text="Ohne Adminrechte gestartet – Aufgaben lassen sich so nicht anlegen oder löschen."/>
                </StackPanel>
            </Border>

            <!-- Liste -->
            <Grid Grid.Row="2" Margin="0,20,0,0">
                <ListBox x:Name="Liste" Background="Transparent" BorderThickness="0" Padding="0"
                         ItemContainerStyle="{StaticResource Karte}" ItemTemplate="{StaticResource ZeilenVorlage}"
                         ScrollViewer.HorizontalScrollBarVisibility="Disabled" ScrollViewer.CanContentScroll="False"
                         Foreground="{StaticResource Text}"/>
                <StackPanel x:Name="Leer" VerticalAlignment="Center" HorizontalAlignment="Center" Visibility="Collapsed">
                    <TextBlock FontFamily="{StaticResource Symbole}" Text="&#xEA18;" FontSize="46" HorizontalAlignment="Center"
                               Foreground="{StaticResource Rand}"/>
                    <TextBlock Text="Noch nichts umgebaut" FontSize="17" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,14,0,0"/>
                    <TextBlock HorizontalAlignment="Center" TextAlignment="Center" Margin="0,6,0,0" Foreground="{StaticResource Gedaempft}"
                               Text="Wähle oben eine App aus dem Startmenü aus. Danach startet&#x0a;sie von dort (und vom Desktop) ohne Abfrage als Administrator."/>
                </StackPanel>
            </Grid>

            <!-- Aktionen -->
            <Grid Grid.Row="3" Margin="0,10,0,0">
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                    <Button x:Name="BtnTesten" Style="{StaticResource Knopf}" Margin="0,0,8,0" ToolTip="Startet das Programm über die Aufgabe (auch per Doppelklick)">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Style="{StaticResource Zeichen}" Text="&#xE768;"/>
                            <TextBlock Text="Starten" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnOrdner" Style="{StaticResource Knopf}" Margin="0,0,8,0" ToolTip="Zeigt die Verknüpfung im Explorer">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Style="{StaticResource Zeichen}" Text="&#xE838;"/>
                            <TextBlock Text="Im Explorer zeigen" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnZurueck" Style="{StaticResource Knopf}" ToolTip="Verknüpfung wiederherstellen und Aufgabe löschen (Entf)">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Style="{StaticResource Zeichen}" Text="&#xE7A7;"/>
                            <TextBlock Text="Zurücknehmen" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                </StackPanel>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                    <Button x:Name="BtnPlanung" Style="{StaticResource Knopf}" Margin="0,0,8,0" ToolTip="Öffnet die Aufgabenplanung von Windows">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Style="{StaticResource Zeichen}" Text="&#xE787;"/>
                            <TextBlock Text="Aufgabenplanung" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnLaden" Style="{StaticResource Knopf}" Padding="11,0" Margin="0,0,8,0" ToolTip="Aktualisieren (F5)">
                        <TextBlock Style="{StaticResource Zeichen}" Text="&#xE72C;" Margin="0"/>
                    </Button>
                    <Button x:Name="BtnProtokoll" Style="{StaticResource Knopf}" Padding="11,0" ToolTip="Protokoll ein- oder ausblenden">
                        <TextBlock Style="{StaticResource Zeichen}" Text="&#xE8FD;" Margin="0"/>
                    </Button>
                </StackPanel>
            </Grid>

            <!-- Protokoll -->
            <Border x:Name="ProtokollKasten" Grid.Row="4" Style="{StaticResource Kasten}" Padding="12,8" Margin="0,10,0,0" Visibility="Collapsed">
                <TextBox x:Name="ProtokollText" Height="110" IsReadOnly="True" BorderThickness="0" Background="Transparent"
                         Foreground="{StaticResource Gedaempft}" FontFamily="Cascadia Mono, Consolas" FontSize="12"
                         VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
            </Border>

            <!-- Statuszeile -->
            <TextBlock x:Name="Status" Grid.Row="5" Foreground="{StaticResource Gedaempft}" FontSize="12"
                       Margin="2,10,0,0" TextTrimming="CharacterEllipsis"/>
        </Grid>
    </Grid>
</Window>
'@

$Fenster = Neues-Fenster $HAUPT_XAML
$script:Fenster = $Fenster

$Liste           = $Fenster.FindName('Liste')
$Leer            = $Fenster.FindName('Leer')
$Untertitel      = $Fenster.FindName('Untertitel')
$Status          = $Fenster.FindName('Status')
$AdminHinweis    = $Fenster.FindName('AdminHinweis')
$ProtokollKasten = $Fenster.FindName('ProtokollKasten')
$ProtokollText   = $Fenster.FindName('ProtokollText')
$BtnWaehlen      = $Fenster.FindName('BtnWaehlen')
$BtnTesten       = $Fenster.FindName('BtnTesten')
$BtnOrdner       = $Fenster.FindName('BtnOrdner')
$BtnZurueck      = $Fenster.FindName('BtnZurueck')
$BtnPlanung      = $Fenster.FindName('BtnPlanung')
$BtnLaden        = $Fenster.FindName('BtnLaden')
$BtnProtokoll    = $Fenster.FindName('BtnProtokoll')
$Fenster.FindName('KopfBild').Source = $script:Symbol

function Protokoll([string]$Text) {
    $ProtokollText.AppendText(('[{0}] {1}{2}' -f (Get-Date -Format 'HH:mm:ss'), $Text, [Environment]::NewLine))
    $ProtokollText.ScrollToEnd()
    $Status.Text = $Text
}

function Zeige-Fehler([string]$Text) {
    Protokoll "FEHLER: $Text"
    [void](Zeige-Meldung -Text $Text -Kopf 'Das hat nicht geklappt' -Art Fehler)
}

function Setze-Knoepfe {
    $gewaehlt = ($null -ne $Liste.SelectedItem)
    $BtnTesten.IsEnabled = $gewaehlt
    $BtnOrdner.IsEnabled = $gewaehlt
    $BtnZurueck.IsEnabled = $gewaehlt
}

function Lade-Liste {
    $eintraege = @()
    try { $eintraege = @(Lade-Eintraege) } catch { Zeige-Fehler $_.Exception.Message }

    $zeilen = New-Object System.Collections.ArrayList
    foreach ($e in $eintraege) {
        $zustand = 'nicht prüfbar'
        try { $zustand = Hole-Zustand $e } catch { }
        $ok = ($zustand -eq 'in Ordnung')

        $datum = [string]$e.Angelegt
        try { $datum = [datetime]::ParseExact($datum, 'yyyy-MM-dd HH:mm:ss', $null).ToString('dd.MM.yyyy') } catch { }

        $z = New-Object UacFrei.Zeile
        $z.Name      = [IO.Path]::GetFileNameWithoutExtension([string]$e.Lnk)
        $z.Programm  = [string]$e.Programm
        $z.Lnk       = [string]$e.Lnk
        $z.Zustand   = if ($ok) { 'ohne Abfrage' } else { $zustand }
        $z.Angelegt  = $datum
        $ort = if (Test-ImStartmenue ([string]$e.Lnk)) { 'Startmenü' }
               elseif ([string]$e.Lnk -match '\\User Pinned\\') { 'Taskleiste' }
               elseif ([string]$e.Lnk -match '\\Desktop\\') { 'Desktop' }
               else { 'Verknüpfung' }
        $z.Hinweis   = "$ort · Aufgabe: $($e.Aufgabenpfad)"
        $z.Bild      = Hole-VerknuepfungsBild ([string]$e.Symbol) ([string]$e.Programm)
        $z.ZustandBg = $Fenster.FindResource($(if ($ok) { 'OkBg' } else { 'FehlerBg' }))
        $z.ZustandFg = $Fenster.FindResource($(if ($ok) { 'OkFg' } else { 'FehlerFg' }))
        $z.Eintrag   = $e
        [void]$zeilen.Add($z)
    }
    $Liste.ItemsSource = $zeilen
    Zeige-Anzahl $zeilen.Count @($zeilen | Where-Object { $_.Zustand -ne 'ohne Abfrage' }).Count
    Setze-Knoepfe
}

function Zeige-Anzahl([int]$Anzahl, [int]$Probleme = 0) {
    $Leer.Visibility = if ($Anzahl -eq 0) { 'Visible' } else { 'Collapsed' }
    $text = switch ($Anzahl) {
        0       { 'Programme ohne UAC-Abfrage starten' }
        1       { '1 Verknüpfung umgebaut' }
        default { "$Anzahl Verknüpfungen umgebaut" }
    }
    if ($Probleme -gt 0) { $text += " · $Probleme mit Problem" }
    $Untertitel.Text = $text
}

function Hole-Auswahl {
    if ($null -eq $Liste.SelectedItem) { return $null }
    $Liste.SelectedItem.Eintrag
}

# ---------------------------------------------------------------- Bestätigung vor dem Umbau

$UMBAU_XAML = @'
<Window {{Kopf}} Title="Verknüpfung umbauen" Width="660" SizeToContent="Height" MaxHeight="860" ResizeMode="NoResize"
        ShowInTaskbar="False" Background="{DynamicResource Bg}" Foreground="{DynamicResource Text}">
    <Window.Resources>{{Ressourcen}}</Window.Resources>
    <Grid Background="{StaticResource Bg}">
        <Grid Margin="24,22,24,20">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Image x:Name="Bild" Width="40" Height="40" Margin="0,0,14,0" RenderOptions.BitmapScalingMode="HighQuality"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock x:Name="Name" FontFamily="Segoe UI Variable Display, Segoe UI" FontSize="19" FontWeight="SemiBold"
                               TextTrimming="CharacterEllipsis"/>
                    <TextBlock Text="Künftig ohne UAC-Abfrage starten?" Foreground="{StaticResource Gedaempft}" Margin="0,1,0,0"/>
                </StackPanel>
            </Grid>

            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="0,18,0,0">
                <StackPanel>
                    <Border Style="{StaticResource Kasten}">
                        <Grid x:Name="Details">
                            <Grid.ColumnDefinitions><ColumnDefinition Width="128"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                        </Grid>
                    </Border>

                    <TextBlock Text="DAS PASSIERT" FontSize="11" FontWeight="SemiBold" Foreground="{StaticResource Gedaempft}" Margin="2,16,0,6"/>
                    <Border Style="{StaticResource Kasten}">
                        <Grid x:Name="Danach">
                            <Grid.ColumnDefinitions><ColumnDefinition Width="128"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                        </Grid>
                    </Border>

                    <Border x:Name="HinweisKasten" CornerRadius="10" Padding="16,12" Margin="0,14,0,0">
                        <StackPanel x:Name="Hinweise"/>
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <Grid Grid.Row="2" Margin="0,20,0,0">
                <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <TextBlock TextWrapping="Wrap" Foreground="{StaticResource Gedaempft}" FontSize="12" VerticalAlignment="Center" Margin="2,0,16,0"
                           Text="Gilt nur beim Start über diese Verknüpfung. Das Original wird gesichert und lässt sich zurücknehmen."/>
                <StackPanel Grid.Column="1" Orientation="Horizontal">
                    <Button x:Name="BtnNein" Style="{StaticResource Knopf}" Content="Abbrechen" MinWidth="104" Height="38" IsCancel="True"/>
                    <Button x:Name="BtnJa" Style="{StaticResource KnopfHaupt}" MinWidth="104" Margin="8,0,0,0">
                        <TextBlock Text="Umbauen" FontWeight="SemiBold"/>
                    </Button>
                </StackPanel>
            </Grid>
        </Grid>
    </Grid>
</Window>
'@

function Fuege-Zeile($F, $Gitter, [string]$Titel, [string]$Wert) {
    $nr = $Gitter.RowDefinitions.Count
    $rd = New-Object Windows.Controls.RowDefinition
    $rd.Height = [Windows.GridLength]::Auto
    $Gitter.RowDefinitions.Add($rd)

    $a = New-Object Windows.Controls.TextBlock
    $a.Text = $Titel
    $a.Foreground = $F.FindResource('Gedaempft')
    $a.Margin = New-Object Windows.Thickness(0, 4, 12, 4)
    [Windows.Controls.Grid]::SetRow($a, $nr)

    $b = New-Object Windows.Controls.TextBlock
    $b.Text = $Wert
    $b.TextWrapping = 'Wrap'
    $b.Margin = New-Object Windows.Thickness(0, 4, 0, 4)
    [Windows.Controls.Grid]::SetRow($b, $nr)
    [Windows.Controls.Grid]::SetColumn($b, 1)

    [void]$Gitter.Children.Add($a)
    [void]$Gitter.Children.Add($b)
}

function Fuege-Hinweis($F, $Stapel, [int]$Zeichen, [string]$Text, [string]$Farbe) {
    $g = New-Object Windows.Controls.Grid
    foreach ($breite in @([Windows.GridLength]::Auto, (New-Object Windows.GridLength(1, 'Star')))) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = $breite
        $g.ColumnDefinitions.Add($cd)
    }
    if ($Stapel.Children.Count -gt 0) { $g.Margin = New-Object Windows.Thickness(0, 10, 0, 0) }

    $z = New-Object Windows.Controls.TextBlock
    $z.FontFamily = $F.FindResource('Symbole')
    $z.Text = [string][char]$Zeichen
    $z.FontSize = 16
    $z.Foreground = $F.FindResource($Farbe)
    $z.Margin = New-Object Windows.Thickness(0, 2, 12, 0)

    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Text
    $t.TextWrapping = 'Wrap'
    $t.LineHeight = 19
    $t.Foreground = $F.FindResource($Farbe)
    [Windows.Controls.Grid]::SetColumn($t, 1)

    [void]$g.Children.Add($z)
    [void]$g.Children.Add($t)
    [void]$Stapel.Children.Add($g)
}

function Zeige-UmbauDialog($P) {
    $v = $P.Verknuepfung
    $f = Neues-Fenster $UMBAU_XAML
    $f.Tag = $false

    $f.FindName('Name').Text = [IO.Path]::GetFileNameWithoutExtension($v.Pfad)
    $f.FindName('Bild').Source = Hole-VerknuepfungsBild ([string]$v.Symbol) ([string]$v.Ziel)

    $details = $f.FindName('Details')
    Fuege-Zeile $f $details 'Verknüpfung' $v.Pfad
    Fuege-Zeile $f $details 'Programm' $v.Ziel
    if ($v.Argumente)     { Fuege-Zeile $f $details 'Argumente' $v.Argumente }
    if ($v.Arbeitsordner) { Fuege-Zeile $f $details 'Arbeitsordner' $v.Arbeitsordner }
    Fuege-Zeile $f $details 'Rechtebedarf' $P.Rechtebedarf

    $danach = $f.FindName('Danach')
    Fuege-Zeile $f $danach 'Neue Aufgabe' "UAC-Frei\$($P.Aufgabenname) – höchste Privilegien, startet nur auf Abruf"
    Fuege-Zeile $f $danach 'Verknüpfung' 'startet künftig diese Aufgabe; Name und Symbol bleiben'
    $weitere = @($P.Weitere)
    if ($weitere.Count) {
        Fuege-Zeile $f $danach 'Ebenso umgebaut' (($weitere | ForEach-Object { $_ }) -join [Environment]::NewLine)
    }
    if ($v.AlsAdmin) { Fuege-Zeile $f $danach 'Admin-Haken' 'wird entfernt – sonst würde Windows weiter nachfragen' }

    $kasten = $f.FindName('HinweisKasten')
    $stapel = $f.FindName('Hinweise')
    $warnungen = @($P.Warnungen)
    if ($warnungen.Count) {
        $kasten.Background = $f.FindResource('WarnBg')
        foreach ($w in $warnungen) { Fuege-Hinweis $f $stapel 0xE7BA $w 'WarnFg' }
    } else {
        $kasten.Background = $f.FindResource('OkBg')
        Fuege-Hinweis $f $stapel 0xE930 'Keine Auffälligkeiten: Das Programm liegt in einem Ordner, den nur Administratoren ändern können.' 'OkFg'
    }

    $ja = $f.FindName('BtnJa'); $nein = $f.FindName('BtnNein')
    $ja.Add_Click($SCHLIESSE_JA)
    $nein.Add_Click($SCHLIESSE_NEIN)
    # bei Warnungen liegt der Fokus auf „Abbrechen“, sonst löst Enter den Umbau aus
    if ($warnungen.Count) { [Windows.Input.FocusManager]::SetFocusedElement($f, $nein) }
    else { $ja.IsDefault = $true; [Windows.Input.FocusManager]::SetFocusedElement($f, $ja) }

    Oeffne-Dialog $f
    [bool]$f.Tag
}

# ---------------------------------------------------------------- Aktionen

function Aktion-Waehlen {
    if (-not (Test-Erhoeht)) {
        Zeige-Fehler 'Ohne Adminrechte lässt sich keine Aufgabe anlegen. Bitte über die Desktop-Verknüpfung oder „UAC-Frei starten.cmd“ starten.'
        return
    }
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = 'App im Startmenü auswählen'
    $dlg.Filter = 'Verknüpfungen (*.lnk)|*.lnk|Alle Dateien (*.*)|*.*'
    $dlg.Multiselect = $true
    $dlg.DereferenceLinks = $false   # sonst liefert der Dialog das Ziel statt der .lnk
    # Startmenü für alle Benutzer – dort liegen die meisten Apps; das eigene Startmenü und der
    # Desktop stehen links als Schnellzugriff
    $start = [Environment]::GetFolderPath('CommonPrograms')
    if (-not $start -or -not (Test-Path -LiteralPath $start)) { $start = [Environment]::GetFolderPath('Programs') }
    $dlg.InitialDirectory = $start
    try {
        foreach ($o in @([Environment]::GetFolderPath('CommonPrograms'), [Environment]::GetFolderPath('Programs'),
                         [Environment]::GetFolderPath('Desktop'))) {
            if ($o -and (Test-Path -LiteralPath $o)) { $dlg.CustomPlaces.Add((New-Object Microsoft.Win32.FileDialogCustomPlace($o))) }
        }
    } catch { }
    if (-not $dlg.ShowDialog($Fenster)) { return }

    $erledigt = @()
    foreach ($pfad in $dlg.FileNames) {
        $name = [IO.Path]::GetFileName($pfad)
        # schon als weitere Verknüpfung einer vorher gewählten App mit umgebaut
        if ($erledigt -contains $pfad) { continue }
        try {
            $p = Pruefe-Verknuepfung $pfad
            if ($p.Fehler) { Zeige-Fehler "${name}: $($p.Fehler)"; continue }
            if (-not (Zeige-UmbauDialog $p)) { Protokoll "Abgebrochen: $name"; continue }
            $r = Baue-UmMitWeiteren $p
            foreach ($e in @($r.Eintraege)) {
                $erledigt += $e.Lnk
                Protokoll "Umgebaut: $($e.Lnk) startet jetzt über die Aufgabe $($e.Aufgabenpfad)"
            }
            foreach ($m in @($r.Fehler)) { Protokoll "Nicht umgebaut: $m" }
            if (@($r.Fehler).Count) {
                Zeige-Fehler ("$name ist umgebaut, aber nicht jede weitere Verknüpfung:" + [Environment]::NewLine + (@($r.Fehler) -join [Environment]::NewLine))
            }
        } catch {
            Zeige-Fehler "${name}: $($_.Exception.Message)"
        }
    }
    Lade-Liste
}

function Aktion-Zurueck {
    $e = Hole-Auswahl; if (-not $e) { return }
    if (-not (Test-Erhoeht)) { Zeige-Fehler 'Ohne Adminrechte lässt sich die Aufgabe nicht löschen.'; return }
    $name = [IO.Path]::GetFileNameWithoutExtension([string]$e.Lnk)
    $anzahl = 1
    try { $anzahl = [Math]::Max(1, @(Hole-Geschwister $e).Count) } catch { }
    $text = if ($anzahl -gt 1) {
        "Alle $anzahl Verknüpfungen dieser App (Startmenü, Desktop, Taskleiste) zeigen danach wieder direkt auf das Programm, die Aufgabe wird gelöscht. Windows fragt dann wieder nach."
    } else {
        'Die Verknüpfung zeigt danach wieder direkt auf das Programm, die Aufgabe wird gelöscht. Windows fragt dann wieder nach.'
    }
    $ok = Zeige-Meldung -Art Frage -Kopf "„$name“ zurücknehmen?" -Ja 'Zurücknehmen' -Nein 'Abbrechen' -Text $text
    if (-not $ok) { return }
    try { foreach ($m in (Nimm-ZurueckAlle $e)) { Protokoll $m } } catch { Zeige-Fehler $_.Exception.Message }
    Lade-Liste
}

function Aktion-Testen {
    $e = Hole-Auswahl; if (-not $e) { return }
    try {
        Starte-Aufgabe $e.Aufgabe
        Protokoll "Gestartet über die Aufgabe $($e.Aufgabenpfad)"
    } catch { Zeige-Fehler $_.Exception.Message }
}

function Aktion-Ordner {
    $e = Hole-Auswahl; if (-not $e) { return }
    try {
        if (Test-Path -LiteralPath $e.Lnk) { Start-Process explorer.exe "/select,`"$($e.Lnk)`"" }
        else { Zeige-Fehler "Die Verknüpfung gibt es nicht mehr: $($e.Lnk)" }
    } catch { Zeige-Fehler $_.Exception.Message }
}

$BtnWaehlen.Add_Click({ Aktion-Waehlen })
$BtnZurueck.Add_Click({ Aktion-Zurueck })
$BtnTesten.Add_Click({ Aktion-Testen })
$BtnOrdner.Add_Click({ Aktion-Ordner })
$BtnPlanung.Add_Click({ try { Start-Process taskschd.msc } catch { Zeige-Fehler $_.Exception.Message } })
$BtnLaden.Add_Click({ Lade-Liste; Protokoll 'Liste aktualisiert' })
$BtnProtokoll.Add_Click({
    $ProtokollKasten.Visibility = if ($ProtokollKasten.Visibility -eq 'Visible') { 'Collapsed' } else { 'Visible' }
    $ProtokollText.ScrollToEnd()
})
$Liste.Add_SelectionChanged({ Setze-Knoepfe })
$Liste.Add_MouseDoubleClick({ if ($Liste.SelectedItem) { Aktion-Testen } })
$Fenster.Add_KeyDown({
    if ($_.Key -eq 'F5') { Lade-Liste; Protokoll 'Liste aktualisiert' }
    elseif ($_.Key -eq 'Delete' -and $Liste.SelectedItem) { Aktion-Zurueck }
})

# ---------------------------------------------------------------- Start

if (-not (Test-Erhoeht)) { $AdminHinweis.Visibility = 'Visible' }
Lade-Liste
Protokoll "Bereit – Daten liegen in $($script:DatenOrdner)"

if (-not $OhneAnzeige) { [void]$Fenster.ShowDialog() }
