#requires -version 5.1
# BitLocker Monitor GUI. READ ONLY - never modifies BitLocker settings.
# Compatible with Windows PowerShell 5.1 on Windows 11.
param([ValidateRange(3,120)][int]$IntervalSeconds = 10)

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="BitLocker Monitor" Width="480" Height="610" MinWidth="460" MinHeight="480" WindowStartupLocation="CenterScreen" Background="Transparent" AllowsTransparency="True" WindowStyle="None" ResizeMode="CanMinimize" Topmost="True" ShowInTaskbar="True" FontFamily="Segoe UI">
 <Window.Resources>
  <Style TargetType="Button" x:Key="TitleButton"><Setter Property="Foreground" Value="#CCD9EC"/><Setter Property="Background" Value="#23314B"/><Setter Property="BorderThickness" Value="0"/><Setter Property="FontSize" Value="15"/><Setter Property="Width" Value="34"/><Setter Property="Height" Value="30"/><Setter Property="Margin" Value="4,0,0,0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border CornerRadius="8" Background="{TemplateBinding Background}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border></ControlTemplate></Setter.Value></Setter></Style>
 </Window.Resources>
 <Border CornerRadius="17" Background="#131E30" BorderBrush="#3A516A" BorderThickness="1" Padding="20">
  <Border.Effect><DropShadowEffect BlurRadius="28" Color="#000000" ShadowDepth="6" Opacity="0.5"/></Border.Effect>
  <DockPanel LastChildFill="True">
   <Grid DockPanel.Dock="Top" x:Name="TopBar" Margin="0,0,0,14" Height="47" Background="Transparent">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center"><TextBlock Text="BITLOCKER  /  MONITOR" Foreground="#F3F8FF" FontSize="18" FontWeight="Bold"/><TextBlock Text="Расшифровка дисков • только просмотр" Foreground="#93A7BD" FontSize="11"/></StackPanel>
    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="PinButton" Style="{StaticResource TitleButton}" ToolTip="Поверх остальных окон: включено" Content="📌"/><Button x:Name="MinButton" Style="{StaticResource TitleButton}" ToolTip="Свернуть" Content="—"/><Button x:Name="CloseButton" Style="{StaticResource TitleButton}" Background="#643345" ToolTip="Закрыть" Content="×"/></StackPanel>
   </Grid>
   <Grid DockPanel.Dock="Top" Margin="0,0,0,15" Height="66"><Border Background="#1F3047" CornerRadius="10"/><Grid Margin="14,10"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="ОБЩИЙ СТАТУС" Foreground="#9BAEC3" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="OverallText" Text="Запуск мониторинга..." Foreground="#E4EEFF" FontSize="15" FontWeight="SemiBold" Margin="0,5,0,0"/></StackPanel><StackPanel Grid.Column="1" HorizontalAlignment="Right"><TextBlock x:Name="UpdatedText" Text="—" Foreground="#B6D2F8" FontSize="12" HorizontalAlignment="Right"/><TextBlock x:Name="RefreshText" Text="Обновление: 10 сек" Foreground="#8CA7BD" FontSize="10" HorizontalAlignment="Right" Margin="0,6,0,0"/></StackPanel></Grid></Grid>
   <StackPanel DockPanel.Dock="Bottom" Margin="0,12,0,0"><TextBlock x:Name="FooterText" Foreground="#8FA4BD" FontSize="11" TextWrapping="Wrap" Text="Прогноз по фактической скорости; первые минуты он может быть неточным."/><TextBlock Text="Перемещение: за заголовок  •  Закрепление: кнопка справа" Foreground="#617B96" FontSize="10" Margin="0,6,0,0"/></StackPanel>
   <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="VolumeList"/></ScrollViewer>
  </DockPanel>
 </Border>
