using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using DesklingWindows.Engine;
using DesklingWindows.Models;
using DesklingWindows.Rendering;
using DesklingWindows.Sensing;

namespace DesklingWindows
{
    internal sealed class DesklingCanvasElement : FrameworkElement
    {
        private readonly DesklingWorld _world;
        private readonly DesklingRenderer _renderer;

        public DesklingCanvasElement(DesklingWorld world, DesklingRenderer renderer)
        {
            _world = world;
            _renderer = renderer;
            IsHitTestVisible = true;
        }

        protected override void OnRender(DrawingContext drawingContext)
        {
            double dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
            _renderer.Render(drawingContext, _world, ActualWidth, ActualHeight, dpi);
        }
    }

    public partial class OverlayWindow : Window
    {
        private const int GWL_EXSTYLE = -20;
        private const int WS_EX_TRANSPARENT = 0x00000020;
        private const int WS_EX_TOOLWINDOW = 0x00000080;
        private const int WS_EX_NOACTIVATE = 0x08000000;

        [StructLayout(LayoutKind.Sequential)]
        private struct POINT { public int X; public int Y; }

        [DllImport("user32.dll")] private static extern int GetWindowLong(IntPtr hWnd, int nIndex);
        [DllImport("user32.dll")] private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
        [DllImport("user32.dll")] private static extern bool GetCursorPos(out POINT lpPoint);

        private readonly DesklingWorld _world;
        private readonly DesklingRenderer _renderer = new();
        private readonly WindowsSurfaceScanner _scanner = new();
        private readonly DesklingCanvasElement _canvas;
        private readonly Action _openStudioAction;
        private readonly DispatcherTimer _frameTimer;
        private readonly DispatcherTimer _scanTimer;
        private readonly uint _ownPid = (uint)Process.GetCurrentProcess().Id;

        private IntPtr _hwnd = IntPtr.Zero;
        private bool _isClickThrough = true;
        private double _dpiScaleX = 1.0, _dpiScaleY = 1.0;
        private long _lastFrameTicks = Environment.TickCount64;
        private bool _scanInFlight;

        private DesklingActor? _draggedActor;
        private Point _lastDragPos;
        private long _lastDragTicks;

        public OverlayWindow(DesklingWorld world, Action openStudioAction)
        {
            InitializeComponent();
            _world = world;
            _openStudioAction = openStudioAction;

            Width = SystemParameters.PrimaryScreenWidth;
            Height = SystemParameters.PrimaryScreenHeight;
            _world.ScreenWidth = Width;
            _world.ScreenHeight = Height;

            _canvas = new DesklingCanvasElement(_world, _renderer);
            RootGrid.Children.Add(_canvas);

            SourceInitialized += OnSourceInitialized;
            MouseLeftButtonDown += OnOverlayMouseLeftButtonDown;
            MouseMove += OnOverlayMouseMove;
            MouseLeftButtonUp += OnOverlayMouseLeftButtonUp;
            MouseRightButtonUp += OnOverlayMouseRightButtonUp;

            _frameTimer = new DispatcherTimer(DispatcherPriority.Render)
            {
                Interval = TimeSpan.FromMilliseconds(16)
            };
            _frameTimer.Tick += OnFrameTick;

            _scanTimer = new DispatcherTimer(DispatcherPriority.Background)
            {
                Interval = TimeSpan.FromMilliseconds(850)
            };
            _scanTimer.Tick += (_, _) => TriggerSurfaceScan();
        }

        private void OnSourceInitialized(object? sender, EventArgs e)
        {
            _hwnd = new WindowInteropHelper(this).Handle;
            var src = PresentationSource.FromVisual(this);
            if (src?.CompositionTarget != null)
            {
                var m = src.CompositionTarget.TransformToDevice;
                _dpiScaleX = Math.Max(0.5, m.M11);
                _dpiScaleY = Math.Max(0.5, m.M22);
            }

            int ex = GetWindowLong(_hwnd, GWL_EXSTYLE);
            SetWindowLong(_hwnd, GWL_EXSTYLE, ex | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TRANSPARENT);
            _isClickThrough = true;

            TriggerSurfaceScan();
            _lastFrameTicks = Environment.TickCount64;
            _frameTimer.Start();
            _scanTimer.Start();
        }

        public void StopTimers()
        {
            _frameTimer.Stop();
            _scanTimer.Stop();
        }

