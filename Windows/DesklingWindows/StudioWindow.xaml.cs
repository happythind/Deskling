using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;
using DesklingWindows.Engine;
using DesklingWindows.Models;

namespace DesklingWindows
{
    public partial class StudioWindow : Window
    {
        private readonly DesklingWorld _world;
        private readonly DispatcherTimer _statsTimer;
        private bool _allowRealClose;
        private bool _isInitializing = true;

        public StudioWindow(DesklingWorld world)
        {
            InitializeComponent();
            _world = world;

            _statsTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1.2) };
            _statsTimer.Tick += (_, _) => UpdateSensingStats();
            _statsTimer.Start();

            RebuildCharacterGrid();
            SyncControlStates();
            _isInitializing = false;
        }

        public void PrepareForShutdown()
        {
            _allowRealClose = true;
            _statsTimer.Stop();
        }

        protected override void OnClosing(CancelEventArgs e)
        {
            if (!_allowRealClose)
            {
                e.Cancel = true;
                Hide();
                return;
            }
            base.OnClosing(e);
        }

        private void RebuildCharacterGrid()
        {
            CharacterGrid.Children.Clear();
            var lang = _world.Settings.Language;
            var active = _world.Settings.ActiveRoster;

            foreach (var meta in SpeciesCatalog.All)
            {
                bool isSelected = active.Contains(meta.Id);

                var card = new Border
                {
                    Background = new SolidColorBrush(isSelected ? Color.FromRgb(14, 116, 144) : Color.FromRgb(30, 41, 59)),
                    BorderBrush = new SolidColorBrush(isSelected ? Color.FromRgb(56, 189, 248) : Color.FromRgb(51, 65, 85)),
                    BorderThickness = new Thickness(isSelected ? 2 : 1),
                    CornerRadius = new CornerRadius(12),
                    Padding = new Thickness(12, 10, 12, 10),
                    Margin = new Thickness(5),
                    Cursor = System.Windows.Input.Cursors.Hand
                };

                var sp = new StackPanel();
                var topRow = new DockPanel();
                topRow.Children.Add(new TextBlock
                {
                    Text = $"{meta.Emoji}  {meta.Name}",
                    FontSize = 14,
                    FontWeight = FontWeights.Bold,
                    Foreground = Brushes.White
                });

                var badge = new TextBlock
                {
                    Text = isSelected ? "✓ ON" : "+ Add",
                    FontSize = 11,
                    FontWeight = FontWeights.Bold,
                    Foreground = new SolidColorBrush(isSelected ? Color.FromRgb(186, 230, 253) : Color.FromRgb(148, 163, 184)),
                    HorizontalAlignment = HorizontalAlignment.Right
                };
                DockPanel.SetDock(badge, Dock.Right);
                topRow.Children.Add(badge);

                sp.Children.Add(topRow);
                sp.Children.Add(new TextBlock
                {
                    Text = lang == AppLanguage.Punjabi ? meta.SubtitlePa : meta.SubtitleEn,
                    FontSize = 11.5,
                    Foreground = new SolidColorBrush(isSelected ? Color.FromRgb(224, 242, 254) : Color.FromRgb(148, 163, 184)),
                    Margin = new Thickness(0, 4, 0, 0),
                    TextTrimming = TextTrimming.CharacterEllipsis
                });

                card.Child = sp;
                var speciesId = meta.Id;
                card.MouseLeftButtonUp += (_, _) => ToggleSpecies(speciesId);
                CharacterGrid.Children.Add(card);
            }

            ActiveCountLabel.Text = $"{_world.Settings.ActiveRoster.Count} / 6 Active";
        }

        private void ToggleSpecies(CharacterSpecies sp)
        {
            var next = new List<CharacterSpecies>(_world.Settings.ActiveRoster);
            if (next.Contains(sp))
            {
                if (next.Count > 1) next.Remove(sp);
            }
            else if (next.Count < 6)
            {
                next.Add(sp);
            }
            _world.SyncRoster(next);
            RebuildCharacterGrid();
        }

        private void SyncControlStates()
        {
            var activeBg = new SolidColorBrush(Color.FromRgb(2, 132, 199));
            var idleBg = new SolidColorBrush(Color.FromRgb(30, 41, 59));

            bool is3D = _world.Settings.RenderDimension == RenderDimension.ThreeD;
            Btn2D.Background = is3D ? idleBg : activeBg;
            Btn3D.Background = is3D ? activeBg : idleBg;

            bool isPa = _world.Settings.Language == AppLanguage.Punjabi;
            BtnLangEn.Background = isPa ? idleBg : activeBg;
            BtnLangPa.Background = isPa ? activeBg : idleBg;

            BtnPause.Content = _world.Settings.IsPaused ? "▶ Resume" : "⏸ Pause";
            SizeSlider.Value = _world.Settings.CharacterSize;
            SizeValueLabel.Text = $"{(int)_world.Settings.CharacterSize} px";
            ChkSound.IsChecked = _world.Settings.SoundEnabled;
            ChkBubbles.IsChecked = _world.Settings.ShowThoughtBubbles;
            ChkStories.IsChecked = _world.Settings.StoriesEnabled;
            ChkBathroom.IsChecked = _world.Settings.BathroomAnticsEnabled;
            ChkDebug.IsChecked = _world.Settings.ShowSensedBoxesDebug;

            RosterTitle.Text = isPa
                ? "ਆਪਣੇ 6 ਤੱਕ ਪਸੰਦੀਦਾ ਕਰੈਕਟਰ ਚੁਣੋ (ਕੁੱਲ 9 ਕਰੈਕਟਰ)"
                : "Choose up to 6 active buddies (9 total characters)";
        }

        private void UpdateSensingStats()
        {
            int total = _world.Surfaces.Count(s => s.Kind != SurfaceKind.ScreenFloor);
            int uiItems = _world.Surfaces.Count(s => s.Kind is SurfaceKind.UiBox or SurfaceKind.Bar or SurfaceKind.IconOrLogo or SurfaceKind.TextLine);
            int windows = _world.Surfaces.Count(s => s.Kind == SurfaceKind.WindowTop);
            SensingStatsLabel.Text = $"Currently tracking {total} live surfaces ({windows} windows + {uiItems} buttons/bars/icons/text + Taskbar).";
        }

        private void OnClick2D(object sender, RoutedEventArgs e)
        {
            _world.Settings.RenderDimension = RenderDimension.TwoD;
            SyncControlStates();
        }

        private void OnClick3D(object sender, RoutedEventArgs e)
        {
            _world.Settings.RenderDimension = RenderDimension.ThreeD;
            SyncControlStates();
        }

        private void OnClickLangEn(object sender, RoutedEventArgs e)
        {
            _world.Settings.Language = AppLanguage.English;
            SyncControlStates();
            RebuildCharacterGrid();
        }

        private void OnClickLangPa(object sender, RoutedEventArgs e)
        {
            _world.Settings.Language = AppLanguage.Punjabi;
            SyncControlStates();
            RebuildCharacterGrid();
        }

        private void OnClickPause(object sender, RoutedEventArgs e)
        {
            _world.Settings.IsPaused = !_world.Settings.IsPaused;
            SyncControlStates();
        }

        private void OnSizeChanged(object sender, RoutedPropertyChangedEventArgs<double> e)
        {
            if (_isInitializing) return;
            _world.Settings.CharacterSize = e.NewValue;
            SizeValueLabel.Text = $"{(int)e.NewValue} px";
        }

        private void OnOptionChanged(object sender, RoutedEventArgs e)
        {
            if (_isInitializing) return;
            _world.Settings.SoundEnabled = ChkSound.IsChecked == true;
            _world.Settings.ShowThoughtBubbles = ChkBubbles.IsChecked == true;
            _world.Settings.StoriesEnabled = ChkStories.IsChecked == true;
            _world.Settings.BathroomAnticsEnabled = ChkBathroom.IsChecked == true;
            _world.Settings.ShowSensedBoxesDebug = ChkDebug.IsChecked == true;
        }

        private void OnToggleDebugButton(object sender, RoutedEventArgs e)
        {
            _world.Settings.ShowSensedBoxesDebug = !_world.Settings.ShowSensedBoxesDebug;
            SyncControlStates();
        }

        private void OnHideToTray(object sender, RoutedEventArgs e) => Hide();

        private void OnStoryParachute(object sender, RoutedEventArgs e) => _world.TriggerStory(MiniStoryKind.ParachutePopRevenge);
        private void OnStoryWrestle(object sender, RoutedEventArgs e) => _world.TriggerStory(MiniStoryKind.CuteWrestling);
        private void OnStorySwim(object sender, RoutedEventArgs e) => _world.TriggerStory(MiniStoryKind.AquariumSwim);
        private void OnStoryPortal(object sender, RoutedEventArgs e) => _world.TriggerStory(MiniStoryKind.PortalWarp);
        private void OnStoryChat(object sender, RoutedEventArgs e) => _world.TriggerStory(MiniStoryKind.BuddyConversation);

        private void OnActionDisco(object sender, RoutedEventArgs e) => _world.TriggerAllAction("disco");
        private void OnActionChai(object sender, RoutedEventArgs e) => _world.TriggerAllAction("chai");
        private void OnActionFish(object sender, RoutedEventArgs e) => _world.TriggerAllAction("fish");
        private void OnActionFeed(object sender, RoutedEventArgs e) => _world.TriggerAllAction("feed");
        private void OnActionJump(object sender, RoutedEventArgs e) => _world.TriggerAllAction("jump");
    }
}
