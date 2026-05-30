import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../models/card_model.dart';
import '../models/player.dart';
import 'card_widget.dart';

class HandWidget extends StatelessWidget {
  final Player player;
  final Set<CardModel> selected;
  final bool isCurrentPlayer;
  // Effect mode: 7渡し or 10捨て — face-down cards also become selectable
  final bool isEffectMode;
  // Cards that can be played this turn; null = no dimming (not player's turn)
  final Set<CardModel>? playableSet;
  // Show hand cards as card backs (for opponent display in 2-player mode)
  final bool showHandFaceDown;
  final void Function(CardModel)? onCardTap;

  const HandWidget({
    super.key,
    required this.player,
    required this.selected,
    required this.isCurrentPlayer,
    this.isEffectMode = false,
    this.playableSet,
    this.showHandFaceDown = false,
    this.onCardTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasTopRow = player.revealedTopCards.isNotEmpty ||
        player.faceDownCards.isNotEmpty;

    // AnimatedSize smooths height changes when cards are added/removed
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top row: revealed (face-up) + face-down slots ──
          if (hasTopRow) _buildTopRow(),
          if (hasTopRow) const SizedBox(height: 4),
          // ── Bottom row: hand cards ──
          if (player.handCards.isNotEmpty) _buildHandRow(),
        ],
      ),
    );
  }

  Widget _buildTopRow() {
    final revealed = player.revealedTopCards;
    final faceDown = player.faceDownCards;
    final totalSlots = revealed.length + faceDown.length;
    if (totalSlots == 0) return const SizedBox.shrink();

    // Positional slots: revealed first, then face-down.
    // Stable ValueKey preserves CardWidget State for the flip animation.
    final slotCards = <CardModel?>[
      ...revealed,
      ...List<CardModel?>.filled(faceDown.length, null),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(totalSlots, (i) {
          final c = slotCards[i]; // null if face-down slot

          // In effect mode, face-down slots expose the actual card for toggling
          final isFaceDownSlot = c == null;
          final faceDownActual = (isFaceDownSlot && isEffectMode)
              ? faceDown[i - revealed.length]
              : null;

          final isSelected = c != null
              ? selected.contains(c)
              : (faceDownActual != null && selected.contains(faceDownActual));

          final canTap =
              (isCurrentPlayer && c != null) || faceDownActual != null;

          // Dimming: only for revealed (face-up) cards during player's turn
          final isDimmed = playableSet != null && c != null && !playableSet!.contains(c);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: CardWidget(
              key: ValueKey('top_${player.id}_$i'),
              card: c,
              selected: isSelected,
              enabled: canTap,
              dimmed: isDimmed,
              onTap: c != null
                  ? () => onCardTap?.call(c)
                  : faceDownActual != null
                      ? () => onCardTap?.call(faceDownActual)
                      : null,
              scale: 0.9,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildHandRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: player.handCards.map((c) {
          if (showHandFaceDown) {
            // Opponent in 2-player mode: show as card back
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: CardWidget(card: null, enabled: false, scale: 0.9),
            );
          }
          final isSelected = selected.contains(c);
          final canTap = isCurrentPlayer || isEffectMode;
          final isDimmed = playableSet != null && !playableSet!.contains(c);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: CardWidget(
              card: c,
              selected: isSelected,
              enabled: canTap,
              dimmed: isDimmed,
              onTap: () => onCardTap?.call(c),
              scale: 0.9,
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Compact opponent widget — iPhone optimised
/// Layout (top → bottom):
///   1. Name + status row
///   2. Hand card backs (fan, always face-down from our view) — TOP
///   3. 伏せカード row (positional slots; revealed flip in-place) — BOTTOM
class OpponentHandWidget extends StatelessWidget {
  final Player player;
  final bool isCurrentTurn;
  final bool hasPassed;
  /// 0-based finish rank (0 = 大富豪).  null = still playing.  -1 = 反則上がり.
  final int? finishRank;

  const OpponentHandWidget({
    super.key,
    required this.player,
    required this.isCurrentTurn,
    this.hasPassed = false,
    this.finishRank,
  });

  // Chip dimensions for the 伏せカード positional row
  static const _chipH = 40.0;
  static const _chipScale = _chipH / 84.0; // ≈ 0.476

  // Small back chip for hand cards
  static const _backW = 18.0;
  static const _backH = 26.0;

  @override
  Widget build(BuildContext context) {
    Color borderColor = Colors.grey.shade600;
    Color bgColor = const Color(0xFF1C2830);
    if (isCurrentTurn) {
      borderColor = Colors.orange;
      bgColor = const Color(0xFF2A3540);
    } else if (hasPassed) {
      borderColor = Colors.grey.shade800;
      bgColor = const Color(0xFF181E24);
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      alignment: Alignment.topCenter,
      curve: Curves.easeOut,
      child: Container(
      constraints: const BoxConstraints(minWidth: 90, maxWidth: 200),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: isCurrentTurn ? 1.8 : 1),
        boxShadow: isCurrentTurn
            ? [BoxShadow(
                color: Colors.orange.withValues(alpha: 0.35), blurRadius: 8)]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Name + status ─────────────────────────────────────────────
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isCurrentTurn)
                const Padding(
                  padding: EdgeInsets.only(right: 3),
                  child: Icon(Icons.play_arrow,
                      color: Colors.orange, size: 12),
                ),
              Flexible(
                child: Text(
                  player.name,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isCurrentTurn ? Colors.orange : Colors.white70,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (hasPassed && !isCurrentTurn && finishRank == null) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade800,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text('パス',
                      style: TextStyle(
                          color: Colors.white38, fontSize: 8)),
                ),
              ],
            ],
          ),

          // ── Finished: show rank badge instead of cards ────────────────
          if (finishRank != null) ...[
            const SizedBox(height: 8),
            InGameRankBadge(rank: finishRank!),
            const SizedBox(height: 4),
          ] else ...[
            const SizedBox(height: 5),

            // ── 手札 (hand cards) — compact back chips, fanned, TOP ─────
            if (player.handCards.isNotEmpty)
              _handBackFan(player.handCards.length),

            if (player.handCards.isNotEmpty &&
                (player.faceDownCards.isNotEmpty ||
                 player.revealedTopCards.isNotEmpty))
              const SizedBox(height: 4),

            // ── 伏せカード row — positional chips, BOTTOM ─────────────────
            if (player.faceDownCards.isNotEmpty ||
                player.revealedTopCards.isNotEmpty)
              _topRowChips(),
          ],
        ],
      ),
    ),   // AnimatedSize
    );
  }

  // Hand card backs: small chips in a compact fan
  Widget _handBackFan(int count) {
    const shift = 8.0;
    const maxA  = 0.18; // ±0.18 rad (~10°)

    final angles = List.generate(count, (i) {
      if (count == 1) return 0.0;
      return -maxA + (2 * maxA / (count - 1)) * i;
    });

    final fanW = (_backW + (count - 1) * shift).clamp(_backW, 160.0);

    return SizedBox(
      width: fanW,
      height: _backH + 10,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomLeft,
        children: List.generate(count, (i) => Positioned(
          bottom: 0,
          left: i * shift,
          child: Transform.rotate(
            angle: angles[i],
            alignment: Alignment.bottomCenter,
            child: const _BackChip(w: _backW, h: _backH),
          ),
        )),
      ),
    );
  }

  // 伏せカード positional row: stable slot keys so the flip animation works in-place
  Widget _topRowChips() {
    final revealed = player.revealedTopCards;
    final faceDown = player.faceDownCards;
    final total    = revealed.length + faceDown.length;
    if (total == 0) return const SizedBox.shrink();

    final slotCards = <CardModel?>[
      ...revealed,
      ...List<CardModel?>.filled(faceDown.length, null),
    ];

    return Wrap(
      spacing: 2,
      runSpacing: 3,
      alignment: WrapAlignment.center,
      children: List.generate(total, (i) {
        final c = slotCards[i];
        return CardWidget(
          key: ValueKey('opp_top_${player.id}_$i'),
          card: c,
          compact: true,
          scale: _chipScale,
          enabled: false,
        );
      }),
    );
  }
}

