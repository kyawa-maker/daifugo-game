import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Shared corner decoration painter ────────────────────────────────────────
class AppCornerPainter extends CustomPainter {
  final double margin;
  final double armLength;
  final double opacity;
  const AppCornerPainter({
    this.margin   = 20.0,
    this.armLength = 40.0,
    this.opacity  = 0.55,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.gold.withValues(alpha: opacity)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()
      ..color = AppTheme.gold.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;

    final m = margin;
    final l = armLength;

    final corners = [
      (Offset(m, m), 1.0, 1.0),
      (Offset(size.width - m, m), -1.0, 1.0),
      (Offset(m, size.height - m), 1.0, -1.0),
      (Offset(size.width - m, size.height - m), -1.0, -1.0),
    ];

    for (final (pos, dx, dy) in corners) {
      canvas.drawLine(pos, pos + Offset(dx * l, 0), paint);
      canvas.drawLine(pos, pos + Offset(0, dy * l), paint);
      canvas.drawCircle(pos, 2.8, dotPaint);
      canvas.drawCircle(pos + Offset(dx * l, 0), 1.8, dotPaint);
      canvas.drawCircle(pos + Offset(0, dy * l), 1.8, dotPaint);
      paint.strokeWidth = 1.1;
      final mid = l * 0.48;
      canvas.drawLine(pos + Offset(dx * mid, 0),
          pos + Offset(dx * mid, dy * 9), paint);
      canvas.drawLine(pos + Offset(0, dy * mid),
          pos + Offset(dx * 9, dy * mid), paint);
      paint.strokeWidth = 1.8;
    }
  }

  @override
  bool shouldRepaint(AppCornerPainter old) =>
      old.margin != margin || old.armLength != armLength || old.opacity != opacity;
}

class AppTheme {
  // ── Core palette ──────────────────────────────────────────────────────────
  static const Color gold       = Color(0xFFD4AF37);
  static const Color goldLight  = Color(0xFFFFE97F);
  static const Color goldDim    = Color(0xFF8C7020);
  static const Color bgDeep     = Color(0xFF08080F); // near-black night
  static const Color bgMid      = Color(0xFF0F0F1C);
  static const Color bgTable    = Color(0xFF0C1A0C); // dark felt
  static const Color cardIvory  = Color(0xFFF8F0DC); // parchment
  static const Color wineRed    = Color(0xFF8B1A1A);
  static const Color navyBlack  = Color(0xFF141420);

  // ── Rank colours ──────────────────────────────────────────────────────────
  static const Color rankGoldBg   = Color(0xFF2A2000);
  static const Color rankSilverBg = Color(0xFF1A1A1A);
  static const Color rankBronzeBg = Color(0xFF1E0F00);
  static const Color rankPlainBg  = Color(0xFF1A1A2A);
  static const Color rankLastBg   = Color(0xFF1A0000);

  // ── Gold linear gradient ──────────────────────────────────────────────────
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFBFA030), Color(0xFFFFE97F), Color(0xFFBFA030)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Cinzel text helper ────────────────────────────────────────────────────
  static TextStyle cinzel({
    double fontSize = 16,
    Color color = Colors.white,
    FontWeight fontWeight = FontWeight.normal,
    double letterSpacing = 0.5,
  }) =>
      GoogleFonts.cinzel(
        fontSize: fontSize,
        color: color,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
      );
}
