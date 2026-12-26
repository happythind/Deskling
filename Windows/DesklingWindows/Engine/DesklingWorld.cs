using System;
using System.Collections.Generic;
using System.Linq;
using DesklingWindows.Audio;
using DesklingWindows.Models;

namespace DesklingWindows.Engine
{
    public sealed class DesklingActor
    {
        public Guid Id { get; } = Guid.NewGuid();
        public CharacterSpecies Species { get; set; }
        public SpeciesMeta Meta => SpeciesCatalog.Get(Species);

        // Feet position in WPF DIPs (+Y DOWN)
        public double X, Y, Vx, Vy;
        public bool FacingRight = true;
        public BehaviorState State = BehaviorState.Parachuting;
        public string? CurrentSurfaceId;
        public string? IgnoredSurfaceId;
        public double TargetX;
        public BehaviorState? PendingArrival;

        public string? ThoughtText;
        public double ThoughtTimer;
        public double AnimTime, StateTimer, StateDuration = 2.0;
        public double BlinkTimer = 2.4;
        public bool IsBlinking;
        public double SquashX = 1.0, SquashY = 1.0;

        public bool IsBeingDragged;
        public double FallStartY;
        public double ParticleCd;
        public double FishingDepth = 150;
        public bool CaughtFish;
        public double SwimBaseY = 300, SwimDir = 1;
        public double PortalDestX, PortalDestY;
        public string? PortalDestSurfId;
        public bool PortalSwapped;
        public double PetDist, LastPetX, LastPetY;
        public bool HasLastPet;

        public DesklingActor(CharacterSpecies species, double x, double y)
        {
            Species = species;
            X = x; Y = y; FallStartY = y;
        }

        public void Say(string text, double dur = 2.4)
        {
            ThoughtText = text;
            ThoughtTimer = dur;
        }

        public bool HitTest(double px, double py, double size)
        {
            double w = size * 1.18, h = size * 1.18;
            return px >= X - w * 0.5 && px <= X + w * 0.5 && py >= Y - h && py <= Y + 6;
        }
    }

    /// <summary>
    /// Full Windows physics, shape-aware AI, and StoryDirector (Parachute Pop Revenge,
    /// Cute Wrestling, Aquarium Swim, Portal Warp, Buddy Chat, Deep Fishing, and Drop-Snap).
    /// </summary>
    public sealed class DesklingWorld
    {
        private const double Gravity = 1080.0;
        private readonly Random _rng = new();

        public List<DesklingActor> Actors { get; } = new();
        public List<Particle> Particles { get; } = new();
        public List<ActivePortal> Portals { get; } = new();
        public List<Surface> Surfaces { get; private set; } = new();
        public DesklingSettings Settings { get; } = new();
        public SoundSynth Audio { get; } = new();
        public double ScreenWidth { get; set; } = 1920;
        public double ScreenHeight { get; set; } = 1080;

        // Active multi-actor story tracking
        private string? _activeStory; // "parachute", "wrestle", "chat"
        private Guid _storyA, _storyB;
        private int _storyPhase;
        private double _storyTimer, _storySubTimer;
        private string _chatLine2 = "";
        private double _autoStoryCd = 18.0;

        public DesklingWorld()
        {
            SyncRoster(Settings.ActiveRoster);
        }

        public void SyncRoster(List<CharacterSpecies> roster)
        {
            var clamped = roster.Count == 0 ? new List<CharacterSpecies> { CharacterSpecies.Bloop } : roster.Take(6).ToList();
            Settings.ActiveRoster = clamped;
            var rem = new List<CharacterSpecies>(clamped);
            var kept = new List<DesklingActor>();
            foreach (var a in Actors)
            {
                int i = rem.IndexOf(a.Species);
                if (i >= 0) { kept.Add(a); rem.RemoveAt(i); }
            }
            for (int idx = 0; idx < rem.Count; idx++)
            {
                var sp = rem[idx];
                double sx = ScreenWidth * 0.35 + idx * 96;
                var actor = new DesklingActor(sp, sx, 90);
                actor.Say(DesklingStrings.Pick($"Hi! I'm {SpeciesCatalog.Get(sp).Name}! ✨", $"ਸਤਿ ਸ੍ਰੀ ਅਕਾਲ! ਮੈਂ {SpeciesCatalog.Get(sp).Name} ਹਾਂ ✨", Settings.Language), 3.0);
                kept.Add(actor);
            }
            Actors.Clear();
            Actors.AddRange(kept);
        }

        public void UpdateSurfaces(List<Surface> updated)
        {
            Surfaces = updated;
        }

        public void RegisterDropSurface(Surface surf)
        {
            if (!Surfaces.Exists(s => s.Id == surf.Id))
                Surfaces.Add(surf);
        }

        public Surface? BestDropSurface(double x, double y)
        {
            Surface? best = null;
            double bestScore = double.MaxValue;
            foreach (var s in Surfaces)
            {
                if (s.Kind == SurfaceKind.ScreenFloor) continue;
                if (x < s.Left - 18 || x > s.Right + 18 || y < s.Top - 52 || y > s.Bottom + 24) continue;
                double score = Math.Abs(y - s.Top) + Math.Abs(x - s.MidX) * 0.25 + (s.Width * s.Height) / 50000.0;
                if (score < bestScore) { bestScore = score; best = s; }
            }
            return best;
        }

