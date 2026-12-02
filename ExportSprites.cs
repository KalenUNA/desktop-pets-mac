using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

namespace DeskTrio {
    // Compile with the Windows sources so every pose uses the production painter and foot solver.
    sealed partial class Pet {
        public void AdvanceSprite(double angle) {
            const double dt = 1.0 / 60;
            speed = 80;
            Pos += new V(Math.Cos(angle), K * Math.Sin(angle)) * (speed * dt);
            Step(dt, true);
        }
    }
    static class ExportSprites {
        const int Width = 96, Height = 72;
        static void DrawFrame(Bitmap sheet, Painter painter, Pet pet, int column, int row) {
            using (var tile = new Bitmap(Width, Height))
            using (var g = Graphics.FromImage(tile))
            using (var atlas = Graphics.FromImage(sheet)) {
                g.TranslateTransform(48 - (float)Math.Round(pet.Pos.X), 48 - (float)Math.Round(pet.Pos.Y));
                painter.DrawResident(g, pet, new Size(1600, 1000));
                atlas.DrawImageUnscaled(tile, Width * column, Height * row);
            }
        }
        static void Main(string[] args) {
            Directory.CreateDirectory(args[0]);
            using (var painter = new Painter()) {
                foreach (PetKind kind in Enum.GetValues(typeof(PetKind))) {
                    using (var sheet = new Bitmap(Width * 16, Height * 13)) {
                        for (int dir = 0; dir < 16; dir++) {
                            double yaw = Math.PI * dir / 8;
                            var p = new Pet(kind, new V(300, 300), 1);
                            p.Body = p.Head = yaw;
                            foreach (var foot in p.Feet) {
                                foot.Pos = p.Attach(foot.Offset.X, foot.Offset.Y, 0);
                                foot.Yaw = yaw;
                            }
                            DrawFrame(sheet, painter, p, dir, 0);
                            p.Head = yaw - Math.PI / 3; DrawFrame(sheet, painter, p, dir, 1);
                            p.Head = yaw + Math.PI / 3; DrawFrame(sheet, painter, p, dir, 2);
                            p.Head = yaw;
                            for (int i = 0; i < 40; i++) p.AdvanceSprite(yaw);
                            for (int frame = 0; frame < 8; frame++) {
                                DrawFrame(sheet, painter, p, dir, 3 + frame);
                                for (int i = 0; i < 3; i++) p.AdvanceSprite(yaw);
                            }
                            p.Act = HabitatAct.Doze; p.Phase = Phase.AtTarget;
                            p.Time = 2; DrawFrame(sheet, painter, p, dir, 11);
                            p.Time = 2.47; DrawFrame(sheet, painter, p, dir, 12);
                        }
                        sheet.Save(Path.Combine(args[0], kind + ".png"), ImageFormat.Png);
                    }
                }
            }
        }
    }
}