        private void SetClickThrough(bool clickThrough)
        {
            if (_hwnd == IntPtr.Zero || _isClickThrough == clickThrough) return;
            _isClickThrough = clickThrough;
            int ex = GetWindowLong(_hwnd, GWL_EXSTYLE);
            if (clickThrough)
                SetWindowLong(_hwnd, GWL_EXSTYLE, ex | WS_EX_TRANSPARENT);
            else
                SetWindowLong(_hwnd, GWL_EXSTYLE, ex & ~WS_EX_TRANSPARENT);
        }

        private void TriggerSurfaceScan()
        {
            if (_scanInFlight) return;
            _scanInFlight = true;
            double sw = Width, sh = Height, sx = _dpiScaleX, sy = _dpiScaleY;
            Task.Run(() =>
            {
                try
                {
                    var found = _scanner.ScanAll(sw, sh, sx, sy, _ownPid);
                    Dispatcher.BeginInvoke(() => _world.UpdateSurfaces(found));
                }
                catch
                {
                    // Ignore transient Win32/UIA scan issues
                }
                finally
                {
                    _scanInFlight = false;
                }
            });
        }

        private void OnFrameTick(object? sender, EventArgs e)
        {
            long now = Environment.TickCount64;
            double dt = (now - _lastFrameTicks) / 1000.0;
            _lastFrameTicks = now;

            UpdateCursorHitTestingAndPetting();
            _world.Step(dt);
            _canvas.InvalidateVisual();
        }

        private void UpdateCursorHitTestingAndPetting()
        {
            if (_world.Settings.IsPaused)
            {
                SetClickThrough(true);
                return;
            }

            if (_draggedActor != null)
            {
                SetClickThrough(false);
                return;
            }

            if (!GetCursorPos(out POINT pt)) return;
            double dipX = pt.X / _dpiScaleX;
            double dipY = pt.Y / _dpiScaleY;

            DesklingActor? hovered = null;
            for (int i = _world.Actors.Count - 1; i >= 0; i--)
            {
                if (_world.Actors[i].HitTest(dipX, dipY, _world.Settings.CharacterSize))
                {
                    hovered = _world.Actors[i];
                    break;
                }
            }

            SetClickThrough(hovered == null);

            if (hovered != null && hovered.State is not (BehaviorState.Dragged or BehaviorState.Wrestling or BehaviorState.BodySlammed or BehaviorState.Plummeting))
            {
                if (hovered.HasLastPet)
                {
                    double dx = dipX - hovered.LastPetX;
                    double dy = dipY - hovered.LastPetY;
                    hovered.PetDist += Math.Sqrt(dx * dx + dy * dy);
                    if (hovered.PetDist >= 115)
                    {
                        hovered.PetDist = 0;
                        hovered.State = BehaviorState.HappyPet;
                        hovered.StateTimer = 0;
                        hovered.StateDuration = 1.6;
                        hovered.SquashX = 1.18;
                        hovered.SquashY = 0.84;
                        hovered.Say(DesklingStrings.Pick("Hehe that tickles! 💕", "ਹਾਹਾ ਗੁਦਗੁਦੀ ਹੋ ਰਹੀ! 💕", _world.Settings.Language), 2.0);
                        _world.SpawnParticle(ParticleKind.Heart, hovered.X, hovered.Y - 34, 0, -28, 1.2, 12);
                        _world.Audio.PlayChirp(hovered.Meta.BasePitchHz * 1.1);
                    }
                }
                hovered.LastPetX = dipX;
                hovered.LastPetY = dipY;
                hovered.HasLastPet = true;
            }
            else
            {
                foreach (var a in _world.Actors)
                {
                    a.HasLastPet = false;
                    a.PetDist = Math.Max(0, a.PetDist - 4);
                }
            }
        }

        private void OnOverlayMouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            var pos = e.GetPosition(this);
            for (int i = _world.Actors.Count - 1; i >= 0; i--)
            {
                var a = _world.Actors[i];
                if (a.HitTest(pos.X, pos.Y, _world.Settings.CharacterSize))
                {
                    _draggedActor = a;
                    a.IsBeingDragged = true;
                    a.CurrentSurfaceId = null;
                    a.State = BehaviorState.Dragged;
                    a.Vx = 0;
                    a.Vy = 0;
                    a.Say(DesklingStrings.Pick("Wheee! Drop me on an icon! 🎈", "ਵਾਹ! ਮੈਨੂੰ ਆਈਕਨ 'ਤੇ ਬਿਠਾਓ! 🎈", _world.Settings.Language), 2.0);
                    _lastDragPos = pos;
                    _lastDragTicks = Environment.TickCount64;
                    CaptureMouse();
                    e.Handled = true;
                    break;
                }
            }
        }