        public void SpawnParticle(ParticleKind kind, double x, double y, double vx, double vy, double life = 1.0, double size = 6, int colorIndex = 0)
        {
            if (Particles.Count >= 180) return;
            Particles.Add(new Particle { Kind = kind, X = x, Y = y, Vx = vx, Vy = vy, Lifetime = life, Size = size, ColorIndex = colorIndex });
        }

        public void SpawnPortal(double x, double y, bool isExit)
        {
            if (Portals.Count >= 8) return;
            Portals.Add(new ActivePortal { X = x, Y = y, IsExit = isExit, Lifetime = 1.45 });
        }

        // MARK: - Drag & Drop Magnet Snap

        public void EndDrag(DesklingActor a, Surface? snapped)
        {
            a.IsBeingDragged = false;
            a.IgnoredSurfaceId = null;
            if (snapped != null && Math.Sqrt(a.Vx * a.Vx + a.Vy * a.Vy) < 420)
            {
                a.Vx = 0; a.Vy = 0; a.CurrentSurfaceId = snapped.Id; a.StateTimer = 0;
                a.SquashX = 1.2; a.SquashY = 0.8;
                var lang = Settings.Language;
                if (snapped.Kind == SurfaceKind.TextLine && snapped.IsHangable)
                {
                    a.X = Math.Clamp(a.X, snapped.Left + 10, Math.Max(snapped.Left + 10, snapped.Right - 10));
                    a.Y = snapped.Bottom + Settings.CharacterSize * 0.72;
                    a.State = BehaviorState.HangingFromEdge; a.StateDuration = 5.0;
                    a.Say(DesklingStrings.Pick("Hanging on letters! 🐒", "ਅੱਖਰਾਂ ਨਾਲ ਲਮਕ ਗਿਆ! 🐒", lang), 2.5);
                    Audio.PlayChirp(a.Meta.BasePitchHz);
                    return;
                }
                if (snapped.Kind == SurfaceKind.Bar && snapped.Width >= 100)
                {
                    a.X = Math.Clamp(a.X, snapped.Left + 14, Math.Max(snapped.Left + 14, snapped.Right - 14));
                    a.Y = snapped.Top; a.State = BehaviorState.BarSliding; a.StateDuration = 3.2;
                    a.TargetX = a.X < snapped.MidX ? snapped.Right - 16 : snapped.Left + 16;
                    a.Say(DesklingStrings.Pick("Bar skateboard surf! 🛹", "ਬਾਰ 'ਤੇ ਸਲਾਈਡ! 🛹", lang), 2.2);
                    Audio.PlayLand(a.Meta.BasePitchHz);
                    return;
                }
                if (snapped.Kind == SurfaceKind.IconOrLogo)
                {
                    a.X = snapped.MidX; a.Y = snapped.Top; a.State = BehaviorState.HuggingLogo; a.StateDuration = 4.6;
                    a.Say(DesklingStrings.Pick("My favorite icon! ⭐", "ਮੇਰਾ ਪਿਆਰਾ ਆਈਕਨ! ⭐", lang), 2.4);
                    Audio.PlayChirp(a.Meta.BasePitchHz);
                    return;
                }
                a.X = Math.Clamp(a.X, snapped.Left + 10, Math.Max(snapped.Left + 10, snapped.Right - 10));
                a.Y = snapped.Top; a.State = BehaviorState.ButtonBouncing; a.StateDuration = 3.8;
                a.Say(DesklingStrings.Pick("Boing boing! 🟢", "ਬਟਨ 'ਤੇ ਟੱਪੋ! 🟢", lang), 2.2);
                Audio.PlayJump(a.Meta.BasePitchHz);
                return;
            }
            a.State = BehaviorState.Falling;
            a.FallStartY = a.Y;
        }

        // MARK: - Story & Antics Triggers

