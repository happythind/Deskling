using System;
using System.IO;
using System.Media;
using System.Threading.Tasks;

namespace DesklingWindows.Audio
{
    /// <summary>
    /// Zero-dependency procedural WAV synthesizer using System.Media.SoundPlayer.
    /// Generates soft, charming Deskling tones directly in memory.
    /// </summary>
    public sealed class SoundSynth
    {
        private long _lastPlayTicks;
        public bool Enabled { get; set; } = true;

        public void PlayTone(double durationSec, double f0, double f1, double amp = 0.22, double noiseMix = 0.0)
        {
            if (!Enabled) return;
            long now = Environment.TickCount64;
            if (now - _lastPlayTicks < 75) return;
            _lastPlayTicks = now;

            Task.Run(() =>
            {
                try
                {
                    byte[] wav = BuildWav(durationSec, f0, f1, amp, noiseMix);
                    using var ms = new MemoryStream(wav);
                    using var player = new SoundPlayer(ms);
                    player.PlaySync();
                }
                catch
                {
                    // Ignore audio device errors on headless machines
                }
            });
        }

        public void PlayJump(double pitch)     => PlayTone(0.13, pitch * 0.65, pitch * 1.45, 0.22);
        public void PlayLand(double pitch)     => PlayTone(0.07, pitch * 0.50, pitch * 0.24, 0.14, 0.15);
        public void PlayChirp(double pitch)    => PlayTone(0.14, pitch, pitch * 1.32, 0.18);
        public void PlayPopShot()              => PlayTone(0.08, 720, 1180, 0.18, 0.2);
        public void PlayParachutePop()         => PlayTone(0.14, 480, 120, 0.26, 0.72);
        public void PlayWrestlePow()           => PlayTone(0.11, 300, 140, 0.22, 0.55);
        public void PlaySplash()               => PlayTone(0.20, 520, 820, 0.16, 0.55);
        public void PlayPortal()               => PlayTone(0.22, 260, 960, 0.20, 0.22);

        private static byte[] BuildWav(double durationSec, double f0, double f1, double amp, double noiseMix)
        {
            const int sr = 22050;
            int samples = Math.Max(200, (int)(sr * durationSec));
            int dataBytes = samples * 2;
            using var ms = new MemoryStream(44 + dataBytes);
            using var bw = new BinaryWriter(ms);

            bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
            bw.Write(36 + dataBytes);
            bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVE"));
            bw.Write(System.Text.Encoding.ASCII.GetBytes("fmt "));
            bw.Write(16);
            bw.Write((short)1);
            bw.Write((short)1);
            bw.Write(sr);
            bw.Write(sr * 2);
            bw.Write((short)2);
            bw.Write((short)16);
            bw.Write(System.Text.Encoding.ASCII.GetBytes("data"));
            bw.Write(dataBytes);

            var rng = new Random((int)(f0 * 10));
            double phase = 0;
            for (int i = 0; i < samples; i++)
            {
                double u = (double)i / samples;
                double f = f0 + (f1 - f0) * u;
                phase += (2.0 * Math.PI * f) / sr;
                double env = Math.Sin(Math.PI * Math.Pow(u, 0.72));
                double s = Math.Sin(phase) * (1.0 - noiseMix) + (rng.NextDouble() * 2.0 - 1.0) * noiseMix;
                short pcm = (short)Math.Clamp(s * amp * env * 32000.0, -32767, 32767);
                bw.Write(pcm);
            }
            return ms.ToArray();
        }
    }
}
