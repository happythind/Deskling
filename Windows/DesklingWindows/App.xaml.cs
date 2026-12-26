using System;
using System.Drawing;
using System.Windows;
using DesklingWindows.Engine;
using DesklingWindows.Models;
using Forms = System.Windows.Forms;

namespace DesklingWindows
{
    public partial class App : Application
    {
        private DesklingWorld? _world;
        private OverlayWindow? _overlay;
        private StudioWindow? _studio;
        private Forms.NotifyIcon? _trayIcon;

        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);

            _world = new DesklingWorld();
            _studio = new StudioWindow(_world);
            _overlay = new OverlayWindow(_world, OpenStudio);

            SetupTrayIcon();

            _overlay.Show();
            _studio.Show();
        }

        private void SetupTrayIcon()
        {
            Icon appIcon = SystemIcons.Application;
            try
            {
                var res = GetResourceStream(new Uri("pack://application:,,,/Resources/AppIcon.ico"));
                if (res?.Stream != null)
                    appIcon = new Icon(res.Stream);
            }
            catch
            {
                // Fallback to SystemIcons.Application
            }

            var menu = new Forms.ContextMenuStrip();
            menu.Items.Add("✨ Open Deskling Studio", null, (_, _) => OpenStudio());
            menu.Items.Add(new Forms.ToolStripSeparator());
            menu.Items.Add("🎯 Parachute Pop Revenge", null, (_, _) => _world?.TriggerStory(MiniStoryKind.ParachutePopRevenge));
            menu.Items.Add("🤼 Cute Wrestling", null, (_, _) => _world?.TriggerStory(MiniStoryKind.CuteWrestling));
            menu.Items.Add("🏊 Swim Across Screen", null, (_, _) => _world?.TriggerStory(MiniStoryKind.AquariumSwim));
            menu.Items.Add("🌀 Portal Warp", null, (_, _) => _world?.TriggerStory(MiniStoryKind.PortalWarp));
            menu.Items.Add(new Forms.ToolStripSeparator());
            menu.Items.Add("⏸ Pause / Resume", null, (_, _) =>
            {
                if (_world != null) _world.Settings.IsPaused = !_world.Settings.IsPaused;
            });
            menu.Items.Add("Quit Deskling", null, (_, _) => QuitApp());

            _trayIcon = new Forms.NotifyIcon
            {
                Icon = appIcon,
                Text = "Deskling v2.0 — Desktop Buddies",
                Visible = true,
                ContextMenuStrip = menu
            };
            _trayIcon.DoubleClick += (_, _) => OpenStudio();
        }

        private void OpenStudio()
        {
            if (_studio == null) return;
            Dispatcher.Invoke(() =>
            {
                if (!_studio.IsVisible) _studio.Show();
                if (_studio.WindowState == WindowState.Minimized) _studio.WindowState = WindowState.Normal;
                _studio.Activate();
            });
        }

        private void QuitApp()
        {
            if (_trayIcon != null)
            {
                _trayIcon.Visible = false;
                _trayIcon.Dispose();
                _trayIcon = null;
            }
            _overlay?.StopTimers();
            _overlay?.Close();
            _studio?.PrepareForShutdown();
            _studio?.Close();
            Shutdown();
        }

        protected override void OnExit(ExitEventArgs e)
        {
            if (_trayIcon != null)
            {
                _trayIcon.Visible = false;
                _trayIcon.Dispose();
                _trayIcon = null;
            }
            base.OnExit(e);
        }
    }
}