        public void TriggerStory(MiniStoryKind story)
        {
            Audio.Enabled = Settings.SoundEnabled;
            if ((story == MiniStoryKind.ParachutePopRevenge || story == MiniStoryKind.CuteWrestling || story == MiniStoryKind.BuddyConversation) && Actors.Count < 2)
            {
                var partner = Actors.FirstOrDefault()?.Species == CharacterSpecies.Mochi ? CharacterSpecies.Bloop : CharacterSpecies.Mochi;
                var next = new List<CharacterSpecies>(Settings.ActiveRoster) { partner };
                SyncRoster(next);
            }

            var lang = Settings.Language;
            if (story == MiniStoryKind.ParachutePopRevenge && Actors.Count >= 2)
            {
                var victim = Actors[0]; var shooter = Actors[1];
                var baseSurf = Surfaces.FirstOrDefault(s => s.Kind == SurfaceKind.Taskbar) ?? Surfaces.FirstOrDefault();
                shooter.X = ScreenWidth * 0.56;
                shooter.Y = baseSurf?.Top ?? (ScreenHeight - 48);
                shooter.CurrentSurfaceId = baseSurf?.Id;
                shooter.Vx = 0; shooter.Vy = 0; shooter.State = BehaviorState.ShootingParachute;
                shooter.FacingRight = false; shooter.StateTimer = 0; shooter.StateDuration = 4.0;
                shooter.Say(DesklingStrings.Pick("Hehe target locked! 🎯", "ਹਾਹਾ ਨਿਸ਼ਾਨਾ ਪੱਕਾ! 🎯", lang), 2.4);

                victim.CurrentSurfaceId = null;
                victim.X = Math.Max(120, shooter.X - 170);
                victim.Y = Math.Max(100, shooter.Y - 340);
                victim.Vx = 12; victim.Vy = 46; victim.FacingRight = true;
                victim.State = BehaviorState.Parachuting; victim.StateTimer = 0; victim.StateDuration = 4.0;
                victim.Say(DesklingStrings.Pick("Parachute! ☂️", "ਪੈਰਾਸ਼ੂਟ ਖੁੱਲ੍ਹ ਗਿਆ! ☂️", lang), 2.0);
                _activeStory = "parachute"; _storyA = victim.Id; _storyB = shooter.Id;
                _storyPhase = 0; _storyTimer = 0; _storySubTimer = 0.45;
            }
            else if (story == MiniStoryKind.CuteWrestling && Actors.Count >= 2)
            {
                StartWrestling(Actors[0], Actors[1]);
            }
            else if (story == MiniStoryKind.AquariumSwim)
            {
                foreach (var a in Actors) StartSwim(a);
            }
            else if (story == MiniStoryKind.PortalWarp)
            {
                foreach (var a in Actors) StartPortalWarp(a);
            }
            else if (story == MiniStoryKind.BuddyConversation && Actors.Count >= 2)
            {
                var a = Actors[0]; var b = Actors[1];
                var (l1, l2) = DesklingStrings.RandomConversation(lang);
                a.FacingRight = b.X >= a.X; b.FacingRight = a.X >= b.X;
                a.State = BehaviorState.Conversing; b.State = BehaviorState.Conversing;
                a.StateTimer = 0; b.StateTimer = 0; a.StateDuration = 4.2; b.StateDuration = 4.2;
                a.Say(l1, 2.4); Audio.PlayChirp(a.Meta.BasePitchHz);
                _activeStory = "chat"; _storyA = a.Id; _storyB = b.Id;
                _chatLine2 = l2; _storyPhase = 0; _storyTimer = 0;
            }
        }

        private void StartWrestling(DesklingActor winner, DesklingActor loser)
        {
            var arena = Surfaces.FirstOrDefault(s => s.Id == winner.CurrentSurfaceId && s.Width >= 90)
                ?? Surfaces.FirstOrDefault(s => s.Kind == SurfaceKind.Taskbar)
                ?? Surfaces.FirstOrDefault();
            double cx = arena?.MidX ?? ScreenWidth * 0.5;
            double cy = arena?.Top ?? (ScreenHeight - 48);
            winner.X = cx - 18; winner.Y = cy; winner.CurrentSurfaceId = arena?.Id;
            loser.X = cx + 18; loser.Y = cy; loser.CurrentSurfaceId = arena?.Id;
            winner.Vx = winner.Vy = loser.Vx = loser.Vy = 0;
            winner.State = BehaviorState.Wrestling; loser.State = BehaviorState.Wrestling;
            winner.StateTimer = loser.StateTimer = 0; winner.StateDuration = loser.StateDuration = 5.0;
            winner.Say(DesklingStrings.Pick("Wrestling time! 🤼💥", "ਆਜਾ ਕੁਸ਼ਤੀ ਕਰੀਏ! 🤼💥", Settings.Language), 2.2);
            loser.Say("Bring it! 🥊", 2.0);
            Audio.PlayWrestlePow();
            _activeStory = "wrestle"; _storyA = winner.Id; _storyB = loser.Id;
            _storyPhase = 0; _storyTimer = 0; _storySubTimer = 0.2;
        }

        public void StartSwim(DesklingActor a)
        {
            if (a.IsBeingDragged) return;
            a.CurrentSurfaceId = null; a.State = BehaviorState.SwimmingAcross;
            a.StateTimer = 0; a.StateDuration = 5.6;
            a.SwimDir = a.X > ScreenWidth * 0.5 ? -1 : 1;
            a.FacingRight = a.SwimDir > 0;
            a.SwimBaseY = Math.Clamp(a.Y - 90, ScreenHeight * 0.24, ScreenHeight * 0.68);
            a.Y = a.SwimBaseY;
            a.Say(DesklingStrings.Pick("Swimming through screen! 🏊", "ਸਕਰੀਨ 'ਚ ਤੈਰਨ ਚੱਲੇ! 🏊", Settings.Language), 2.8);
            Audio.PlaySplash();
        }

        public void StartPortalWarp(DesklingActor a)
        {
            if (a.IsBeingDragged) return;
            var targets = Surfaces.Where(s => s.Id != a.CurrentSurfaceId && s.Kind != SurfaceKind.ScreenFloor && s.Width >= 44).ToList();
            var pick = targets.Count > 0 ? targets[_rng.Next(targets.Count)] : null;
            a.PortalDestX = pick != null ? pick.MidX : (140 + _rng.NextDouble() * Math.Max(100, ScreenWidth - 280));
            a.PortalDestY = pick != null ? pick.Top - 10 : ScreenHeight * 0.45;
            a.PortalDestSurfId = pick?.Id;
            a.PortalSwapped = false;
            a.CurrentSurfaceId = null; a.State = BehaviorState.PortalDive;
            a.StateTimer = 0; a.StateDuration = 1.85;
            a.Say(DesklingStrings.Pick("Into the portal! 🌀", "ਪੋਰਟਲ 'ਚ ਵੜ ਗਿਆ! 🌀", Settings.Language), 1.5);
            SpawnPortal(a.X, a.Y - 22, false);
            Audio.PlayPortal();
        }

