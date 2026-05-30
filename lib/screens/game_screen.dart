import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../engine/game_provider.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../widgets/hand_widget.dart';
import '../widgets/field_widget.dart';

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1a3a1a),
      body: SafeArea(
        child: Consumer<GameProvider>(
          builder: (context, gp, _) {
            final state = gp.state;

            if (state.phase == GamePhase.finished) {
              // Record result on first frame so chart data is ready
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => gp.recordResult());
              return _ResultScreen(state: state, gp: gp);
            }

            // ── Responsive layout dimensions ──────────────────────────
            final mq = MediaQuery.of(context);
            final sw = mq.size.width;
            final sh = mq.size.height;
            final isSmall = sh < 700 || sw < 370;
            final isTall  = sh > 800;

            // Fixed section heights
            final oppH   = isSmall ? 100.0 : (isTall ? 130.0 : 115.0);
            final fieldH = isSmall ? 155.0 : (isTall ? 210.0 : 180.0);
            const logH   = 42.0;
            const divH   = 1.0;

            return Stack(
              children: [
                Column(
                  children: [
                    // ── Opponents — fixed height, no layout shift ──────
                    SizedBox(
                      height: oppH,
                      child: _OpponentsArea(gp: gp),
                    ),
                    // ── Field — fixed height, LayoutBuilder inside ─────
                    SizedBox(
                      height: fieldH,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                        child: FieldWidget(state: state),
                      ),
                    ),
                    // ── Log ───────────────────────────────────────────
                    SizedBox(
                      height: logH,
                      child: _LogArea(log: state.log),
                    ),
                    const Divider(color: Colors.white12, height: divH),
                    // ── Human hand — Expanded, stable at bottom ───────
                    Expanded(child: _HumanArea(gp: gp)),
                    // ── Action buttons — always visible ───────────────
                    _ActionBar(gp: gp),
                  ],
                ),
                // Hamburger menu — top-left
                Positioned(
                  top: 8, left: 8,
                  child: _HamburgerBtn(gp: gp),
                ),
                // Card reveal notification (offset right to not cover hamburger)
                Positioned(
                  top: 8, left: 60, right: 12,
                  child: _CardRevealNotification(state: state),
                ),
                // Special effect banner overlay
                Positioned.fill(
                  child: Align(
                    alignment: const Alignment(0, -0.25),
                    child: IgnorePointer(
                      child: _EffectBanner(log: state.log),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── Card reveal notification ─────────────────────────────────────────────────

class _CardRevealNotification extends StatelessWidget {
  final GameState state;
  const _CardRevealNotification({required this.state});

  @override
  Widget build(BuildContext context) {
    // 7渡し: show only when human is the recipient
    if (state.sevenPassReceivedCards != null &&
        state.sevenPassToPlayerId == GameProvider.humanIndex) {
      return _buildBanner(
        '${state.sevenPassFromName}から${state.sevenPassReceivedCards!.length}枚受け取った！',
        state.sevenPassReceivedCards!,
        Colors.blue.shade800,
      );
    }
    // 10捨て: show for all discards
    if (state.tenDiscardCards != null && state.tenDiscardCards!.isNotEmpty) {
      return _buildBanner(
        '${state.tenDiscardByName}が${state.tenDiscardCards!.length}枚捨てた！',
        state.tenDiscardCards!,
        Colors.orange.shade800,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildBanner(String text, List<CardModel> cards, Color color) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.5),
              blurRadius: 12,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: cards.map((c) => _MiniCard(card: c)).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final CardModel card;
  const _MiniCard({required this.card});

  @override
  Widget build(BuildContext context) {
    final isRed = !card.isJoker &&
        (card.suit == Suit.heart || card.suit == Suit.diamond);
    final textColor = card.isJoker
        ? Colors.purple.shade700
        : isRed
            ? Colors.red.shade700
            : Colors.black87;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        _label(),
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _label() {
    if (card.isJoker) return 'JK';
    const suits = ['♦', '♥', '♣', '♠'];
    const vals = ['3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A', '2'];
    return '${suits[card.suit!.index]}${vals[card.value.index]}';
  }
}

// ─── Opponents area ───────────────────────────────────────────────────────────

class _OpponentsArea extends StatelessWidget {
  final GameProvider gp;
  const _OpponentsArea({required this.gp});

  @override
  Widget build(BuildContext context) {
    final state = gp.state;
    final opponents = state.players
        .where((p) => p.id != GameProvider.humanIndex)
        .toList();

    // 2-player: one opponent — centred
    if (opponents.length == 1) {
      final opp = opponents.first;
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Center(
          child: OpponentHandWidget(
            player: opp,
            isCurrentTurn: state.currentPlayerIndex == opp.id,
            hasPassed: state.passedThisRound.contains(opp.id),
            finishRank: _playerFinishRank(opp.id, state),
          ),
        ),
      );
    }

    // 3/4-player: compact widgets in a row
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: opponents.map((p) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: OpponentHandWidget(
              player: p,
              isCurrentTurn: state.currentPlayerIndex == p.id,
              hasPassed: state.passedThisRound.contains(p.id),
              finishRank: _playerFinishRank(p.id, state),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Returns 0-based finish rank, -1 for 反則, null if still playing.
int? _playerFinishRank(int playerId, GameState state) {
  if (!state.players.firstWhere((p) => p.id == playerId).isOut) return null;
  final rank = state.finishOrder.indexOf(playerId);
  if (rank >= 0) return rank;
  if (state.foulOrder.contains(playerId)) return -1;
  return null;
}

class _LogArea extends StatelessWidget {
  final List<String> log;
  const _LogArea({required this.log});

  @override
  Widget build(BuildContext context) {
    final recent = log.reversed.take(3).toList().reversed.toList();
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: recent.map((l) => Text(
          l,
          style: const TextStyle(color: Colors.white60, fontSize: 11),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        )).toList(),
      ),
    );
  }
}

class _HumanArea extends StatelessWidget {
  final GameProvider gp;
  const _HumanArea({required this.gp});

  @override
  Widget build(BuildContext context) {
    final state = gp.state;
    final human = state.players[GameProvider.humanIndex];
    final isTurn = state.currentPlayerIndex == GameProvider.humanIndex;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: isTurn ? Colors.green.shade900.withValues(alpha: 0.5) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                human.name,
                style: TextStyle(
                  color: isTurn ? Colors.amber : Colors.white70,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isTurn)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(Icons.arrow_upward, color: Colors.amber, size: 16),
                ),
            ],
          ),
          const SizedBox(height: 4),
          // In-game rank badge when the human finishes
          if (human.isOut) ...[
            InGameRankBadge(
              rank: _playerFinishRank(GameProvider.humanIndex, state) ?? 0,
            ),
            const SizedBox(height: 4),
          ],
          // Forced-pass indicator
          if (!human.isOut &&
              state.passedThisRound.contains(GameProvider.humanIndex) &&
              state.phase == GamePhase.playing)
            _effectPrompt('パス中 — 場が流れるまでお待ちください', Colors.grey.shade700),
          // Pending effect prompt
          if (state.pendingEffect == SpecialEffect.sevenPass &&
              state.currentPlayerIndex == GameProvider.humanIndex)
            _effectPrompt(
                _sevenPassPrompt(gp, state.pendingEffectCount), Colors.blue),
          if (state.pendingEffect == SpecialEffect.tenDiscard &&
              state.currentPlayerIndex == GameProvider.humanIndex)
            _effectPrompt(
                _tenDiscardPrompt(gp, state.pendingEffectCount), Colors.orange),
          HandWidget(
            player: human,
            selected: gp.selectedCards,
            isCurrentPlayer: isTurn,
            isEffectMode: state.pendingEffect != SpecialEffect.none &&
                state.currentPlayerIndex == GameProvider.humanIndex,
            playableSet: isTurn ? gp.humanValidCards : null,
            onCardTap: (card) => gp.toggleCard(card),
          ),
        ],
      ),
    );
  }

  String _sevenPassPrompt(GameProvider gp, int required) {
    final avail = gp.state.players[GameProvider.humanIndex].totalCardCount;
    if (avail < required) return '$avail枚選んで渡す（手札不足）';
    return '$required枚選んで渡す（伏せカード含む）';
  }

  String _tenDiscardPrompt(GameProvider gp, int required) {
    final avail = gp.state.players[GameProvider.humanIndex].totalCardCount;
    if (avail < required) return '$avail枚選んで捨てる（手札不足）';
    return '$required枚選んで捨てる（伏せカード含む）';
  }

  Widget _effectPrompt(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text,
          style: const TextStyle(color: Colors.white, fontSize: 12)),
    );
  }
}

// ─── Hamburger menu button (top-left overlay) ─────────────────────────────────

class _HamburgerBtn extends StatelessWidget {
  final GameProvider gp;
  const _HamburgerBtn({required this.gp});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showGameMenu(context),
      child: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: AppTheme.goldDim.withValues(alpha: 0.45), width: 1),
        ),
        child: const Icon(Icons.menu, color: AppTheme.gold, size: 22),
      ),
    );
  }
}

