using System;
using System.Drawing;
using System.IO;
using System.Linq;
using FlaUI.Core.Capturing;
using Xunit;

[assembly: CollectionBehavior(DisableTestParallelization = true)]
[assembly: TestCaseOrderer("ExpenseItDemo.UiTests.Harness.ScenarioOrderer", "ExpenseItDemo.UiTests")]

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     The single UI collection: one desktop, one mouse and one keyboard focus, so everything runs serially.
    ///     Its fixture records one video of the whole run.
    /// </summary>
    [CollectionDefinition(Name)]
    public class UiCollection : ICollectionFixture<UiRun>
    {
        public const string Name = "ui";
    }

    /// <summary>
    ///     Records the primary screen into <c>full-run.mp4</c> for the whole run, with the current scenario and step
    ///     stamped on every frame. Without ffmpeg (<c>FFMPEG_PATH</c>, then <c>PATH</c>) the run goes on without video.
    /// </summary>
    public sealed class UiRun : IDisposable
    {
        public const string VideoFile = "full-run.mp4";

        private static VideoRecorder _recorder;

        /// <summary>Text stamped on the video: "capability / Scenario" and the current step.</summary>
        public static string Caption { get; set; } = "Starting";

        /// <summary>Scale for video frames: 1 up to 1920 physical pixels wide, smaller above that.</summary>
        private static double VideoScale => Math.Min(1.0, 1920.0 / Math.Max(1, GetSystemMetrics(0 /* SM_CXSCREEN */)));

        [System.Runtime.InteropServices.DllImport("user32.dll")]
        private static extern int GetSystemMetrics(int index);

        /// <summary>Time since the video started, or null when there is no video.</summary>
        public static TimeSpan? VideoTime => _recorder?.RecordTimeSpan;

        public UiRun()
        {
            var ffmpeg = FindFfmpeg();
            if (ffmpeg == null)
            {
                Warn("ffmpeg not found (FFMPEG_PATH, PATH): this run has no video.");
                Evidence.SetVideo(null);
                return;
            }

            try
            {
                Directory.CreateDirectory(Evidence.Directory);
                var settings = new VideoRecorderSettings
                {
                    ffmpegPath = ffmpeg,
                    TargetVideoPath = Path.Combine(Evidence.Directory, VideoFile),
                    FrameRate = 10,
                    VideoFormat = VideoFormat.x264,
                    VideoQuality = 26,
                    EncodeWithLowPriority = true,
                };
                _recorder = new VideoRecorder(settings, recorder =>
                {
                    // Physical pixels (see DpiAwareness), scaled down to at most 1920 wide to keep the file small.
                    var image = Capture.MainScreen(new CaptureSettings { OutputScale = VideoScale });
                    image.ApplyOverlays(new MouseOverlay(image), new CaptionOverlay(image, recorder.RecordTimeSpan));
                    return image;
                });
                Evidence.SetVideo(VideoFile);
            }
            catch (Exception ex)
            {
                _recorder = null;
                Warn($"ffmpeg at {ffmpeg} could not start ({ex.Message}): this run has no video.");
                Evidence.SetVideo(null);
            }
        }

        public void Dispose()
        {
            if (_recorder == null)
            {
                return;
            }

            try
            {
                Caption = "End of run";
                _recorder.Stop();
                _recorder.Dispose();
            }
            catch (Exception ex)
            {
                Warn($"ffmpeg failed while finishing the video ({ex.Message}).");
                Evidence.SetVideo(null);
            }
            finally
            {
                _recorder = null;
            }
        }

        /// <summary><c>FFMPEG_PATH</c> when it names an existing file, otherwise <c>ffmpeg.exe</c> on <c>PATH</c>.</summary>
        public static string FindFfmpeg()
        {
            var configured = Environment.GetEnvironmentVariable("FFMPEG_PATH");
            if (!string.IsNullOrWhiteSpace(configured))
            {
                // An explicit path that doesn't exist means "no video", not "search PATH instead".
                return File.Exists(configured) ? configured : null;
            }

            return (Environment.GetEnvironmentVariable("PATH") ?? string.Empty)
                .Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries)
                .Select(dir => Path.Combine(dir.Trim('"'), "ffmpeg.exe"))
                .FirstOrDefault(File.Exists);
        }

        private static void Warn(string message)
        {
            // Shows up in the test host's console output (dotnet test prints it) without failing the run.
            Console.WriteLine($"WARNING: {message}");
        }

        /// <summary>Draws the elapsed time and <see cref="Caption" /> in a band at the bottom of the frame.</summary>
        private sealed class CaptionOverlay : OverlayBase
        {
            private readonly TimeSpan _time;

            public CaptionOverlay(CaptureImage captureImage, TimeSpan time) : base(captureImage)
            {
                _time = time;
            }

            public override void Draw(Graphics g)
            {
                var text = $"{_time:hh\\:mm\\:ss}   {Caption}";
                using var font = new Font(FontFamily.GenericSansSerif, 14, FontStyle.Bold, GraphicsUnit.Pixel);
                var size = g.MeasureString(text, font);
                var height = (int)size.Height + 12;
                var bounds = CaptureImage.Bitmap.Size;
                using var band = new SolidBrush(Color.FromArgb(200, 0, 0, 0));
                g.FillRectangle(band, 0, bounds.Height - height, bounds.Width, height);
                g.DrawString(text, font, Brushes.White, 10, bounds.Height - height + 6);
            }
        }
    }
}