        public void TriggerAllAction(string action)
        {
            var lang = Settings.Language;
            foreach (var a in Actors)
            {
                if (a.IsBeingDragged) continue;
                switch (action)
                {
                    case "disco":
                        a.State = BehaviorState.DiscoDancing; a.StateTimer = 0; a.StateDuration = 5.8;
                        a.Say(DesklingStrings.Pick("Balle balle party! 🪩", "ਬੱਲੇ-ਬੱਲੇ ਡਿਸਕੋ! 🪩", lang), 2.8);
                        Audio.PlayChirp(680);
                        break;
                    case "chai":
                        a.State = BehaviorState.SippingChai; a.StateTimer = 0; a.StateDuration = 5.0;
                        a.Say(DesklingStrings.Pick("Hot Masala Chai! ☕", "ਗਰਮਾ-ਗਰਮ ਚਾਹ! ☕", lang), 2.8);
                        Audio.PlayTone(0.15, 380, 540, 0.16, 0.3);
                        break;
                    case "fish":
                        a.CaughtFish = false; a.FishingDepth = 175;
                        a.State = BehaviorState.Fishing; a.StateTimer = 0; a.StateDuration = 6.8;
                        a.Say(DesklingStrings.Pick("Deep cast… waiting 🎣", "ਡੂੰਘਾ ਕੰਡਾ ਸੁੱਟਿਆ… 🎣", lang), 2.8);
                        break;
                    case "feed":
                        a.State = BehaviorState.Eating; a.StateTimer = 0; a.StateDuration = 5.2;
                        a.Say(DesklingStrings.Pick($"Nom {a.Meta.Snack} 🍽️", "ਰੋਟੀ-ਪਾਣੀ ਖਾਈਏ! 🍽️", lang), 2.6);
                        Audio.PlayTone(0.07, a.Meta.BasePitchHz * 0.85, a.Meta.BasePitchHz * 0.45, 0.16, 0.4);
                        break;
                    case "jump":
                        JumpToRandomSurface(a);
                        break;
                }
            }
        }

        // MARK: - 60 FPS Simulation Tick

        public void Step(double dt)
        {
            if (Settings.IsPaused) return;
            Audio.Enabled = Settings.SoundEnabled;
            dt = Math.Clamp(dt, 0.001, 0.05);

            StepStories(dt);

            foreach (var a in Actors)
                StepActor(a, dt);

            for (int i = Portals.Count - 1; i >= 0; i--)
            {
                Portals[i].Age += dt;
                if (Portals[i].Expired) Portals.RemoveAt(i);
            }

            for (int i = Particles.Count - 1; i >= 0; i--)
            {
                var p = Particles[i];
                p.Age += dt;
                if (p.Expired) { Particles.RemoveAt(i); continue; }
                if (p.Kind is ParticleKind.Crumb or ParticleKind.BathroomMist or ParticleKind.FishSplash or ParticleKind.PaintDot or ParticleKind.ParachuteScrap)
                    p.Vy += 300 * dt;
                else if (p.Kind is ParticleKind.Heart or ParticleKind.Zzz or ParticleKind.MusicNote or ParticleKind.Sparkle or ParticleKind.Steam or ParticleKind.RainbowStar or ParticleKind.Bubble or ParticleKind.DizzyStar)
                    p.Vx += Math.Sin(p.Age * 6) * 14 * dt;
                p.X += p.Vx * dt;
                p.Y += p.Vy * dt;
            }
        }

