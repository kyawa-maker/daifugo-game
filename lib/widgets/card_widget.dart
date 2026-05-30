import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/card_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CardWidget  —  single playing card with 3-D flip animation
// ─────────────────────────────────────────────────────────────────────────────

class CardWidget extends StatefulWidget {
  final CardModel? card; // null = face-down (shows back)
  final bool selected;
  final bool enabled;
  final bool dimmed;    // unplayable this turn
  final bool compact;   // simplified opponent chip mode (fixed font, no corners)
  final VoidCallback? onTap;
  final double scale;

  const CardWidget({
    super.key,
    this.card,
    this.selected = false,
    this.enabled  = true,
    this.dimmed   = false,
    this.compact  = false,
    this.onTap,
    this.scale    = 1.0,
  });

  @override
  State<CardWidget> createState() => _CardWidgetState();
}

class _CardWidgetState extends State<CardWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipCtrl;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
      value: widget.card != null ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(CardWidget old) {
    super.didUpdateWidget(old);
    if (old.card == null && widget.card != null) {
      _flipCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = 60.0 * widget.scale;
    final h = 84.0 * widget.scale;

    return GestureDetector(
      onTap: widget.enabled ? widget.onTap : null,
      child: AnimatedOpacity(
        opacity: widget.dimmed ? 0.38 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: AnimatedSlide(
          offset: Offset(0, widget.selected ? -0.20 : 0.0),
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: AnimatedScale(
            scale: widget.selected ? 1.09 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: AnimatedBuilder(
              animation: _flipCtrl,
              builder: (_, __) {
                final t = _flipCtrl.value;
                final isBack = t < 0.5;
                final angle = isBack ? t * pi : (t - 1.0) * pi;
                return Transform(
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(angle),
                  alignment: Alignment.center,
                  child: isBack
                    ? _buildBack(w, h)
                    : widget.compact
                        ? _buildCompactFront(w, h)
                        : _buildFront(w, h),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ── Back face ─────────────────────────────────────────────────────────────

  Widget _buildBack(double w, double h) {
    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        color: const Color(0xFF08080F),
        borderRadius: BorderRadius.circular(8 * widget.scale),
        border: Border.all(
          color: widget.selected
              ? const Color(0xFFD4AF37)
              : const Color(0xFFD4AF37).withValues(alpha: 0.55),
          width: widget.selected ? 2.5 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.selected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.50)
                : Colors.black54,
            blurRadius: widget.selected ? 12 : 5,
            offset: const Offset(1, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7 * widget.scale),
        child: CustomPaint(
          painter: _CardBackPainter(scale: widget.scale),
          size: Size(w, h),
        ),
      ),
    );
  }

  // ── Compact front  ── fixed-font chip for opponent display ────────────────

  Widget _buildCompactFront(double w, double h) {
    final card = widget.card;
    if (card == null) return _buildBack(w, h);

    // Joker chip
    if (card.isJoker) {
      return Container(
        width: w, height: h,
        decoration: BoxDecoration(
          color: const Color(0xFF0A0A18),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFFD4AF37), width: 1.0),
          boxShadow: widget.selected
              ? [BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
                  blurRadius: 6)]
              : null,
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('J', style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.bold,
                color: Color(0xFFD4AF37), height: 1.0)),
            Text('★', style: TextStyle(
                fontSize: 9, color: Color(0xFFD4AF37), height: 1.0)),
          ],
        ),
      );
    }

    final isSpade3 = card.isSpadeThree;
    final Color tc = isSpade3
        ? const Color(0xFFD4AF37)
        : card.isRed
            ? const Color(0xFF8B1A1A)
            : const Color(0xFF141420);

    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F0DC),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: widget.selected
              ? const Color(0xFFD4AF37)
              : isSpade3
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.6)
                  : Colors.grey.shade300,
          width: widget.selected ? 1.8 : 0.8,
        ),
        boxShadow: widget.selected
            ? [BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
                blurRadius: 6)]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Fixed font sizes — readable at any chip scale
          Text(
            card.displayName,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: tc,
                height: 1.0),
          ),
          Text(
            card.suitSymbol,
            style: TextStyle(fontSize: 10, color: tc, height: 1.0),
          ),
        ],
      ),
    );
  }

  // ── Front face  ── Stack layout avoids overflow at any scale ─────────────

  Widget _buildFront(double w, double h) {
    final card = widget.card;
    if (card == null) return _buildBack(w, h);
    if (card.isJoker)  return _buildJoker(w, h);

    final isSpade3 = card.isSpadeThree;
    final Color tc = isSpade3
        ? const Color(0xFFD4AF37)
        : card.isRed
            ? const Color(0xFF8B1A1A)
            : const Color(0xFF141420);

    final String suit = card.suitSymbol;
    final String rank = card.displayName;
    final double p  = 4.0 * widget.scale;   // corner padding
    final double rF = 13.0 * widget.scale;  // rank font
    final double sF = 10.0 * widget.scale;  // suit font
    final double cF = 24.0 * widget.scale;  // centre suit font

    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F0DC),
        borderRadius: BorderRadius.circular(8 * widget.scale),
        border: Border.all(
          color: widget.selected
              ? const Color(0xFFD4AF37)
              : Colors.grey.shade300,
          width: widget.selected ? 2.5 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.selected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.50)
                : Colors.black38,
            blurRadius: widget.selected ? 12 : 4,
            offset: const Offset(1, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7 * widget.scale),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Parchment vignette
            Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.25,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.10),
                  ],
                  stops: const [0.55, 1.0],
                ),
              ),
            ),
            // Inner fine border
            Positioned(
              top: p, left: p, right: p, bottom: p,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3 * widget.scale),
                  border: Border.all(
                    color: const Color(0xFFD4AF37)
                        .withValues(alpha: isSpade3 ? 0.55 : 0.28),
                    width: 0.7,
                  ),
                ),
              ),
            ),
            // Top-left: rank + suit
            Positioned(
              top: p, left: p,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(rank,
                      style: TextStyle(
                          fontSize: rF, fontWeight: FontWeight.bold,
                          color: tc, height: 1.0)),
                  Text(suit,
                      style: TextStyle(
                          fontSize: sF, color: tc, height: 1.0)),
                ],
              ),
            ),
            // Centre suit symbol
            Center(
              child: Text(suit,
                  style: TextStyle(fontSize: cF, color: tc)),
            ),
            // Bottom-right: rank + suit (rotated 180°) — Positioned avoids overflow
            Positioned(
              bottom: p, right: p,
              child: RotatedBox(
                quarterTurns: 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(rank,
                        style: TextStyle(
                            fontSize: rF, fontWeight: FontWeight.bold,
                            color: tc, height: 1.0)),
                    Text(suit,
                        style: TextStyle(
                            fontSize: sF, color: tc, height: 1.0)),
                  ],
                ),
              ),
            ),
            // ♠3 gold shimmer strip at bottom
            if (isSpade3)
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: Container(
                  height: 5 * widget.scale,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(7 * widget.scale)),
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        const Color(0xFFD4AF37).withValues(alpha: 0.75),
                        Colors.transparent,
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Joker face ────────────────────────────────────────────────────────────

  Widget _buildJoker(double w, double h) {
    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A0A18), Color(0xFF181830)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(8 * widget.scale),
        border: Border.all(
          color: widget.selected
              ? const Color(0xFFD4AF37)
              : const Color(0xFFD4AF37).withValues(alpha: 0.65),
          width: widget.selected ? 2.5 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.selected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.55)
                : Colors.black54,
            blurRadius: widget.selected ? 12 : 6,
            offset: const Offset(1, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7 * widget.scale),
        child: Stack(
          children: [
            // Inner gold border
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(4 * widget.scale),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3 * widget.scale),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                      width: 0.7,
                    ),
                  ),
                ),
              ),
            ),
            // Content
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'JOKER',
                    style: GoogleFonts.cinzel(
                      fontSize: 7 * widget.scale,
                      color: const Color(0xFFD4AF37),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                  SizedBox(height: 3 * widget.scale),
                  Text(
                    '♦',
                    style: TextStyle(
                      fontSize: 26 * widget.scale,
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.9),
                    ),
                  ),
                  SizedBox(height: 2 * widget.scale),
                  Text(
                    '★',
                    style: TextStyle(
                      fontSize: 10 * widget.scale,
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
                    ),
                  ),
                  SizedBox(height: 3 * widget.scale),
                  Text(
                    'JOKER',
                    style: GoogleFonts.cinzel(
                      fontSize: 7 * widget.scale,
                      color: const Color(0xFFD4AF37),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Card back painter  —  gold diamond grid on dark ground
// ─────────────────────────────────────────────────────────────────────────────

class _CardBackPainter extends CustomPainter {
  final double scale;
  const _CardBackPainter({required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    // Grid lines
    final gridPaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.11)
      ..strokeWidth = 0.5;

    final sx = size.width / 5;
    final sy = size.height / 8;

    for (double x = sx; x < size.width; x += sx) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = sy; y < size.height; y += sy) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Diamonds at grid intersections
    final diamondPaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    for (double x = sx; x < size.width; x += sx) {
      for (double y = sy; y < size.height; y += sy) {
        final r = sx * 0.30;
        final path = Path()
          ..moveTo(x, y - r)
          ..lineTo(x + r, y)
          ..lineTo(x, y + r)
          ..lineTo(x - r, y)
          ..close();
        canvas.drawPath(path, diamondPaint);
      }
    }

    // Inset rectangular frame
    final framePaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final fi = size.width * 0.09;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(fi, fi, size.width - fi, size.height - fi),
        Radius.circular(4 * scale),
      ),
      framePaint,
    );

    // Centre large diamond
    final cx = size.width / 2;
    final cy = size.height / 2;
    final cdx = size.width * 0.27;
    final cdy = size.height * 0.17;

    final bigPaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    canvas.drawPath(
      Path()
        ..moveTo(cx, cy - cdy)
        ..lineTo(cx + cdx, cy)
        ..lineTo(cx, cy + cdy)
        ..lineTo(cx - cdx, cy)
        ..close(),
      bigPaint,
    );

    // Centre small diamond
    bigPaint.color = const Color(0xFFD4AF37).withValues(alpha: 0.30);
    canvas.drawPath(
      Path()
        ..moveTo(cx, cy - cdy * 0.48)
        ..lineTo(cx + cdx * 0.48, cy)
        ..lineTo(cx, cy + cdy * 0.48)
        ..lineTo(cx - cdx * 0.48, cy)
        ..close(),
      bigPaint,
    );

    // Centre dot
    canvas.drawCircle(
      Offset(cx, cy),
      2.2 * scale,
      Paint()..color = const Color(0xFFD4AF37).withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(_CardBackPainter old) => old.scale != scale;
}
