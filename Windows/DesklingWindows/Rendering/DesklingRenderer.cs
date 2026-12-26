using System;
using System.Collections.Generic;
using System.Globalization;
using System.Windows;
using System.Windows.Media;
using DesklingWindows.Engine;
using DesklingWindows.Models;

namespace DesklingWindows.Rendering
{
    /// <summary>
    /// High-DPI WPF DrawingContext renderer supporting ALL 9 Deskling species in BOTH
    /// Crisp 2D Art Mode AND Glossy 3D Toy Mode (with volumetric radial specular lighting!),
    /// plus glowing portals, deep fishing lines, swim goggles, pop-blaster, wrestling clouds, and English/Punjabi bubbles.
    /// </summary>
    public sealed class DesklingRenderer
    {
        private static readonly Color[] Rainbow =
        {
            Color.FromRgb(255, 107, 158),
            Color.FromRgb(255, 199, 61),
            Color.FromRgb(87, 219, 158),
            Color.FromRgb(87, 189, 255),
            Color.FromRgb(189, 133, 255),
            Color.FromRgb(255, 143, 82)
        };

        private static readonly Typeface UiFont = new(new FontFamily("Segoe UI, Nirmala UI"), FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal);

        public void Render(DrawingContext dc, DesklingWorld world, double width, double height, double dpi)
        {
            if (world.Settings.IsPaused) return;

            if (world.Settings.ShowSensedBoxesDebug)
                DrawDebugBoxes(dc, world.Surfaces);

            DrawPortals(dc, world.Portals);
            DrawParticles(dc, world.Particles, dpi);

            bool is3D = world.Settings.RenderDimension == RenderDimension.ThreeD;
            foreach (var a in world.Actors)
                DrawActor(dc, a, world.Settings.CharacterSize, is3D);

            if (world.Settings.ShowThoughtBubbles)
                DrawThoughtBubbles(dc, world.Actors, world.Settings.CharacterSize, width, dpi);
        }

        private static void DrawDebugBoxes(DrawingContext dc, List<Surface> surfaces)
        {
            foreach (var s in surfaces)
            {
                if (s.Kind == SurfaceKind.ScreenFloor) continue;
                var c = s.Kind switch
                {
                    SurfaceKind.IconOrLogo => Color.FromRgb(244, 114, 182),
                    SurfaceKind.TextLine => Color.FromRgb(192, 132, 252),
                    SurfaceKind.Bar => Color.FromRgb(52, 211, 153),
                    SurfaceKind.UiBox => Color.FromRgb(250, 204, 21),
                    SurfaceKind.Taskbar => Color.FromRgb(251, 146, 60),
                    _ => Color.FromRgb(56, 189, 248)
                };
                var pen = new Pen(new SolidColorBrush(Color.FromArgb(200, c.R, c.G, c.B)), 1.6) { DashStyle = DashStyles.Dash };
                dc.DrawRectangle(null, pen, new Rect(s.X, s.Y, s.Width, s.Height));
                dc.DrawRectangle(new SolidColorBrush(c), null, new Rect(s.X, s.Y - 1, s.Width, 3));
            }
        }

        private static void DrawPortals(DrawingContext dc, List<ActivePortal> portals)
        {
            foreach (var p in portals)
            {
                double u = Math.Clamp(p.Age / Math.Max(0.01, p.Lifetime), 0, 1);
                double pop = Math.Sin(Math.PI * u);
                double rx = 22 * pop, ry = 34 * pop;
                if (rx < 1) continue;
                var ringColor = p.IsExit ? Color.FromRgb(188, 108, 255) : Color.FromRgb(56, 220, 255);
                dc.DrawEllipse(
                    new SolidColorBrush(Color.FromArgb((byte)(210 * pop), 16, 24, 58)),
                    new Pen(new SolidColorBrush(Color.FromArgb((byte)(230 * pop), ringColor.R, ringColor.G, ringColor.B)), 3.2),
                    new Point(p.X, p.Y), rx, ry);
            }
        }