// ─── Big action button bar ────────────────────────────────────────────────────

class _ActionBar extends StatelessWidget {
  final GameProvider gp;
  const _ActionBar({required this.gp});

  @override
  Widget build(BuildContext context) {
    final state = gp.state;
    final isHumanPending = state.pendingEffect != SpecialEffect.none &&
        state.currentPlayerIndex == GameProvider.humanIndex;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
      child: isHumanPending
          ? _effectRow(context, state)
          : _normalRow(context),
    );
  }

  // Normal turn: 出す (wide) + パス
  Widget _normalRow(BuildContext context) {
    final selCount = gp.selectedCards.length;
    final canPlay = gp.canHumanPlay;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: _BigBtn(
            label: canPlay && selCount > 0 ? '出す　$selCount枚' : '出す',
            enabled: canPlay,
            style: _BtnStyle.gold,
            onTap: () => gp.humanPlay(),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: _BigBtn(
            label: 'パス',
            enabled: gp.isHumanTurn,
            style: _BtnStyle.outline,
            onTap: () => gp.humanPass(),
          ),
        ),
      ],
    );
  }

  // Effect pending: single wide button for 渡す / 捨てる
  Widget _effectRow(BuildContext context, GameState state) {
    final needed = _neededCount(gp, state.pendingEffectCount);
    final sel = gp.selectedCards.length;
    final ready = sel == needed;

    if (state.pendingEffect == SpecialEffect.sevenPass) {
      return _BigBtn(
        label: ready ? '渡す　$sel / $needed 枚' : '$needed 枚を選んで渡す ($sel / $needed)',
        enabled: ready,
        style: _BtnStyle.blue,
        onTap: () => gp.humanResolveSevenPass(),
      );
    }
    if (state.pendingEffect == SpecialEffect.tenDiscard) {
      return _BigBtn(
        label: ready ? '捨てる　$sel / $needed 枚' : '$needed 枚を選んで捨てる ($sel / $needed)',
        enabled: ready,
        style: _BtnStyle.orange,
        onTap: () => gp.humanResolveTenDiscard(),
      );
    }
    return const SizedBox.shrink();
  }

  int _neededCount(GameProvider gp, int required) {
    final human = gp.state.players[GameProvider.humanIndex];
    return human.totalCardCount < required ? human.totalCardCount : required;
  }
}

