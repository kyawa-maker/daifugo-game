import 'package:flutter/material.dart';
import '../models/game_state.dart';
import 'card_widget.dart';

class FieldWidget extends StatefulWidget {
  final GameState state;

  const FieldWidget({super.key, required this.state});

  @override
  State<FieldWidget> createState() => _FieldWidgetState();
}

class _FieldWidgetState extends State<FieldWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _entranceCtrl;
  late Animation<double> _entranceAnim;
  List<int> _prevFieldIds = [];

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      duration: const Duration(milliseconds: 320),
      vsync: this,
    );
    // Use easeOut (not easeOutBack) — no overshoot prevents clipping
    _entranceAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: Curves.easeOut,
    );
    _prevFieldIds = widget.state.fieldCards.map((c) => c.id).toList();
    if (_prevFieldIds.isNotEmpty) _entranceCtrl.value = 1.0;
  }

  @override
  void didUpdateWidget(FieldWidget old) {
    super.didUpdateWidget(old);
    final newIds = widget.state.fieldCards.map((c) => c.id).toList();
    if (newIds.isNotEmpty && newIds.toString() != _prevFieldIds.toString()) {
      _entranceCtrl.forward(from: 0.0);
    }
    _prevFieldIds = newIds;
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      // height is fully determined by the parent SizedBox in game_screen
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1A0A), Color(0xFF0E2010), Color(0xFF0A1A0A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.22),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: _statusRow(),
          ),
          const SizedBox(height: 6),
          // Card area fills remaining height via Expanded
          Expanded(child: _fieldCards()),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _statusRow() {
    final badges = <Widget>[];
    if (widget.state.revolution) {
      badges.add(_badge('革命中', Colors.red));
    }
    if (widget.state.jBackActive) {
      badges.add(_badge('Jバック', Colors.purple));
    }
    if (widget.state.suitLock != null) {
      final suit = ['♦', '♥', '♣', '♠'][widget.state.suitLock!.index];
      badges.add(_badge('$suit縛り', Colors.orange));
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.table_restaurant, color: Color(0xFFD4AF37), size: 14),
        const SizedBox(width: 4),
        const Text('場', style: TextStyle(
            color: Color(0xFFD4AF37), fontSize: 12, letterSpacing: 1)),
        if (badges.isNotEmpty) const SizedBox(width: 6),
        ...badges,
      ],
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text,
          style: const TextStyle(color: Colors.white, fontSize: 10)),
    );
  }

  Widget _fieldCards() {
    if (widget.state.fieldIsEmpty) {
      return const Center(
        child: Text('— 場は空 —',
            style: TextStyle(
                color: Color(0xFFD4AF37), fontSize: 13, letterSpacing: 2)),
      );
    }

    final count = widget.state.fieldCards.length;

    return LayoutBuilder(builder: (ctx, constraints) {
      final availW = constraints.maxWidth > 0
          ? constraints.maxWidth
          : MediaQuery.of(ctx).size.width - 40;
      final availH = constraints.maxHeight > 0
          ? constraints.maxHeight
          : 120.0;

      const spacing = 8.0;
      const maxScale = 1.8;
      const minScale = 0.85;

      // Scale to fit width: all cards side-by-side within availW
      final fitByW = (availW - (count - 1) * spacing) / (count * 60.0);
      // Scale to fit height: card height ≤ available height
      final fitByH = availH / 84.0;
      final scale = fitByW.clamp(minScale, maxScale).clamp(minScale, fitByH);

      return AnimatedBuilder(
        animation: _entranceAnim,
        builder: (_, child) {
          final t = _entranceAnim.value; // 0→1, no overshoot with easeOut
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - t)),
              child: child,
            ),
          );
        },
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: widget.state.fieldCards
                .map((c) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: CardWidget(card: c, scale: scale),
                    ))
                .toList(),
          ),
        ),
      );
    });
  }
}