        private void StepStories(double dt)
        {
            if (_activeStory == null)
            {
                if (!Settings.StoriesEnabled) return;
                _autoStoryCd -= dt;
                if (_autoStoryCd <= 0)
                {
                    _autoStoryCd = 24 + _rng.NextDouble() * 14;
                    double r = _rng.NextDouble();
                    if (Actors.Count >= 2 && r < 0.30) TriggerStory(MiniStoryKind.ParachutePopRevenge);
                    else if (Actors.Count >= 2 && r < 0.56) TriggerStory(MiniStoryKind.CuteWrestling);
                    else if (Actors.Count >= 2 && r < 0.74) TriggerStory(MiniStoryKind.BuddyConversation);
                    else if (Actors.Count > 0)
                    {
                        var pick = Actors[_rng.Next(Actors.Count)];
                        if (_rng.NextDouble() < 0.5) StartSwim(pick); else StartPortalWarp(pick);
                    }
                }
                return;
            }

            var a = Actors.FirstOrDefault(x => x.Id == _storyA);
            var b = Actors.FirstOrDefault(x => x.Id == _storyB);
            if (a == null || b == null || a.IsBeingDragged || b.IsBeingDragged) { _activeStory = null; return; }

            _storyTimer += dt;
            _storySubTimer -= dt;
            var lang = Settings.Language;

            if (_activeStory == "parachute")
            {
                if (_storyPhase == 0)
                {
                    a.State = BehaviorState.Parachuting; a.Vy = 38; a.Vx = Math.Sin(_storyTimer * 3) * 16;
                    b.State = BehaviorState.ShootingParachute; b.FacingRight = a.X >= b.X;
                    if (_storySubTimer <= 0 && _storyTimer < 1.8)
                    {
                        _storySubTimer = 0.48;
                        double dx = a.X - b.X, dy = (a.Y - 52) - (b.Y - 22);
                        double dist = Math.Max(1, Math.Sqrt(dx * dx + dy * dy));
                        SpawnParticle(ParticleKind.PopPellet, b.X + (b.FacingRight ? 18 : -18), b.Y - 22, dx / dist * 520, dy / dist * 520, dist / 520 + 0.05, 7);
                        Audio.PlayPopShot();
                    }
                    if (_storyTimer >= 1.95)
                    {
                        _storyPhase = 1; _storyTimer = 0;
                        a.State = BehaviorState.Plummeting; a.Vy = 80;
                        a.Say(DesklingStrings.Pick("WAIT—MY CHUTE!! 💥", "ਓਏ ਮੇਰਾ ਪੈਰਾਸ਼ੂਟ ਫੱਟ ਗਿਆ! 💥", lang), 2.2);
                        b.State = BehaviorState.HappyPet; b.Say("Oops hehe! 🤭", 1.5);
                        Audio.PlayParachutePop();
                        for (int i = 0; i < 8; i++)
                            SpawnParticle(ParticleKind.ParachuteScrap, a.X + (_rng.NextDouble() - 0.5) * 28, a.Y - 52, (_rng.NextDouble() - 0.5) * 220, -40 - _rng.NextDouble() * 110, 1.0, 8, i % 2);
                    }
                }
                else if (_storyPhase == 1)
                {
                    if (a.State != BehaviorState.Plummeting && a.State != BehaviorState.Falling || _storyTimer > 2.3)
                    {
                        _storyPhase = 2; _storyTimer = 0;
                        a.Say(DesklingStrings.Pick("HEY! You popped my chute! 😤", "ਓਏ! ਤੂੰ ਪੈਰਾਸ਼ੂਟ ਕਿਉਂ ਫਾੜਿਆ?! 😤", lang), 2.0);
                    }
                }
                else if (_storyTimer >= 1.0)
                {
                    _activeStory = null;
                    StartWrestling(a, b);
                }
            }
            else if (_activeStory == "wrestle")
            {
                if (_storyPhase == 0)
                {
                    a.State = BehaviorState.Wrestling; b.State = BehaviorState.Wrestling;
                    double cx = (a.X + b.X) * 0.5;
                    a.X = cx + Math.Sin(_storyTimer * 14) * 16;
                    b.X = cx - Math.Sin(_storyTimer * 14) * 16;
                    b.Y = a.Y;
                    if (_storySubTimer <= 0)
                    {
                        _storySubTimer = 0.28;
                        SpawnParticle(_rng.NextDouble() < 0.55 ? ParticleKind.PowBurst : ParticleKind.DustPuff, cx + (_rng.NextDouble() - 0.5) * 40, a.Y - 14 - _rng.NextDouble() * 28, (_rng.NextDouble() - 0.5) * 80, -35 - _rng.NextDouble() * 40, 0.65, 11, _rng.Next(6));
                        Audio.PlayWrestlePow();
                    }
                    if (_storyTimer >= 2.0)
                    {
                        _storyPhase = 1; _storyTimer = 0;
                        a.State = BehaviorState.LiftingBuddy; b.State = BehaviorState.BodySlammed; b.CurrentSurfaceId = null;
                        a.Say(DesklingStrings.Pick("Up you go!! 💪", "ਚੱਕ 'ਤਾ ਉੱਪਰ!! 💪", lang), 1.4);
                        b.Say("WHOA!! 😵‍💫", 1.4);
                    }
                }
                else if (_storyPhase == 1)
                {
                    a.State = BehaviorState.LiftingBuddy; b.State = BehaviorState.BodySlammed;
                    b.X = a.X + Math.Sin(_storyTimer * 12) * 5;
                    b.Y = a.Y - Settings.CharacterSize * 0.92;
                    b.Vx = 0; b.Vy = 0;
                    if (_storyTimer >= 1.15)
                    {
                        _storyPhase = 2; _storyTimer = 0;
                        double dir = a.X > ScreenWidth * 0.5 ? -1 : 1;
                        a.FacingRight = dir > 0;
                        b.Vx = dir * 280; b.Vy = -310; b.FallStartY = b.Y;
                        a.State = BehaviorState.HappyPet; a.StateTimer = 0; a.StateDuration = 2.0;
                        a.Say(DesklingStrings.Pick("Haha rematch later! 😂", "ਹਾਹਾ ਫਿਰ ਲੜਾਂਗੇ! 😂", lang), 2.2);
                        b.Say(DesklingStrings.Pick("Whoa! Good slam! 😵‍💫", "ਵਾਹ! ਤਕੜਾ ਦਾਅ ਲਾਇਆ! 😵‍💫", lang), 2.2);
                        Audio.PlayWrestlePow();
                    }
                }
                else if (_storyTimer >= 1.6)
                {
                    _activeStory = null;
                }
            }
            else if (_activeStory == "chat")
            {
                if (_storyPhase == 0 && _storyTimer >= 1.75)
                {
                    _storyPhase = 1;
                    b.Say(_chatLine2, 2.3);
                    Audio.PlayChirp(b.Meta.BasePitchHz);
                }
                if (_storyTimer >= 4.0)
                {
                    a.State = BehaviorState.Waving; b.State = BehaviorState.Waving;
                    a.StateTimer = b.StateTimer = 0; a.StateDuration = b.StateDuration = 1.2;
                    _activeStory = null;
                }
            }
        }