// ─── Big button widget ────────────────────────────────────────────────────────

enum _BtnStyle { gold, outline, blue, orange }

class _BigBtn extends StatelessWidget {
  final String label;
  final bool enabled;
  final _BtnStyle style;
  final VoidCallback onTap;

  const _BigBtn({
    required this.label,
    required this.enabled,
    required this.style,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final bool filled;
    switch (style) {
      case _BtnStyle.gold:
        accent = AppTheme.gold;
        filled = true;
      case _BtnStyle.outline:
        accent = Colors.white54;
        filled = false;
      case _BtnStyle.blue:
        accent = const Color(0xFF42A5F5);
        filled = true;
      case _BtnStyle.orange:
        accent = const Color(0xFFFFA726);
        filled = true;
    }

    return AnimatedOpacity(
      opacity: enabled ? 1.0 : 0.30,
      duration: const Duration(milliseconds: 200),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            gradient: filled && enabled
                ? LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.75),
                      accent,
                      accent.withValues(alpha: 0.75),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: filled && enabled
                ? null
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled ? accent : Colors.white24,
              width: filled ? 0 : 1.5,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: AppTheme.cinzel(
                fontSize: 15,
                color: filled && enabled
                    ? const Color(0xFF08080F)
                    : Colors.white,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Shared game menu helpers ─────────────────────────────────────────────────

void _showGameMenu(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF0F0F1C),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: Color(0xFF8C7020), width: 1),
    ),
    builder: (_) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36, height: 3,
            decoration: BoxDecoration(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined,
                color: Color(0xFFD4AF37)),
            title: const Text('ルール確認',
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _showRulesDialog(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.home_outlined, color: Colors.white60),
            title: const Text('ホームに戻る',
                style: TextStyle(color: Colors.white60)),
            onTap: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

void _showRulesDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: const Color(0xFF0F0F1C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF8C7020), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('ルール一覧',
                style: AppTheme.cinzel(
                    fontSize: 20, color: AppTheme.gold,
                    fontWeight: FontWeight.bold, letterSpacing: 2)),
            const SizedBox(height: 16),
            const SingleChildScrollView(
              child: Text(
                '━━ 強さ順 ━━\n'
                '3(弱) 4 5 6 7 8 9 10 J Q K A 2 (強)\n'
                'Joker は常に最強（革命・Jバック影響なし）\n\n'
                '━━ 特殊ルール ━━\n'
                '• スペ3返し  Joker場にスペード3を同枚数\n'
                '• 7渡し      7を出した枚数、次の人に渡す\n'
                '• 8切り      場リセット、同じプレイヤーが続行\n'
                '• 10捨て     10を出した枚数、手札を捨てる\n'
                '• Jバック    そのラウンドのみ強さ逆転\n'
                '• 革命       同ランク4枚以上で永続強さ逆転\n'
                '• 縛り       同スートが2連続→そのスートのみ\n\n'
                '━━ 禁止上がり ━━\n'
                'Joker / 2 / 3 / 8 で上がり → 最下位\n'
                '（J は禁止対象外）\n\n'
                '━━ カード枚数 ━━\n'
                '各プレイヤー12枚（伏せ6＋手元6）\n'
                '自ターン開始時に伏せカードを1枚公開',
                style: TextStyle(
                    color: Colors.white70, fontSize: 12, height: 1.7),
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.goldDim),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text('閉じる',
                    style: AppTheme.cinzel(
                        fontSize: 13, color: AppTheme.gold)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ─── Effect banner ────────────────────────────────────────────────────────────

class _EffectBanner extends StatefulWidget {
  final List<String> log;
  const _EffectBanner({required this.log});

  @override
  State<_EffectBanner> createState() => _EffectBannerState();
}

class _EffectBannerState extends State<_EffectBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  String _text = '';
  Color _color = Colors.red;
  int _lastLogLength = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1300),
      vsync: this,
    );
    _lastLogLength = widget.log.length;
  }

  @override
  void didUpdateWidget(_EffectBanner old) {
    super.didUpdateWidget(old);
    if (widget.log.length > _lastLogLength) {
      for (int i = _lastLogLength; i < widget.log.length; i++) {
        final entry = widget.log[i];
        final text = _parseText(entry);
        if (text.isNotEmpty) {
          setState(() {
            _text = text;
            _color = _parseColor(text);
          });
          _ctrl.forward(from: 0.0);
          break;
        }
      }
      _lastLogLength = widget.log.length;
    }
  }

  String _parseText(String log) {
    if (log.contains('革命返し')) return '革命返し！';
    if (log.contains('革命')) return '革命！';
    if (log.contains('8切り')) return '8切り！';
    if (log.contains('Jバック')) return 'Jバック！';
    if (log.contains('縛り')) return '縛り！';
    if (log.contains('反則上がり')) return '反則！';
    if (log.contains('上がり')) return '上がり！';
    return '';
  }

  Color _parseColor(String text) {
    if (text.contains('革命')) return Colors.red.shade700;
    if (text == '8切り！') return Colors.teal.shade700;
    if (text == 'Jバック！') return Colors.purple.shade700;
    if (text.contains('縛り')) return Colors.orange.shade800;
    if (text == '反則！') return Colors.red.shade900;
    if (text == '上がり！') return Colors.green.shade700;
    return Colors.red;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_text.isEmpty) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        // 0–0.12: scale in; 0.12–0.75: hold; 0.75–1.0: fade out
        final scale = t < 0.12 ? (t / 0.12) : 1.0;
        final opacity =
            t > 0.75 ? (1.0 - (t - 0.75) / 0.25).clamp(0.0, 1.0) : 1.0;
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              decoration: BoxDecoration(
                color: _color,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _color.withValues(alpha: 0.55),
                    blurRadius: 20,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Text(
                _text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(blurRadius: 4)],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── Result screen ────────────────────────────────────────────────────────────

class _ResultScreen extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _ResultScreen({required this.state, required this.gp});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF08080F), Color(0xFF0F0F1C), Color(0xFF08080F)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          // Corner decorations (reuse painter logic inline)
          Positioned.fill(child: CustomPaint(painter: _ResultCornerPainter())),
          SafeArea(
            child: SingleChildScrollView(
            child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                ShaderMask(
                  shaderCallback: (b) => const LinearGradient(
                    colors: [
                      Color(0xFFBFA030),
                      Color(0xFFFFE97F),
                      Color(0xFFBFA030)
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(b),
                  blendMode: BlendMode.srcIn,
                  child: Text(
                    'ゲーム終了',
                    style: AppTheme.cinzel(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 1,
                  width: 200,
                  decoration: const BoxDecoration(gradient: AppTheme.goldGradient),
                ),
                const SizedBox(height: 32),
                ...state.finishOrder.asMap().entries.map((e) {
                  final rank = e.key;
                  final pid  = e.value;
                  final player  = state.players.firstWhere((p) => p.id == pid);
                  final isFoul  = state.foulOrder.contains(pid);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 24),
                    child: _RankRow(
                      rank: rank,
                      playerName: player.name,
                      isFoul: isFoul,
                    ),
                  );
                }),
                const SizedBox(height: 32),
                // History chart
                if (gp.gameHistory.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: _HistoryChart(
                      history: gp.gameHistory,
                      playerCount: state.players.length,
                    ),
                  ),
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 48, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF8C6B10),
                          Color(0xFFD4AF37),
                          Color(0xFF8C6B10)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.gold.withValues(alpha: 0.40),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      'ホームへ',
                      style: AppTheme.cinzel(
                        fontSize: 18,
                        color: const Color(0xFF08080F),
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
        ],
      ),
    );
  }
}

// ─── Rank row ─────────────────────────────────────────────────────────────────

class _RankRow extends StatelessWidget {
  final int rank;
  final String playerName;
  final bool isFoul;
  const _RankRow({
    required this.rank,
    required this.playerName,
    required this.isFoul,
  });

