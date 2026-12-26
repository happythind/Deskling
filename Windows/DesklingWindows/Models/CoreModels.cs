using System;
using System.Collections.Generic;

namespace DesklingWindows.Models
{
    public enum CharacterSpecies
    {
        Bloop,
        Pebble,
        Mochi,
        Pip,
        Nibbles,
        Koko,
        Zuzu,
        Boba,
        Tiko
    }

    public enum AppLanguage
    {
        English,
        Punjabi
    }

    public enum RenderDimension
    {
        TwoD,
        ThreeD
    }

    public enum SurfaceKind
    {
        ScreenFloor,
        Taskbar,
        WindowTop,
        UiBox,
        Bar,
        IconOrLogo,
        TextLine
    }

    public enum BehaviorState
    {
        Idle,
        Walking,
        BellySliding,
        BarSliding,
        Jumping,
        Falling,
        Parachuting,
        Plummeting,
        Sitting,
        Eating,
        SippingChai,
        DiscoDancing,
        DetectiveInspect,
        PaintingArt,
        Pushups,
        Fishing,
        Bathroom,
        Sleeping,
        Tripped,
        Dragged,
        HappyPet,
        Waving,
        HangingFromEdge,
        ButtonBouncing,
        HuggingLogo,
        SwimmingAcross,
        PortalDive,
        ShootingParachute,
        Wrestling,
        LiftingBuddy,
        BodySlammed,
        Conversing
    }

    public enum MiniStoryKind
    {
        ParachutePopRevenge,
        CuteWrestling,
        AquariumSwim,
        PortalWarp,
        BuddyConversation
    }

    public enum ParticleKind
    {
        Crumb, Heart, Zzz, Sparkle, Sweat, MusicNote, BathroomMist, DustPuff,
        Steam, RainbowStar, PaintDot, DizzyStar, FishSplash,
        PopPellet, ParachuteScrap, Bubble, PortalRing, PowBurst
    }

    public sealed record SpeciesMeta(
        CharacterSpecies Id,
        string Name,
        string Emoji,
        string SubtitleEn,
        string SubtitlePa,
        string Snack,
        double WalkSpeed,
        double MaxJump,
        bool NaturalGlider,
        bool CanSlide,
        double BasePitchHz
    );

    public static class SpeciesCatalog
    {
        public static readonly IReadOnlyList<SpeciesMeta> All = new[]
        {
            new SpeciesMeta(CharacterSpecies.Bloop,   "Bloop",   "✨", "Original Mochi-Sprite", "ਚਮਕਦਾ ਮੋਚੀ-ਦੋਸਤ",    "Roti & Chai",     78, 210, false, true,  520),
            new SpeciesMeta(CharacterSpecies.Pebble,  "Pebble",  "🐧", "Belly-Slide Penguin",   "ਫਿਸਲਣ ਵਾਲਾ ਪੈਂਗਵਿਨ", "Tiny Fish",       66, 165, false, true,  430),
            new SpeciesMeta(CharacterSpecies.Mochi,   "Mochi",   "🐱", "Ledge-Climbing Cat",    "ਸ਼ਰਾਰਤੀ ਬਿੱਲੀ",       "Fish Biscuit",    88, 235, false, false, 600),
            new SpeciesMeta(CharacterSpecies.Pip,     "Pip",     "🐦", "Flutter Songbird",      "ਉੱਡਦੀ ਚਿੜੀ",         "Berry Seeds",     78, 290, true,  false, 880),
            new SpeciesMeta(CharacterSpecies.Nibbles, "Nibbles", "🐭", "Speedy Cheese Mouse",   "ਤੇਜ਼ ਚੂਹਾ",           "Cheese Bite",    104, 185, false, false, 760),
            new SpeciesMeta(CharacterSpecies.Koko,    "Koko",    "🦊", "Ninja Red Panda",       "ਨਿੰਜਾ ਰੈੱਡ ਪਾਂਡਾ",   "Bamboo Dumpling", 98, 260, false, true,  650),
            new SpeciesMeta(CharacterSpecies.Zuzu,    "Zuzu",    "🐉", "Spark Baby Dragon",     "ਨਿੱਕਾ ਬੇਬੀ ਡ੍ਰੈਗਨ",  "Spicy Samosa",    82, 280, true,  false, 470),
            new SpeciesMeta(CharacterSpecies.Boba,    "Boba",    "🐸", "Mega-Hop Froggy",       "ਉੱਚੀ ਛਾਲ ਡੱਡੂ",      "Honey Berry",     86, 305, false, false, 390),
            new SpeciesMeta(CharacterSpecies.Tiko,    "Tiko",    "🤖", "Retro Mini-Bot",        "ਕਿਊਟ ਮਿੰਨੀ-ਰੋਬੋਟ",    "Battery Cookie",  80, 220, false, false, 700),
        };