        private void StepActor(DesklingActor a, double dt)
        {
            a.AnimTime += dt;
            a.StateTimer += dt;
            a.ParticleCd = Math.Max(0, a.ParticleCd - dt);
            a.SquashX += (1 - a.SquashX) * Math.Min(1, dt * 12);
            a.SquashY += (1 - a.SquashY) * Math.Min(1, dt * 12);
            if (a.ThoughtTimer > 0) { a.ThoughtTimer -= dt; if (a.ThoughtTimer <= 0) a.ThoughtText = null; }
            a.BlinkTimer -= dt;
            if (a.BlinkTimer <= 0) { a.IsBlinking = !a.IsBlinking; a.BlinkTimer = a.IsBlinking ? 0.13 : 2.2 + _rng.NextDouble() * 3.0; }
            if (a.IsBeingDragged) return;

            var surf = Surfaces.FirstOrDefault(s => s.Id == a.CurrentSurfaceId);

            if (a.State is BehaviorState.Jumping or BehaviorState.Falling or BehaviorState.Parachuting or BehaviorState.Plummeting or BehaviorState.BodySlammed)
            {
                double prevY = a.Y;
                if (a.State == BehaviorState.Parachuting)
                {
                    double term = a.Meta.NaturalGlider ? 155 : 125;
                    a.Vy = Math.Min(term, a.Vy + Gravity * 0.25 * dt);
                    a.Vx *= Math.Pow(0.35, dt);
                    a.Vx += Math.Sin(a.AnimTime * 4.5) * 18 * dt;
                }
                else
                {
                    a.Vy = Math.Min(920, a.Vy + Gravity * dt);
                    if (a.State != BehaviorState.Plummeting && a.State != BehaviorState.BodySlammed && a.Vy > 120 && (a.Y - a.FallStartY) > 155)
                    {
                        a.State = BehaviorState.Parachuting;
                        if (!a.Meta.NaturalGlider) a.Say(DesklingStrings.Pick("Parachute! ☂️", "ਪੈਰਾਸ਼ੂਟ ਖੁੱਲ੍ਹ ਗਿਆ! ☂️", Settings.Language), 1.4);
                    }
                }
                a.X += a.Vx * dt; a.Y += a.Vy * dt;
                if (a.X < 24) { a.X = 24; a.Vx = Math.Abs(a.Vx) * 0.45; a.FacingRight = true; }
                if (a.X > ScreenWidth - 24) { a.X = ScreenWidth - 24; a.Vx = -Math.Abs(a.Vx) * 0.45; a.FacingRight = false; }

                if (a.Vy >= 0)
                {
                    Surface? best = null;
                    foreach (var s in Surfaces)
                    {
                        if (s.Id == a.IgnoredSurfaceId || s.Width < 18) continue;
                        if (a.X + 12 >= s.Left && a.X - 12 <= s.Right && prevY <= s.Top + 4 && a.Y >= s.Top - 2)
                            if (best == null || s.Top < best.Top) best = s;
                    }
                    if (best != null)
                    {
                        bool hard = a.State is BehaviorState.Plummeting or BehaviorState.BodySlammed;
                        a.Y = best.Top;
                        a.X = Math.Clamp(a.X, best.Left + 10, Math.Max(best.Left + 10, best.Right - 10));
                        a.Vx = a.Vy = 0; a.CurrentSurfaceId = best.Id; a.IgnoredSurfaceId = null;
                        a.SquashX = hard ? 1.35 : 1.25; a.SquashY = hard ? 0.66 : 0.76;
                        Audio.PlayLand(a.Meta.BasePitchHz);
                        a.State = hard ? BehaviorState.Tripped : (a.PendingArrival ?? BehaviorState.Idle);
                        a.PendingArrival = null; a.StateTimer = 0; a.StateDuration = 1.6;
                        return;
                    }
                }
                if (a.Y >= ScreenHeight - 2)
                {
                    a.Y = ScreenHeight - 2; a.Vx = a.Vy = 0; a.CurrentSurfaceId = "floor"; a.IgnoredSurfaceId = null;
                    a.State = BehaviorState.Idle; a.StateTimer = 0; a.StateDuration = 1.2;
                }
                return;
            }

            if (a.State == BehaviorState.SwimmingAcross)
            {
                a.X += a.SwimDir * 170 * dt;
                a.Y = a.SwimBaseY + Math.Sin(a.AnimTime * 4.2) * 32;
                a.FacingRight = a.SwimDir > 0;
                if (a.ParticleCd <= 0)
                {
                    a.ParticleCd = 0.14;
                    SpawnParticle(ParticleKind.Bubble, a.X - a.SwimDir * 18, a.Y - 12 - _rng.NextDouble() * 14, -a.SwimDir * 25, -30 - _rng.NextDouble() * 25, 1.3, 7);
                }
                if (a.StateTimer >= a.StateDuration || a.X < 50 || a.X > ScreenWidth - 50)
                {
                    a.State = BehaviorState.Falling; a.FallStartY = a.Y; a.Vx = a.SwimDir * 50; a.Vy = -50;
                }
                return;
            }

            if (a.State == BehaviorState.PortalDive)
            {
                if (!a.PortalSwapped && a.StateTimer >= 0.72)
                {
                    a.PortalSwapped = true;
                    a.X = a.PortalDestX; a.Y = a.PortalDestY;
                    SpawnPortal(a.X, a.Y - 18, true);
                    Audio.PlayPortal();
                    a.Say(DesklingStrings.Pick("Ta-da! Teleport! ✨", "ਲਓ ਜੀ ਆ ਗਿਆ! ✨", Settings.Language), 2.0);
                }
                if (a.StateTimer >= a.StateDuration)
                {
                    a.CurrentSurfaceId = a.PortalDestSurfId;
                    a.State = BehaviorState.Falling; a.FallStartY = a.Y;
                }
                return;
            }

            if (a.State is BehaviorState.ShootingParachute or BehaviorState.Wrestling or BehaviorState.LiftingBuddy or BehaviorState.Conversing)
            {
                if (_activeStory == null && a.StateTimer >= a.StateDuration) PlanNext(a);
                return;
            }

            if (a.State == BehaviorState.HangingFromEdge)
            {
                if (surf != null)
                {
                    a.Y = surf.Bottom + Settings.CharacterSize * 0.72;
                    if (a.StateTimer >= a.StateDuration)
                    {
                        a.Y = surf.Top; a.State = BehaviorState.Idle; a.StateTimer = 0; a.StateDuration = 1.4;
                    }
                }
                else { a.State = BehaviorState.Falling; a.FallStartY = a.Y; }
                return;
            }

            if (surf == null || a.X < surf.Left - 8 || a.X > surf.Right + 8 || Math.Abs(a.Y - surf.Top) > 36)
            {
                a.CurrentSurfaceId = null; a.State = BehaviorState.Falling; a.FallStartY = a.Y;
                return;
            }
            a.Y = surf.Top;

            if (a.State is BehaviorState.Walking or BehaviorState.BellySliding or BehaviorState.BarSliding)
            {
                double speed = (a.State is BehaviorState.BellySliding or BehaviorState.BarSliding) ? a.Meta.WalkSpeed * 2.0 : a.Meta.WalkSpeed;
                double dx = a.TargetX - a.X;
                if (Math.Abs(dx) <= 6 || a.StateTimer >= a.StateDuration) { PlanNext(a); return; }
                a.FacingRight = dx >= 0;
                a.X += (a.FacingRight ? 1 : -1) * speed * dt;
                if (a.State == BehaviorState.BarSliding && a.ParticleCd <= 0)
                {
                    a.ParticleCd = 0.12;
                    SpawnParticle(ParticleKind.RainbowStar, a.X - (a.FacingRight ? 12 : -12), a.Y - 4, 0, -20, 0.5, 6, _rng.Next(6));
                }
            }
            else if (a.State == BehaviorState.Fishing)
            {
                if (!a.CaughtFish && a.StateTimer > a.StateDuration * 0.58)
                {
                    a.CaughtFish = true;
                    a.Say(DesklingStrings.Pick("Caught a giant fish! 🐟", "ਵੱਡੀ ਮੱਛੀ ਫਸ ਗਈ! 🐟", Settings.Language), 2.4);
                    Audio.PlayChirp(780);
                }
                if (a.StateTimer >= a.StateDuration) { a.CaughtFish = false; PlanNext(a); }
            }
            else if (a.State == BehaviorState.DiscoDancing)
            {
                if (a.ParticleCd <= 0)
                {
                    a.ParticleCd = 0.24;
                    SpawnParticle(_rng.NextDouble() < 0.5 ? ParticleKind.RainbowStar : ParticleKind.MusicNote, a.X + (_rng.NextDouble() - 0.5) * 44, a.Y - 34, (_rng.NextDouble() - 0.5) * 40, -35, 1.0, 9, _rng.Next(6));
                }
                if (a.StateTimer >= a.StateDuration) PlanNext(a);
            }
            else if (a.State == BehaviorState.SippingChai)
            {
                if (a.ParticleCd <= 0) { a.ParticleCd = 0.34; SpawnParticle(ParticleKind.Steam, a.X + (a.FacingRight ? 14 : -14), a.Y - 18, 0, -28, 1.1, 6); }
                if (a.StateTimer >= a.StateDuration) PlanNext(a);
            }
            else if (a.State == BehaviorState.Eating)
            {
                if (a.ParticleCd <= 0) { a.ParticleCd = 0.42; SpawnParticle(ParticleKind.Crumb, a.X + (a.FacingRight ? 12 : -12), a.Y - 14, (_rng.NextDouble() - 0.5) * 55, -30, 0.95, 4); }
                if (a.StateTimer >= a.StateDuration) PlanNext(a);
            }
            else if (a.State == BehaviorState.Sleeping)
            {
                if (a.ParticleCd <= 0) { a.ParticleCd = 1.05; SpawnParticle(ParticleKind.Zzz, a.X + 10, a.Y - 34, 8, -26, 1.6, 11); }
                if (a.StateTimer >= a.StateDuration) PlanNext(a);
            }
            else if (a.State == BehaviorState.Bathroom)
            {
                if (a.ParticleCd <= 0) { a.ParticleCd = 0.24; double d = a.FacingRight ? 1 : -1; SpawnParticle(ParticleKind.BathroomMist, a.X + d * 15, a.Y - 6, d * 30, 12, 0.8, 5); }
                if (a.StateTimer >= a.StateDuration) PlanNext(a);
            }
            else if (a.StateTimer >= a.StateDuration)
            {
                PlanNext(a);
            }
        }