  static const _titles = ['大富豪', '富豪', '平民', '貧民', '大貧民'];

  @override
  Widget build(BuildContext context) {
    final title = rank < _titles.length ? _titles[rank] : '${rank + 1}位';
    final data  = _badgeData(rank);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Position number
        SizedBox(
          width: 32,
          child: Text(
            '${rank + 1}.',
            textAlign: TextAlign.right,
            style: AppTheme.cinzel(fontSize: 14, color: Colors.white38),
          ),
        ),
        const SizedBox(width: 12),
        // Rank badge
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: data.colors),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: data.border, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: data.glow.withValues(alpha: 0.35),
                blurRadius: 10,
              ),
            ],
          ),
          child: Text(
            title,
            style: AppTheme.cinzel(
              fontSize: 13,
              color: data.text,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
        const SizedBox(width: 14),
        // Player name
        Text(
          playerName,
          style: AppTheme.cinzel(
            fontSize: 18,
            color: rank == 0 ? AppTheme.gold : Colors.white,
            fontWeight:
                rank == 0 ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        // Foul badge
        if (isFoul) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF5C0000),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: const Color(0xFFEF5350), width: 1),
            ),
            child: Text(
              '反則',
              style: AppTheme.cinzel(
                  fontSize: 10, color: const Color(0xFFFF8A80)),
            ),
          ),
        ],
      ],
    );
  }

  _BadgeData _badgeData(int rank) {
    switch (rank) {
      case 0: // 大富豪  — gold
        return _BadgeData(
          colors: const [Color(0xFF6B4F00), Color(0xFFD4AF37), Color(0xFF6B4F00)],
          border: const Color(0xFFD4AF37),
          glow:   const Color(0xFFD4AF37),
          text:   const Color(0xFF1A1200),
        );
      case 1: // 富豪  — silver
        return _BadgeData(
          colors: const [Color(0xFF3A3A3A), Color(0xFFC0C0C0), Color(0xFF3A3A3A)],
          border: const Color(0xFFC0C0C0),
          glow:   const Color(0xFFC0C0C0),
          text:   const Color(0xFF0A0A0A),
        );
      case 2: // 平民  — neutral
        return _BadgeData(
          colors: [const Color(0xFF1A1A2A), const Color(0xFF2A2A3A)],
          border: Colors.white24,
          glow:   Colors.white12,
          text:   Colors.white70,
        );
      case 3: // 貧民  — bronze
        return _BadgeData(
          colors: const [Color(0xFF3E1F00), Color(0xFFCD7F32), Color(0xFF3E1F00)],
          border: const Color(0xFFCD7F32),
          glow:   const Color(0xFFCD7F32),
          text:   const Color(0xFF1A0A00),
        );
      default: // 大貧民  — dark crimson
        return _BadgeData(
          colors: const [Color(0xFF1A0000), Color(0xFF3D0000)],
          border: const Color(0xFF8B0000),
          glow:   const Color(0xFF8B0000),
          text:   const Color(0xFFFF6B6B),
        );
    }
  }
}