        private static void DrawParticles(DrawingContext dc, List<Particle> particles, double dpi)
        {
            foreach (var p in particles)
            {
                byte alpha = (byte)Math.Clamp((1 - p.Progress) * 255, 0, 255);
                if (p.Kind == ParticleKind.PowBurst)
                {
                    var c = Rainbow[Math.Abs(p.ColorIndex) % Rainbow.Length];
                    var ft = new FormattedText(p.ColorIndex % 2 == 0 ? "POW!" : "BONK!", CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, UiFont, p.Size + 2, new SolidColorBrush(Color.FromArgb(alpha, c.R, c.G, c.B)), dpi);
                    dc.DrawText(ft, new Point(p.X - 16, p.Y - 8));
                }
                else if (p.Kind == ParticleKind.Heart)
                {
                    var ft = new FormattedText("❤️", CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, UiFont, p.Size + 2, Brushes.Red, dpi);
                    dc.DrawText(ft, new Point(p.X, p.Y));
                }
                else if (p.Kind == ParticleKind.Zzz)
                {
                    var ft = new FormattedText("Z", CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, UiFont, p.Size, new SolidColorBrush(Color.FromArgb(alpha, 147, 197, 253)), dpi);
                    dc.DrawText(ft, new Point(p.X, p.Y));
                }
                else if (p.Kind == ParticleKind.Bubble)
                {
                    dc.DrawEllipse(new SolidColorBrush(Color.FromArgb((byte)(alpha * 0.35), 184, 240, 255)), new Pen(new SolidColorBrush(Color.FromArgb(alpha, 210, 248, 255)), 1.2), new Point(p.X, p.Y), p.Size * 0.5, p.Size * 0.5);
                }
                else
                {
                    var col = p.Kind switch
                    {
                        ParticleKind.Crumb => Color.FromRgb(224, 173, 87),
                        ParticleKind.PopPellet => Color.FromRgb(255, 214, 60),
                        ParticleKind.ParachuteScrap => p.ColorIndex % 2 == 0 ? Color.FromRgb(255, 122, 143) : Color.FromRgb(255, 220, 107),
                        ParticleKind.RainbowStar or ParticleKind.PaintDot => Rainbow[Math.Abs(p.ColorIndex) % Rainbow.Length],
                        ParticleKind.BathroomMist or ParticleKind.FishSplash => Color.FromRgb(125, 211, 252),
                        ParticleKind.Steam => Colors.White,
                        _ => Color.FromRgb(253, 224, 71)
                    };
                    dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(alpha, col.R, col.G, col.B)), null, new Point(p.X, p.Y), p.Size * 0.5, p.Size * 0.5);
                }
            }
        }

        private static Brush MakeToyBrush(Color baseCol, bool is3D)
        {
            if (!is3D) return new SolidColorBrush(baseCol);
            // Rich 3D spherical glossy vinyl-toy radial lighting!
            var hi = Color.FromRgb((byte)Math.Min(255, baseCol.R + 58), (byte)Math.Min(255, baseCol.G + 58), (byte)Math.Min(255, baseCol.B + 58));
            var lo = Color.FromRgb((byte)(baseCol.R * 0.62), (byte)(baseCol.G * 0.62), (byte)(baseCol.B * 0.68));
            var g = new RadialGradientBrush
            {
                GradientOrigin = new Point(0.32, 0.24),
                Center = new Point(0.45, 0.42),
                RadiusX = 0.68,
                RadiusY = 0.68
            };
            g.GradientStops.Add(new GradientStop(hi, 0.0));
            g.GradientStops.Add(new GradientStop(baseCol, 0.48));
            g.GradientStops.Add(new GradientStop(lo, 1.0));
            return g;
        }

        private static void DrawActor(DrawingContext dc, DesklingActor a, double size, bool is3D)
        {
            double sc = size / 48.0;
            double t = a.AnimTime;

            double portalScale = 1.0;
            if (a.State == BehaviorState.PortalDive)
                portalScale = a.StateTimer < 0.72 ? Math.Max(0.08, 1.0 - a.StateTimer / 0.72) : Math.Min(1.0, (a.StateTimer - 0.72) / 0.45);

            dc.PushTransform(new TranslateTransform(a.X, a.Y));

            // Contact shadow
            if (a.State is not (BehaviorState.Jumping or BehaviorState.Falling or BehaviorState.Parachuting or BehaviorState.Plummeting or BehaviorState.BodySlammed or BehaviorState.Dragged or BehaviorState.HangingFromEdge or BehaviorState.SwimmingAcross or BehaviorState.PortalDive))
            {
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(65, 0, 0, 0)), null, new Point(0, 1), 16 * sc, 3.6 * sc);
            }

            // Parachute overhead
            if (a.State == BehaviorState.Parachuting && !a.Meta.NaturalGlider)
            {
                double sw = Math.Sin(t * 4.5) * 3 * sc;
                var linePen = new Pen(new SolidColorBrush(Color.FromArgb(200, 255, 255, 255)), 1.3 * sc);
                dc.DrawLine(linePen, new Point(sw - 14 * sc, -52 * sc), new Point(-4 * sc, -36 * sc));
                dc.DrawLine(linePen, new Point(sw + 14 * sc, -52 * sc), new Point(4 * sc, -36 * sc));
                dc.DrawEllipse(MakeToyBrush(Color.FromRgb(255, 118, 140), is3D), null, new Point(sw, -54 * sc), 18 * sc, 10 * sc);
            }

            // Disco ball overhead
            if (a.State == BehaviorState.DiscoDancing)
            {
                dc.DrawLine(new Pen(Brushes.White, 1.2 * sc), new Point(0, -68 * sc), new Point(0, -56 * sc));
                dc.DrawEllipse(MakeToyBrush(Color.FromRgb(220, 236, 255), true), null, new Point(0, -50 * sc), 8.5 * sc, 8.5 * sc);
            }

            // Wrestling cartoon dust cloud
            if (a.State == BehaviorState.Wrestling)
            {
                for (int i = 0; i < 5; i++)
                {
                    double ang = t * 5 + i * 1.25;
                    dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(95, 255, 255, 255)), null, new Point(Math.Cos(ang) * 16 * sc, -18 * sc + Math.Sin(ang) * 10 * sc), 12 * sc, 10 * sc);
                }
            }

            double bob = a.State switch
            {
                BehaviorState.Walking => Math.Abs(Math.Sin(t * 11.5)) * 3.4 * sc,
                BehaviorState.DiscoDancing => Math.Abs(Math.Sin(t * 12)) * 6.5 * sc,
                BehaviorState.ButtonBouncing => Math.Abs(Math.Sin(t * 8.5)) * 13 * sc,
                BehaviorState.Waving or BehaviorState.HappyPet => Math.Abs(Math.Sin(t * 13)) * 4.5 * sc,
                _ => 0
            };

            double rotDeg = a.State switch
            {
                BehaviorState.Plummeting or BehaviorState.BodySlammed => (t * 620) % 360,
                BehaviorState.HangingFromEdge => Math.Sin(t * 4.2) * 11,
                BehaviorState.SwimmingAcross => (a.FacingRight ? 20 : -20) + Math.Sin(t * 4.2) * 8,
                BehaviorState.BarSliding => a.FacingRight ? 9 : -9,
                BehaviorState.BellySliding => a.FacingRight ? 16 : -16,
                BehaviorState.Tripped => a.FacingRight ? 28 : -28,
                BehaviorState.DiscoDancing => Math.Sin(t * 12) * 8,
                _ => 0
            };

            var grp = new TransformGroup();
            grp.Children.Add(new ScaleTransform((a.FacingRight ? 1 : -1) * a.SquashX * sc * portalScale, a.SquashY * sc * portalScale));
            if (Math.Abs(rotDeg) > 0.1) grp.Children.Add(new RotateTransform(rotDeg, 0, -18 * sc));
            grp.Children.Add(new TranslateTransform(0, -bob));
            dc.PushTransform(grp);

            if (a.State == BehaviorState.BarSliding)
            {
                dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(250, 112, 92)), null, new Rect(-16, -5.5, 32, 3.4), 1.7, 1.7);
                dc.DrawEllipse(Brushes.DarkSlateGray, null, new Point(-9, -1.8), 2.2, 1.8);
                dc.DrawEllipse(Brushes.DarkSlateGray, null, new Point(9, -1.8), 2.2, 1.8);
            }

            // Species palette (all 9 characters!)
            var (bodyCol, strokeCol, bellyCol, accentCol) = a.Species switch
            {
                CharacterSpecies.Bloop   => (Color.FromRgb(220, 247, 255), Color.FromRgb(87, 178, 230),  Color.FromRgb(242, 252, 255), Color.FromRgb(255, 220, 82)),
                CharacterSpecies.Pebble  => (Color.FromRgb(56, 74, 102),   Color.FromRgb(28, 41, 61),    Color.FromRgb(248, 250, 255), Color.FromRgb(240, 86, 97)),
                CharacterSpecies.Mochi   => (Color.FromRgb(252, 204, 133), Color.FromRgb(199, 125, 56),  Color.FromRgb(255, 245, 230), Color.FromRgb(255, 173, 189)),
                CharacterSpecies.Pip     => (Color.FromRgb(107, 209, 255), Color.FromRgb(41, 122, 199),  Color.FromRgb(252, 249, 230), Color.FromRgb(255, 178, 41)),
                CharacterSpecies.Nibbles => (Color.FromRgb(230, 232, 240), Color.FromRgb(122, 128, 148), Colors.White,                 Color.FromRgb(255, 189, 204)),
                CharacterSpecies.Koko    => (Color.FromRgb(220, 97, 51),   Color.FromRgb(115, 46, 26),   Color.FromRgb(255, 245, 230), Color.FromRgb(235, 46, 72)),
                CharacterSpecies.Zuzu    => (Color.FromRgb(76, 210, 162),  Color.FromRgb(30, 122, 96),   Color.FromRgb(255, 242, 194), Color.FromRgb(255, 158, 41)),
                CharacterSpecies.Boba    => (Color.FromRgb(132, 220, 92),  Color.FromRgb(62, 138, 46),   Color.FromRgb(235, 252, 209), Color.FromRgb(66, 184, 72)),
                _                        => (Color.FromRgb(224, 232, 252), Color.FromRgb(96, 118, 184),  Color.FromRgb(20, 30, 52),    Color.FromRgb(62, 238, 220)),
            };

            double stride = a.State == BehaviorState.Walking ? Math.Sin(t * 11.5) * 4.0 : 0;
            var outlinePen = new Pen(new SolidColorBrush(strokeCol), is3D ? 1.0 : 1.7);

            // Feet
            dc.DrawEllipse(MakeToyBrush(strokeCol, is3D), null, new Point(-6.5 + stride, -2.5), 3.8, 2.4);
            dc.DrawEllipse(MakeToyBrush(strokeCol, is3D), null, new Point(6.5 - stride, -2.5), 3.8, 2.4);

            // Species ears / sprout / horns / leaf
            if (a.Species is CharacterSpecies.Bloop or CharacterSpecies.Tiko)
            {
                dc.DrawLine(new Pen(new SolidColorBrush(strokeCol), 2.0), new Point(0, -34), new Point(Math.Sin(t * 5) * 2.5, -41.5));
                dc.DrawEllipse(MakeToyBrush(accentCol, true), null, new Point(Math.Sin(t * 5) * 2.5, -42.5), 3.8, 3.8);
            }
            else if (a.Species is CharacterSpecies.Nibbles or CharacterSpecies.Koko)
            {
                foreach (double ex in new[] { -10.5, 10.5 })
                {
                    dc.DrawEllipse(MakeToyBrush(a.Species == CharacterSpecies.Koko ? Colors.White : bodyCol, is3D), outlinePen, new Point(ex, -32), 7.0, 7.0);
                    dc.DrawEllipse(new SolidColorBrush(accentCol), null, new Point(ex, -32), 4.0, 4.0);
                }
            }
            else if (a.Species is CharacterSpecies.Mochi or CharacterSpecies.Zuzu)
            {
                foreach (double sgn in new[] { -1.0, 1.0 })
                {
                    var g = new StreamGeometry();
                    using (var gc = g.Open())
                    {
                        gc.BeginFigure(new Point(sgn * 13, -27), true, true);
                        gc.LineTo(new Point(sgn * 10, -40), true, false);
                        gc.LineTo(new Point(sgn * 3, -32), true, false);
                    }
                    dc.DrawGeometry(MakeToyBrush(a.Species == CharacterSpecies.Zuzu ? bellyCol : bodyCol, is3D), outlinePen, g);
                }
            }
            else if (a.Species == CharacterSpecies.Boba)
            {
                foreach (double ex in new[] { -8.5, 9.5 })
                    dc.DrawEllipse(MakeToyBrush(bodyCol, is3D), outlinePen, new Point(ex, -31), 6.0, 6.0);
                dc.DrawEllipse(MakeToyBrush(accentCol, is3D), null, new Point(0.5, -33.5), 5.5, 2.4);
            }

            // Main plump body (rounded square for Tiko robot; plush mochi rounded rect for organic buddies)
            double radius = a.Species == CharacterSpecies.Tiko ? 9.5 : 15.5;
            dc.DrawRoundedRectangle(MakeToyBrush(bodyCol, is3D), outlinePen, new Rect(-16.5, -34, 33, 31), radius, radius);

            // Glossy 3D highlight sheen on upper-left
            if (is3D)
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(145, 255, 255, 255)), null, new Point(-6, -28), 6.0, 2.8);

            // Belly / Visor / Scarf / Headband
            if (a.Species == CharacterSpecies.Tiko)
                dc.DrawRoundedRectangle(new SolidColorBrush(bellyCol), null, new Rect(-12, -27, 24, 14.5), 5, 5);
            else
                dc.DrawEllipse(new SolidColorBrush(bellyCol), null, new Point(0, -11.5), 9.5, 6.0);

            if (a.Species == CharacterSpecies.Pebble)
                dc.DrawRoundedRectangle(MakeToyBrush(accentCol, is3D), null, new Rect(-13.5, -17.5, 27, 4.6), 2.3, 2.3);
            if (a.Species == CharacterSpecies.Koko)
                dc.DrawRoundedRectangle(MakeToyBrush(accentCol, is3D), null, new Rect(-16.5, -32.5, 33, 4.2), 2, 2);

            // Clean Expressive Eyes & Smile
            double eyeY = a.Species == CharacterSpecies.Boba ? -28.5 : (a.Species == CharacterSpecies.Pebble ? -26.5 : -21.5);
            var eyeBrush = a.Species == CharacterSpecies.Tiko ? new SolidColorBrush(accentCol) : new SolidColorBrush(Color.FromRgb(22, 26, 38));
            foreach (double ex in new[] { -5.0, 6.8 })
            {
                if (a.IsBlinking || a.State == BehaviorState.Sleeping)
                    dc.DrawLine(new Pen(eyeBrush, 1.8), new Point(ex - 2.4, eyeY), new Point(ex + 2.4, eyeY));
                else
                {
                    dc.DrawEllipse(eyeBrush, null, new Point(ex, eyeY), 2.4, 2.6);
                    if (a.Species != CharacterSpecies.Tiko)
                        dc.DrawEllipse(Brushes.White, null, new Point(ex - 0.8, eyeY - 0.9), 0.9, 0.9);
                }
            }
            if (a.Species != CharacterSpecies.Tiko)
            {
                var cheek = new SolidColorBrush(Color.FromArgb(150, 255, 138, 168));
                dc.DrawEllipse(cheek, null, new Point(-9.2, eyeY + 4.0), 2.6, 1.5);
                dc.DrawEllipse(cheek, null, new Point(11.0, eyeY + 4.0), 2.6, 1.5);
            }

            // Story Props (Deep Fishing Line, Swim Goggles, Pop Blaster, Chai Cup, Hanging Paws!)
            if (a.State == BehaviorState.HangingFromEdge)
            {
                foreach (double px in new[] { -7.0, 7.0 })
                    dc.DrawEllipse(Brushes.White, new Pen(Brushes.DarkSlateGray, 1.3), new Point(px, -35), 3.2, 3.2);
            }
            else if (a.State == BehaviorState.SwimmingAcross)
            {
                var gPen = new Pen(new SolidColorBrush(Color.FromRgb(36, 143, 240)), 1.8);
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(130, 140, 235, 255)), gPen, new Point(-5.0, eyeY), 3.8, 2.8);
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(130, 140, 235, 255)), gPen, new Point(6.8, eyeY), 3.8, 2.8);
            }
            else if (a.State == BehaviorState.ShootingParachute)
            {
                dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(250, 108, 72)), null, new Rect(12, -24, 14, 6), 3, 3);
            }
            else if (a.State == BehaviorState.SippingChai)
            {
                dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromRgb(255, 246, 232)), new Pen(Brushes.Sienna, 1.3), new Rect(12, -14, 9, 9.5), 2, 2);
            }
            else if (a.State == BehaviorState.Fishing)
            {
                double depth = Math.Clamp(a.FishingDepth / Math.Max(0.5, sc), 100, 230);
                double endY = a.CaughtFish ? (depth * 0.25) : depth;
                dc.DrawLine(new Pen(Brushes.Peru, 2.4), new Point(10, -12), new Point(42, -32));
                dc.DrawLine(new Pen(new SolidColorBrush(Color.FromArgb(230, 198, 242, 255)), 1.5), new Point(42, -32), new Point(42, endY));
                if (a.CaughtFish)
                    dc.DrawEllipse(new SolidColorBrush(Color.FromRgb(255, 189, 46)), null, new Point(42, endY + 3), 8, 4.8);
                else
                    dc.DrawEllipse(Brushes.Crimson, null, new Point(42, endY), 3.5, 3.5);
            }

            dc.Pop();
            dc.Pop();
        }

        private static void DrawThoughtBubbles(DrawingContext dc, List<DesklingActor> actors, double size, double width, double dpi)
        {
            double sc = size / 48.0;
            var placed = new List<Rect>();
            foreach (var a in actors)
            {
                if (string.IsNullOrEmpty(a.ThoughtText)) continue;
                var ft = new FormattedText(a.ThoughtText, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, UiFont, 11.5, new SolidColorBrush(Color.FromRgb(22, 28, 42)), dpi);
                double bw = ft.Width + 18, bh = ft.Height + 10;
                double bx = Math.Clamp(a.X - bw * 0.5, 8, Math.Max(8, width - bw - 8));
                double extraY = (a.State is BehaviorState.Parachuting or BehaviorState.DiscoDancing) ? 76 * sc : 54 * sc;
                double by = Math.Max(12, a.Y - extraY - bh);

                var rect = new Rect(bx, by, bw, bh);
                for (int k = 0; k < 4; k++)
                {
                    bool hit = false;
                    foreach (var p in placed)
                    {
                        if (p.IntersectsWith(rect)) { by = Math.Max(8, p.Top - bh - 6); rect = new Rect(bx, by, bw, bh); hit = true; break; }
                    }
                    if (!hit) break;
                }
                placed.Add(rect);

                dc.DrawRoundedRectangle(new SolidColorBrush(Color.FromArgb(242, 255, 255, 255)), new Pen(new SolidColorBrush(Color.FromArgb(40, 0, 0, 0)), 1.0), rect, 11, 11);
                dc.DrawText(ft, new Point(rect.X + 9, rect.Y + 5));
            }
        }
    }
}