        public static SpeciesMeta Get(CharacterSpecies s)
        {
            foreach (var item in All)
                if (item.Id == s) return item;
            return All[0];
        }
    }

    public sealed class Surface
    {
        public string Id { get; init; } = "";
        public SurfaceKind Kind { get; init; }
        public double X { get; init; }
        public double Y { get; init; }      // Top edge (WPF screen space: +Y DOWN)
        public double Width { get; init; }
        public double Height { get; init; }
        public string Label { get; init; } = "";

        public double Left => X;
        public double Right => X + Width;
        public double Top => Y;
        public double Bottom => Y + Height;
        public double MidX => X + Width * 0.5;
        public bool IsHangable => (Kind == SurfaceKind.TextLine || Kind == SurfaceKind.Bar || Kind == SurfaceKind.WindowTop) && Width >= 36;
    }

    public sealed class Particle
    {
        public ParticleKind Kind;
        public double X, Y, Vx, Vy, Age, Lifetime, Size;
        public int ColorIndex;
        public double Progress => Math.Clamp(Age / Math.Max(0.001, Lifetime), 0, 1);
        public bool Expired => Age >= Lifetime;
    }

    public sealed class ActivePortal
    {
        public double X, Y, Age, Lifetime = 1.5;
        public bool IsExit;
        public bool Expired => Age >= Lifetime;
    }

    public sealed class DesklingSettings
    {
        public List<CharacterSpecies> ActiveRoster { get; set; } = new() { CharacterSpecies.Bloop, CharacterSpecies.Mochi };
        public double CharacterSize { get; set; } = 54;
        public bool SoundEnabled { get; set; } = true;
        public AppLanguage Language { get; set; } = AppLanguage.English;
        public RenderDimension RenderDimension { get; set; } = RenderDimension.TwoD;
        public bool StoriesEnabled { get; set; } = true;
        public bool ShowThoughtBubbles { get; set; } = true;
        public bool ShowSensedBoxesDebug { get; set; } = false;
        public bool BathroomAnticsEnabled { get; set; } = true;
        public bool IsPaused { get; set; } = false;
    }

    public static class DesklingStrings
    {
        private static readonly Random Rng = new();

        public static string Pick(string en, string pa, AppLanguage lang) => lang == AppLanguage.Punjabi ? pa : en;

        public static (string First, string Reply) RandomConversation(AppLanguage lang)
        {
            if (lang == AppLanguage.Punjabi)
            {
                var pairs = new[]
                {
                    ("ਕੀ ਹਾਲ ਆ ਯਾਰ? 👋", "ਪੂਰਾ ਘੈਂਟ! ਤੂੰ ਸੁਣਾ? ✨"),
                    ("ਚਾਹ ਪੀਣੀ ਆ? ☕", "ਹਾਂਜੀ, ਗਰਮਾ-ਗਰਮ! 😋"),
                    ("ਉੱਪਰ ਵਾਲੇ ਬਾਕਸ ਦੀ ਰੇਸ?", "ਚੱਲ ਲੱਗ ਗਈ ਸ਼ਰਤ! 🏃"),
                    ("ਕੰਮ ਵਧੀਆ ਚੱਲ ਰਿਹਾ?", "ਆਪਾਂ ਤਾਂ ਮੌਜਾਂ ਕਰਦੇ! 😂"),
                };
                return pairs[Rng.Next(pairs.Length)];
            }
            else
            {
                var pairs = new[]
                {
                    ("Hey! What's up? 👋", "Just surfing bars! 🛹"),
                    ("Wanna grab chai? ☕", "Always! Lead the way! ✨"),
                    ("Race you to the top!", "Bet! You're on! 🏃"),
                    ("Working hard?", "Hardly working! 😂"),
                };
                return pairs[Rng.Next(pairs.Length)];
            }
        }
    }
}