// ─── Tiny back chip (hand cards in opponent view) ─────────────────────────────

class _BackChip extends StatelessWidget {
  final double w;
  final double h;
  const _BackChip({required this.w, required this.h});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: w, height: h,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF08080F), Color(0xFF12121E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
          width: 0.7,
        ),
      ),
      child: Center(
        child: Container(
          width: w * 0.45,
          height: h * 0.45,
          decoration: BoxDecoration(
            border: Border.all(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.30),
              width: 0.5,
            ),
            shape: BoxShape.rectangle,
          ),
        ),
      ),
    );
  }
}

// ─── In-game rank badge ───────────────────────────────────────────────────────

/// Displayed on opponent/player widgets when they finish.
/// [rank] is 0-based (0 = 大富豪).  Pass -1 for 反則上がり.
class InGameRankBadge extends StatelessWidget {
  final int rank;
  const InGameRankBadge({super.key, required this.rank});

  static const _titles = ['大富豪', '富豪', '平民', '貧民', '大貧民'];

  @override
  Widget build(BuildContext context) {
    if (rank == -1) {
      return _badge(
        title: '反則',
        colors: const [Color(0xFF1A0000), Color(0xFF3D0000)],
        border: const Color(0xFF8B0000),
        text: const Color(0xFFFF6B6B),
        glow: const Color(0xFF8B0000),
      );
    }
    final title = rank < _titles.length ? _titles[rank] : '${rank + 1}位';
    switch (rank) {
      case 0:
        return _badge(
          title: title,
          colors: const [Color(0xFF5A3E00), Color(0xFFD4AF37), Color(0xFF5A3E00)],
          border: AppTheme.gold,
          text: const Color(0xFF1A1200),
          glow: AppTheme.gold,
        );
      case 1:
        return _badge(
          title: title,
          colors: const [Color(0xFF3A3A3A), Color(0xFFC0C0C0), Color(0xFF3A3A3A)],
          border: const Color(0xFFC0C0C0),
          text: const Color(0xFF0A0A0A),
          glow: const Color(0xFFC0C0C0),
        );
      case 2:
        return _badge(
          title: title,
          colors: [const Color(0xFF1A1A2A), const Color(0xFF2A2A3A)],
          border: Colors.white24,
          text: Colors.white70,
          glow: Colors.transparent,
        );
      case 3:
        return _badge(
          title: title,
          colors: const [Color(0xFF3E1F00), Color(0xFFCD7F32), Color(0xFF3E1F00)],
          border: const Color(0xFFCD7F32),
          text: const Color(0xFF1A0A00),
          glow: const Color(0xFFCD7F32),
        );
      default:
        return _badge(
          title: title,
          colors: const [Color(0xFF1A0000), Color(0xFF3D0000)],
          border: const Color(0xFF8B0000),
          text: const Color(0xFFFF6B6B),
          glow: const Color(0xFF8B0000),
        );
    }
  }

  Widget _badge({
    required String title,
    required List<Color> colors,
    required Color border,
    required Color text,
    required Color glow,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.2),
        boxShadow: glow != Colors.transparent
            ? [BoxShadow(color: glow.withValues(alpha: 0.40), blurRadius: 8)]
            : null,
      ),
      child: Text(
        title,
        style: AppTheme.cinzel(
          fontSize: 12,
          color: text,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
