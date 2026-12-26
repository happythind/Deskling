using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Automation;
using DesklingWindows.Models;

namespace DesklingWindows.Sensing
{
    /// <summary>
    /// Live Windows desktop surface scanner using Win32 EnumWindows + Taskbar +
    /// Windows UI Automation (AutomationElement.FromPoint) to sense buttons, bars, icons, and text!
    /// Coordinates are converted cleanly into WPF DIPs (+Y DOWN).
    /// </summary>
    public sealed class WindowsSurfaceScanner
    {
        private readonly List<(Surface Surf, long ExpiresMs)> _pinnedDrops = new();
        private int _gridPhase;

        [StructLayout(LayoutKind.Sequential)]
        private struct RECT { public int Left, Top, Right, Bottom; }

        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll")] private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
        [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
        [DllImport("user32.dll")] private static extern IntPtr FindWindow(string lpClassName, string? lpWindowName);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int maxCount);
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        public Surface? ProbeDropSurface(double dipX, double dipY, double dpiScaleX, double dpiScaleY, double screenW, double screenH)
        {
            double[] dyOffsets = { 0, 16, 34 };
            foreach (double dy in dyOffsets)
            {
                var surf = ProbeUiPoint(dipX, dipY + dy, dpiScaleX, dpiScaleY, screenW, screenH);
                if (surf != null)
                {
                    long now = Environment.TickCount64;
                    _pinnedDrops.RemoveAll(p => p.Surf.Id == surf.Id || p.ExpiresMs < now);
                    _pinnedDrops.Add((surf, now + 14000));
                    return surf;
                }
            }
            return null;
        }

        public List<Surface> ScanAll(double screenW, double screenH, double dpiScaleX, double dpiScaleY, uint ownPid)
        {
            var results = new List<Surface>
            {
                new Surface { Id = "floor", Kind = SurfaceKind.ScreenFloor, X = 0, Y = screenH - 2, Width = screenW, Height = 4, Label = "Desktop" }
            };

            // 1. Windows Taskbar
            IntPtr tray = FindWindow("Shell_TrayWnd", null);
            if (tray != IntPtr.Zero && GetWindowRect(tray, out RECT tr))
            {
                double tx = tr.Left / dpiScaleX;
                double ty = tr.Top / dpiScaleY;
                double tw = (tr.Right - tr.Left) / dpiScaleX;
                double th = (tr.Bottom - tr.Top) / dpiScaleY;
                if (tw > 120 && th > 16)
                {
                    results.Add(new Surface { Id = "win-taskbar", Kind = SurfaceKind.Taskbar, X = tx, Y = ty, Width = tw, Height = th, Label = "Taskbar" });
                }
            }

            // 2. Visible Windows (with toolbar shelf for maximized windows!)
            int winCount = 0;
            EnumWindows((hWnd, _) =>
            {
                if (winCount >= 18) return false;
                if (!IsWindowVisible(hWnd) || IsIconic(hWnd)) return true;
                GetWindowThreadProcessId(hWnd, out uint pid);
                if (pid == ownPid) return true;

                var sb = new StringBuilder(128);
                GetWindowText(hWnd, sb, sb.Capacity);
                string title = sb.ToString().Trim();
                if (string.IsNullOrEmpty(title) || title == "Program Manager") return true;

                if (!GetWindowRect(hWnd, out RECT r)) return true;
                double x = r.Left / dpiScaleX;
                double y = r.Top / dpiScaleY;
                double w = (r.Right - r.Left) / dpiScaleX;
                double h = (r.Bottom - r.Top) / dpiScaleY;
                if (w < 120 || h < 60) return true;

                if (w >= screenW * 0.94 && h >= screenH * 0.86)
                {
                    results.Add(new Surface
                    {
                        Id = $"winbar-{hWnd}",
                        Kind = SurfaceKind.Bar,
                        X = Math.Max(20, x + 20),
                        Y = Math.Max(42, y + 54),
                        Width = Math.Min(screenW - 40, w - 40),
                        Height = 26,
                        Label = title
                    });
                    winCount++;
                    return true;
                }

                if (y >= 8 && y < screenH - 50)
                {
                    results.Add(new Surface
                    {
                        Id = $"win-{hWnd}",
                        Kind = SurfaceKind.WindowTop,
                        X = Math.Max(0, x),
                        Y = y,
                        Width = Math.Min(screenW, w),
                        Height = h,
                        Label = title
                    });
                    winCount++;
                }
                return true;
            }, IntPtr.Zero);

            // 3. Pinned user drop surfaces
            long now = Environment.TickCount64;
            _pinnedDrops.RemoveAll(p => p.ExpiresMs < now);
            foreach (var p in _pinnedDrops) results.Add(p.Surf);

            // 4. Staggered Windows UI Automation grid probe (catches buttons, search bars, Desktop icons & text!)
            _gridPhase = (_gridPhase + 1) % 2;
            const int cols = 5, rows = 4;
            for (int row = 0; row < rows; row++)
            {
                for (int col = 0; col < cols; col++)
                {
                    if (results.Count >= 42) break;
                    double gx = screenW * 0.08 + (col + (_gridPhase == 0 ? 0.25 : 0.72)) * (screenW * 0.84 / cols);
                    double gy = 70 + (row + (row % 2 == 0 ? 0.30 : 0.70)) * ((screenH - 150) / rows);
                    var hit = ProbeUiPoint(gx, gy, dpiScaleX, dpiScaleY, screenW, screenH);
                    if (hit != null && !results.Exists(s => s.Id == hit.Id))
                    {
                        results.Add(hit);
                    }
                }
            }

            return results;
        }