        private void OnOverlayMouseMove(object sender, MouseEventArgs e)
        {
            if (_draggedActor == null) return;
            var pos = e.GetPosition(this);
            long now = Environment.TickCount64;
            double dt = Math.Max(0.008, (now - _lastDragTicks) / 1000.0);
            double vx = (pos.X - _lastDragPos.X) / dt;
            double vy = (pos.Y - _lastDragPos.Y) / dt;
            _draggedActor.Vx = _draggedActor.Vx * 0.5 + vx * 0.5;
            _draggedActor.Vy = _draggedActor.Vy * 0.5 + vy * 0.5;
            _draggedActor.X = pos.X;
            _draggedActor.Y = pos.Y + _world.Settings.CharacterSize * 0.35;
            _draggedActor.FacingRight = _draggedActor.Vx >= -10;
            _lastDragPos = pos;
            _lastDragTicks = now;
        }

        private void OnOverlayMouseLeftButtonUp(object sender, MouseButtonEventArgs e)
        {
            if (_draggedActor == null) return;
            var actor = _draggedActor;
            _draggedActor = null;
            ReleaseMouseCapture();

            Surface? snapped = _scanner.ProbeDropSurface(actor.X, actor.Y, _dpiScaleX, _dpiScaleY, Width, Height);
            if (snapped != null)
                _world.RegisterDropSurface(snapped);
            else
                snapped = _world.BestDropSurface(actor.X, actor.Y);

            _world.EndDrag(actor, snapped);
            e.Handled = true;
        }

        private void OnOverlayMouseRightButtonUp(object sender, MouseButtonEventArgs e)
        {
            var pos = e.GetPosition(this);
            DesklingActor? hit = null;
            for (int i = _world.Actors.Count - 1; i >= 0; i--)
            {
                if (_world.Actors[i].HitTest(pos.X, pos.Y, _world.Settings.CharacterSize))
                {
                    hit = _world.Actors[i];
                    break;
                }
            }
            if (hit == null) return;

            var lang = _world.Settings.Language;
            var menu = new ContextMenu();
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🎯 Parachute Pop & Revenge", "🎯 ਪੈਰਾਸ਼ੂਟ ਫਾੜ ਕੇ ਲੜਾਈ", lang), () => _world.TriggerStory(MiniStoryKind.ParachutePopRevenge)));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🤼 Cute Wrestling & Slam", "🤼 ਕਿਊਟ ਕੁਸ਼ਤੀ ਤੇ ਚੱਕ ਕੇ ਮਾਰਨਾ", lang), () => _world.TriggerStory(MiniStoryKind.CuteWrestling)));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🏊 Swim Across Display", "🏊 ਸਕਰੀਨ 'ਚ ਤੈਰਨਾ", lang), () => _world.TriggerStory(MiniStoryKind.AquariumSwim)));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🌀 Magic Portal Warp", "🌀 ਜਾਦੂਈ ਪੋਰਟਲ 'ਚੋਂ ਨਿਕਲਣਾ", lang), () => _world.TriggerStory(MiniStoryKind.PortalWarp)));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("💬 Buddy Chat", "💬 ਆਪਸ 'ਚ ਗੱਲਾਂ", lang), () => _world.TriggerStory(MiniStoryKind.BuddyConversation)));
            menu.Items.Add(new Separator());
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🪩 Disco Party", "🪩 ਡਿਸਕੋ ਪਾਰਟੀ", lang), () => _world.TriggerAllAction("disco")));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("🎣 Deep Cliff Fishing", "🎣 ਡੂੰਘੀ ਫਿਸ਼ਿੰਗ", lang), () => _world.TriggerAllAction("fish")));
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("☕ Hot Masala Chai", "☕ ਗਰਮਾ-ਗਰਮ ਚਾਹ", lang), () => _world.TriggerAllAction("chai")));
            menu.Items.Add(new Separator());
            menu.Items.Add(MakeMenuItem(DesklingStrings.Pick("⚙️ Open Deskling Studio", "⚙️ ਡੈਸਕਲਿੰਗ ਸਟੂਡੀਓ ਖੋਲ੍ਹੋ", lang), _openStudioAction));
            menu.IsOpen = true;
            e.Handled = true;
        }

        private static MenuItem MakeMenuItem(string header, Action action)
        {
            var item = new MenuItem { Header = header };
            item.Click += (_, _) => action();
            return item;
        }
    }
}