        private void PlanNext(DesklingActor a)
        {
            var surf = Surfaces.FirstOrDefault(s => s.Id == a.CurrentSurfaceId);
            bool onBottom = surf == null || surf.Kind == SurfaceKind.Taskbar || surf.Kind == SurfaceKind.ScreenFloor;
            double r = _rng.NextDouble();
            var lang = Settings.Language;

            if (r < (onBottom ? 0.68 : 0.42) && JumpToRandomSurface(a)) return;

            double f = _rng.NextDouble();
            if (f < 0.12 && Settings.StoriesEnabled) { StartSwim(a); return; }
            if (f < 0.22 && Settings.StoriesEnabled) { StartPortalWarp(a); return; }
            if (f < 0.34) { a.State = BehaviorState.SippingChai; a.StateTimer = 0; a.StateDuration = 4.8; a.Say(DesklingStrings.Pick("Hot Masala Chai! ☕", "ਗਰਮਾ-ਗਰਮ ਚਾਹ! ☕", lang), 2.5); return; }
            if (f < 0.46) { a.State = BehaviorState.DiscoDancing; a.StateTimer = 0; a.StateDuration = 5.2; a.Say(DesklingStrings.Pick("Balle balle party! 🪩", "ਬੱਲੇ-ਬੱਲੇ ਡਿਸਕੋ! 🪩", lang), 2.6); return; }
            if (f < 0.58 && surf != null && surf.Kind != SurfaceKind.ScreenFloor) { a.CaughtFish = false; a.FishingDepth = 165; a.State = BehaviorState.Fishing; a.StateTimer = 0; a.StateDuration = 6.2; a.Say(DesklingStrings.Pick("Deep cast… waiting 🎣", "ਡੂੰਘਾ ਕੰਡਾ ਸੁੱਟਿਆ… 🎣", lang), 2.5); return; }
            if (f < 0.70) { a.State = BehaviorState.Eating; a.StateTimer = 0; a.StateDuration = 4.8; a.Say(DesklingStrings.Pick($"Nom {a.Meta.Snack} 🍽️", "ਰੋਟੀ-ਪਾਣੀ ਖਾਈਏ! 🍽️", lang), 2.4); return; }
            if (f < 0.78 && Settings.BathroomAnticsEnabled && surf != null && surf.Kind != SurfaceKind.ScreenFloor) { a.State = BehaviorState.Bathroom; a.StateTimer = 0; a.StateDuration = 3.8; a.Say(DesklingStrings.Pick("Don't look! 🫣", "ਉਧਰ ਨਾ ਦੇਖਿਓ! 🫣", lang), 2.4); return; }
            if (f < 0.86) { a.State = BehaviorState.Sleeping; a.StateTimer = 0; a.StateDuration = 5.0; a.Say(DesklingStrings.Pick("Cozy nap… 💤", "ਥੋੜ੍ਹੀ ਨੀਂਦ ਆ ਗਈ… 💤", lang), 2.2); return; }
            if (surf != null)
            {
                a.TargetX = surf.Left + 18 + _rng.NextDouble() * Math.Max(10, surf.Width - 36);
                a.State = BehaviorState.Walking; a.StateTimer = 0; a.StateDuration = 3.4;
            }
            else
            {
                a.State = BehaviorState.Idle; a.StateTimer = 0; a.StateDuration = 1.6;
            }
        }