</Window>
'@
$reader = [System.Xml.XmlNodeReader]::new($xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)
$names = 'TopBar','PinButton','MinButton','CloseButton','OverallText','UpdatedText','RefreshText','FooterText','VolumeList'
foreach ($n in $names) { Set-Variable -Name $n -Value $window.FindName($n) -Scope Script }
$TopBar.Add_MouseLeftButtonDown({ if ($_.LeftButton -eq 'Pressed') { $window.DragMove() } })
$CloseButton.Add_Click({ $window.Close() })
$MinButton.Add_Click({ $window.WindowState = 'Minimized' })
$PinButton.Add_Click({
 $window.Topmost = -not $window.Topmost
 $PinButton.Opacity = $(if ($window.Topmost) { 1.0 } else { 0.40 })
 $PinButton.ToolTip = $(if ($window.Topmost) { 'Поверх остальных окон: включено' } else { 'Поверх остальных окон: выключено' })
})

function New-Label([string]$text,[int]$size,[string]$color,[bool]$bold=$false) {
 $t = [System.Windows.Controls.TextBlock]::new()
 $t.Text=$text; $t.FontSize=$size; $t.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString($color)
 if ($bold) {$t.FontWeight='SemiBold'}
 return $t
}
function New-DiskCard([string]$drive) {
 $border=[System.Windows.Controls.Border]::new()
 $border.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#1B2A40')
 $border.CornerRadius='11'; $border.Margin='0,0,0,11'; $border.Padding='14'
 $stack=[System.Windows.Controls.StackPanel]::new()
 $heading=[System.Windows.Controls.DockPanel]::new()
 $pct=New-Label '0,0%' 21 '#EDF6FF' $true; $pct.HorizontalAlignment='Right'; [System.Windows.Controls.DockPanel]::SetDock($pct,'Right')
 $null=$heading.Children.Add($pct)
 $diskLabel=New-Label "Диск $drive" 16 '#F0F5FF' $true; $null=$heading.Children.Add($diskLabel)
 $null=$stack.Children.Add($heading)
 $track=[System.Windows.Controls.Border]::new();$track.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#334761');$track.CornerRadius='5';$track.Height=9;$track.Margin='0,12,0,11';$track.HorizontalAlignment='Stretch';$track.ClipToBounds=$true
 $fill=[System.Windows.Controls.Border]::new();$fill.HorizontalAlignment='Left';$fill.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#48CBAC');$fill.CornerRadius='5';$fill.Height=9;$fill.Width=0
 $null=$track.Child=$fill
 $null=$stack.Children.Add($track)
 $description=New-Label 'Определение состояния...' 12 '#B2C3D7'; $null=$stack.Children.Add($description)
 $border.Child=$stack
 $null=$VolumeList.Children.Add($border)
 # progress fill follows track sizing, including when resizing the window
 $track.Add_SizeChanged({ $fill.Width=[math]::Max(0,$track.ActualWidth * $border.Tag / 100) }.GetNewClosure())
 return @{ Border=$border; Fill=$fill; Track=$track; Pct=$pct; Desc=$description }
}
function Time-Left([double]$minutes) {
 if ([double]::IsNaN($minutes) -or [double]::IsInfinity($minutes) -or $minutes -lt 0) { return 'расчёт...' }
 if ($minutes -ge 1440) { return ('~{0} д {1} ч' -f [math]::Floor($minutes/1440),[math]::Floor(($minutes%1440)/60)) }
 if ($minutes -ge 60) { return ('~{0} ч {1} мин' -f [math]::Floor($minutes/60),[math]::Ceiling($minutes%60)) }
 return ('~{0} мин' -f [math]::Max(1,[math]::Ceiling($minutes)))
}
$cards=@{}; $history=@{}; $running=$null; $lastStart=[datetime]::MinValue
# Dedicated worker runspace prevents UI blocking while querying BitLocker.
$rs=[runspacefactory]::CreateRunspace(); $rs.ApartmentState='MTA'; $rs.ThreadOptions='ReuseThread'; $rs.Open()
$workerText=@'
$ErrorActionPreference = 'Stop'
Get-BitLockerVolume | Where-Object { $_.MountPoint -match '^[A-Za-z]:$' } | Sort-Object MountPoint | ForEach-Object {
 [pscustomobject]@{ Drive=[string]$_.MountPoint; Encrypted=[double]$_.EncryptionPercentage; Status=[string]$_.VolumeStatus; Protection=[string]$_.ProtectionStatus }
}
'@
function Start-Refresh {
 $ps=[powershell]::Create(); $ps.Runspace=$rs; $null=$ps.AddScript($workerText)
 $async=$ps.BeginInvoke()
 $script:running=@{ PS=$ps; Async=$async }; $script:lastStart=Get-Date
 $RefreshText.Text="Обновление: $IntervalSeconds сек"
}
function Update-Disks($data) {
 $now=Get-Date
 $decryption=0; $complete=0; $waiting=0
 foreach ($v in @($data)) {
  $drive=[string]$v.Drive
  if (-not $cards.ContainsKey($drive)) {$cards[$drive]=New-DiskCard $drive}
  $card=$cards[$drive]
  $state=[string]$v.Status; $encrypted=[math]::Max(0,[math]::Min(100,[double]$v.Encrypted))
  $done=100-$encrypted
  if (-not $history.ContainsKey($drive)) { $history[$drive]=[System.Collections.Generic.List[object]]::new() }
  $samples=$history[$drive]
  $samples.Add([pscustomobject]@{ Time=$now; Done=$done })
  while ($samples.Count -gt 18) {$samples.RemoveAt(0)}
  $rate=0.0
  # Compare with an earlier distinct sample to reduce the effect of rounded percentages.
  if ($samples.Count -ge 2) {
   $old=$samples[0]; $mins=($now-$old.Time).TotalMinutes
   if ($mins -ge 0.15) { $rate=[math]::Max(0,($done-$old.Done)/$mins) }
  }
  $card.Pct.Text=('{0:N1}%' -f $done)
  $card.Border.Tag=$done
  $card.Fill.Width=[math]::Max(0,$card.Track.ActualWidth*$done/100)
  if ($state -eq 'FullyDecrypted') {
   $card.Desc.Text='Готово • BitLocker полностью снят'; $card.Fill.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#47D99F');$complete++
  } elseif ($state -eq 'DecryptionInProgress') {
   $decryption++
   if ($rate -gt 0.005) { $card.Desc.Text=('{0:N2}%/мин   •   осталось {1}' -f $rate,(Time-Left ((100-$done)/$rate))) }
   else { $card.Desc.Text='Расшифровка • вычисляю скорость и время...' }
  } else {
   $waiting++; $card.Desc.Text="Состояние: $state (не расшифровывается)"
   $card.Fill.Background=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#E7B568')
  }
 }
 $OverallText.Text= if ($decryption -gt 0) { "Расшифровка: $decryption  •  Готово: $complete" } elseif ($waiting -gt 0) { "Готово: $complete  •  Другие: $waiting" } else { 'Все диски расшифрованы' }
 $UpdatedText.Text=$now.ToString('HH:mm:ss')
 if (@($data).Count -eq 0) {$OverallText.Text='Не обнаружены диски с буквами'}
}
$timer=[System.Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
 if ($null -ne $script:running) {
  if ($script:running.Async.IsCompleted) {
   try {
    $data=@($script:running.PS.EndInvoke($script:running.Async))
    if ($script:running.PS.HadErrors) { throw 'Не удалось прочитать состояние BitLocker. Запустите от администратора.' }
    Update-Disks $data
    $FooterText.Text='Прогноз рассчитывается по динамике последних ~3 минут и может изменяться при нагрузке на диски.'
   } catch {
    $OverallText.Text='Ошибка чтения состояния'; $FooterText.Text=[string]$_.Exception.Message
   } finally { $script:running.PS.Dispose(); $script:running=$null }
  }
 } elseif (((Get-Date)-$script:lastStart).TotalSeconds -ge $IntervalSeconds) { Start-Refresh }
})
$window.Add_Closed({
 $timer.Stop()
 if ($null -ne $script:running) {try {$script:running.PS.Stop()}catch{};try{$script:running.PS.Dispose()}catch{}}
 try {$rs.Close();$rs.Dispose()}catch{}
})
$timer.Start();Start-Refresh
$null=$window.ShowDialog()