class _BadgeData {
  final List<Color> colors;
  final Color border, glow, text;
  _BadgeData({
    required this.colors,
    required this.border,
    required this.glow,
    required this.text,
  });
}

// ─── History chart ────────────────────────────────────────────────────────────

class _HistoryChart extends StatelessWidget {
  final List<GameResult> history;
  final int playerCount;
  const _HistoryChart({required this.history, required this.playerCount});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SizedBox(width: 28),
            Expanded(
              child: Container(height: 1,
                  decoration: const BoxDecoration(
                      gradient: AppTheme.goldGradient)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const SizedBox(width: 28),
            Text('直近の成績',
                style: AppTheme.cinzel(
                    fontSize: 11,
                    color: AppTheme.gold.withValues(alpha: 0.7),
                    letterSpacing: 1)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 110,
          child: Row(
            children: [
              // Y-axis labels
              SizedBox(
                width: 24,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(playerCount, (i) {
                    return Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 9,
                        color: _rankDotColor(i + 1).withValues(alpha: 0.8),
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  }),
                ),
              ),
              // Chart area
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF08080F),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppTheme.goldDim.withValues(alpha: 0.25)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: CustomPaint(
                      painter: _ChartPainter(
                        history: history,
                        playerCount: playerCount,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        // X-axis label
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              '← 過去${history.length}ゲーム',
              style: const TextStyle(
                  fontSize: 9,
                  color: Colors.white30),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ],
    );
  }

  static Color _rankDotColor(int rank) {
    switch (rank) {
      case 1: return const Color(0xFFD4AF37);
      case 2: return const Color(0xFFC0C0C0);
      case 3: return Colors.white60;
      case 4: return const Color(0xFFCD7F32);
      default: return const Color(0xFFEF5350);
    }
  }
}

class _ChartPainter extends CustomPainter {
  final List<GameResult> history;
  final int playerCount;

  const _ChartPainter({required this.history, required this.playerCount});

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) return;

    final n = history.length;
    final maxR = playerCount;

    // Y: rank 1 at top (y=0), maxR at bottom (y=size.height)
    double ry(int rank) =>
        (rank - 1) / (maxR - 1).clamp(1, maxR) * (size.height - 8) + 4;
    double rx(int i) =>
        n == 1 ? size.width / 2 : i / (n - 1) * (size.width - 16) + 8;

    // Horizontal grid per rank
    final gridP = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 0.5;
    for (int r = 1; r <= maxR; r++) {
      final y = ry(r);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridP);
    }