        private bool JumpToRandomSurface(DesklingActor a)
        {
            var candidates = Surfaces.Where(s => s.Id != a.CurrentSurfaceId && s.Kind != SurfaceKind.ScreenFloor && s.Width >= 24).OrderBy(_ => _rng.Next()).ToList();
            foreach (var s in candidates)
            {
                double tx = s.Left + Math.Min(20, s.Width * 0.25) + _rng.NextDouble() * Math.Max(8, s.Width - 40);
                double dx = tx - a.X;
                double dyUp = a.Y - s.Top;
                if (dyUp > Math.Max(a.Meta.MaxJump * 2.0, 380)) continue;
                double apex = Math.Min(a.Y, s.Top) - Math.Clamp(Math.Abs(dx) * 0.14, 34, 105);
                double vy = -Math.Sqrt(2 * Gravity * Math.Max(24, a.Y - apex));
                double tTotal = Math.Abs(vy) / Gravity + Math.Sqrt(2 * Math.Max(14, s.Top - apex) / Gravity);
                double vx = dx / Math.Max(0.24, tTotal);
                if (Math.Abs(vx) > 580) continue;

                a.IgnoredSurfaceId = (s.Top > a.Y + 12) ? a.CurrentSurfaceId : null;
                a.CurrentSurfaceId = null;
                a.Vx = vx; a.Vy = vy; a.FacingRight = vx >= 0;
                a.State = BehaviorState.Jumping; a.StateTimer = 0; a.FallStartY = a.Y;
                a.PendingArrival = s.Kind switch
                {
                    SurfaceKind.TextLine when s.IsHangable => BehaviorState.HangingFromEdge,
                    SurfaceKind.Bar => BehaviorState.BarSliding,
                    SurfaceKind.IconOrLogo => BehaviorState.HuggingLogo,
                    SurfaceKind.UiBox => BehaviorState.ButtonBouncing,
                    _ => BehaviorState.Idle
                };
                a.SquashX = 0.80; a.SquashY = 1.24;
                a.Say(DesklingStrings.Pick($"Hop to {s.Label}!", $"{s.Label} 'ਤੇ ਚੜ੍ਹ ਚੱਲੇ!", Settings.Language), 1.8);
                Audio.PlayJump(a.Meta.BasePitchHz);
                return true;
            }
            return false;
        }
    }
}