        private static Surface? ProbeUiPoint(double dipX, double dipY, double dpiScaleX, double dpiScaleY, double screenW, double screenH)
        {
            try
            {
                var el = AutomationElement.FromPoint(new System.Windows.Point(dipX * dpiScaleX, dipY * dpiScaleY));
                if (el == null) return null;

                var rect = el.Current.BoundingRectangle;
                if (rect.IsEmpty || double.IsInfinity(rect.Width) || double.IsInfinity(rect.Height)) return null;

                double x = rect.X / dpiScaleX;
                double y = rect.Y / dpiScaleY;
                double w = rect.Width / dpiScaleX;
                double h = rect.Height / dpiScaleY;

                if (w < 24 || h < 14 || w > screenW * 0.78 || h > 220 || y < 10 || y > screenH - 36)
                    return null;

                var ct = el.Current.ControlType;
                SurfaceKind kind;
                if (ct == ControlType.Edit || ct == ControlType.ToolBar || ct == ControlType.Tab || (w >= 170 && h <= 56))
                    kind = SurfaceKind.Bar;
                else if (ct == ControlType.Text || ct == ControlType.Hyperlink)
                    kind = SurfaceKind.TextLine;
                else if (ct == ControlType.Image || ct == ControlType.ListItem || (w <= 96 && h >= 32 && h <= 110))
                    kind = SurfaceKind.IconOrLogo;
                else if (ct == ControlType.Button || ct == ControlType.CheckBox || ct == ControlType.MenuItem)
                    kind = SurfaceKind.UiBox;
                else
                    return null;

                string label = string.IsNullOrWhiteSpace(el.Current.Name) ? kind.ToString() : el.Current.Name.Trim();
                if (label.Length > 16) label = label[..15] + "…";

                return new Surface
                {
                    Id = $"uia-{kind}-{(int)(x / 6)}-{(int)(y / 6)}-{(int)(w / 6)}",
                    Kind = kind,
                    X = x,
                    Y = y,
                    Width = w,
                    Height = h,
                    Label = label
                };
            }
            catch
            {
                return null;
            }
        }
    }
}