    // Vertical grid per game
    final vgridP = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 0.5;
    for (int i = 0; i < n; i++) {
      final x = rx(i);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), vgridP);
    }

    // Line
    final pts = List.generate(
        n, (i) => Offset(rx(i), ry(history[i].humanRank)));

    if (pts.length > 1) {
      final lineP = Paint()
        ..color = AppTheme.gold.withValues(alpha: 0.55)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) { path.lineTo(p.dx, p.dy); }
      canvas.drawPath(path, lineP);
    }

    // Dots
    for (int i = 0; i < n; i++) {
      final isLatest = i == n - 1;
      final dotColor = _dotColor(history[i].humanRank);
      final r = isLatest ? 6.0 : 4.0;
      canvas.drawCircle(pts[i], r,
          Paint()..color = dotColor.withValues(alpha: isLatest ? 1.0 : 0.75));
      canvas.drawCircle(pts[i], r - 1.8,
          Paint()..color = const Color(0xFF08080F).withValues(alpha: 0.6));
    }
  }

  Color _dotColor(int rank) {
    switch (rank) {
      case 1: return const Color(0xFFD4AF37);
      case 2: return const Color(0xFFC0C0C0);
      case 3: return Colors.white70;
      case 4: return const Color(0xFFCD7F32);
      default: return const Color(0xFFEF5350);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.history != history || old.playerCount != playerCount;
}

class _ResultCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppTheme.gold.withValues(alpha: 0.35)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dp = Paint()
      ..color = AppTheme.gold.withValues(alpha: 0.40)
      ..style = PaintingStyle.fill;

    const m = 20.0;
    const l = 44.0;
    final corners = [
      (const Offset(m, m), 1.0, 1.0),
      (Offset(size.width - m, m), -1.0, 1.0),
      (Offset(m, size.height - m), 1.0, -1.0),
      (Offset(size.width - m, size.height - m), -1.0, -1.0),
    ];
    for (final (pos, dx, dy) in corners) {
      canvas.drawLine(pos, pos + Offset(dx * l, 0), p);
      canvas.drawLine(pos, pos + Offset(0, dy * l), p);
      canvas.drawCircle(pos, 2.6, dp);
      canvas.drawCircle(pos + Offset(dx * l, 0), 1.6, dp);
      canvas.drawCircle(pos + Offset(0, dy * l), 1.6, dp);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
