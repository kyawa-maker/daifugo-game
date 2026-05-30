import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../engine/game_provider.dart';
import '../widgets/card_widget.dart';
import 'room_screen.dart';
import 'setup_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        children: [
          // Radial background glow
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.3),
                  radius: 1.1,
                  colors: [Color(0xFF1A1A2E), AppTheme.bgDeep],
                ),
              ),
            ),
          ),
          // Corner decorations
          const Positioned.fill(child: CustomPaint(
              painter: AppCornerPainter(margin: 22, armLength: 52, opacity: 0.45))),
          // Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 36),
                    // Title with gold gradient shader
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          const LinearGradient(
                            colors: [
                              Color(0xFFBFA030),
                              Color(0xFFFFE97F),
                              Color(0xFFD4AF37),
                              Color(0xFFFFE97F),
                              Color(0xFFBFA030),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ).createShader(bounds),
                      blendMode: BlendMode.srcIn,
                      child: Text(
                        '大富豪',
                        style: AppTheme.cinzel(
                          fontSize: 58,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'D A I F U G O',
                      style: AppTheme.cinzel(
                        fontSize: 13,
                        color: AppTheme.goldDim,
                        letterSpacing: 6,
                      ),
                    ),
                    const SizedBox(height: 44),
                    // Card fan
                    const _CardFan(),
                    const SizedBox(height: 44),
                    // Gold divider
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 60),
                      child: Container(
                        height: 1,
                        decoration: const BoxDecoration(
                            gradient: AppTheme.goldGradient),
                      ),
                    ),
                    const SizedBox(height: 40),
                    // Menu buttons
                    _MenuButton.filled(
                      label: 'ゲームスタート',
                      onTap: () => Navigator.push(
                        context,
                        _goldRoute(const SetupScreen()),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _MenuButton.outlined(
                      label: 'オンライン対戦',
                      onTap: () => Navigator.push(
                        context,
                        _goldRoute(const RoomScreen()),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _MenuButton.ghost(
                      label: 'ルール説明',
                      onTap: () => _showRules(context),
                    ),
                    const SizedBox(height: 14),
                    _MenuButton.ghost(
                      label: '設定',
                      onTap: () => Navigator.push(
                        context,
                        _goldRoute(const SettingsScreen()),
                      ),
                    ),
                    const SizedBox(height: 60),
                    // Nickname display
                    Consumer<GameProvider>(
                      builder: (_, gp, __) => Text(
                        gp.nickname,
                        style: AppTheme.cinzel(
                          fontSize: 12,
                          color: Colors.white24,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  PageRoute _goldRoute(Widget screen) => PageRouteBuilder(
        pageBuilder: (_, __, ___) => screen,
        transitionsBuilder: (_, anim, __, child) => FadeTransition(
          opacity: anim,
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 400),
      );

  void _showRules(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppTheme.bgMid,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.goldDim, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('ルール',
                  style: AppTheme.cinzel(
                      fontSize: 22,
                      color: AppTheme.gold,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3)),
              const SizedBox(height: 16),
              const SingleChildScrollView(
                child: Text(
                  '• 3(弱) → 4→5→6→7→8→9→10→J→Q→K→A→2→Joker(強)\n\n'
                  '• 手札: 裏向き6枚＋手元6枚\n'
                  '  毎ターン裏向きを1枚公開\n\n'
                  '• スペ3返し: Joker場に対してスペード3を同枚数出す\n'
                  '• 7渡し: 7を出した枚数分、次の人に渡す\n'
                  '• 8切り: 場リセット、自分のターン継続\n'
                  '• 10捨て: 10を出した枚数分、手札を捨てる\n'
                  '• Jバック: そのターンの間だけ強さ逆転\n'
                  '• 革命: 同じカード4枚以上で強さ永続逆転\n'
                  '• 縛り: 同じスートが2回連続→そのスートのみ\n'
                  '• 禁止上がり: Joker/2/3/8 で上がると最下位',
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.6),
                ),
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.goldDim),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('閉じる',
                      style: AppTheme.cinzel(
                          fontSize: 14, color: AppTheme.gold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Card fan ────────────────────────────────────────────────────────────────

class _CardFan extends StatefulWidget {
  const _CardFan();

  @override
  State<_CardFan> createState() => _CardFanState();
}

class _CardFanState extends State<_CardFan>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  static const _angles = [-0.48, -0.24, 0.0, 0.24, 0.48]; // radians

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = Curves.easeOutBack.transform(
            _ctrl.value.clamp(0.0, 1.0));
        return SizedBox(
          height: 118,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: _angles.asMap().entries.map((e) {
              final i = e.key;
              final xOff = (i - 2) * 30.0 * t;
              final yOff = (1.0 - t) * 60;
              return Transform.translate(
                offset: Offset(xOff, yOff),
                child: Transform.rotate(
                  angle: _angles[i] * t,
                  alignment: Alignment.bottomCenter,
                  child: const CardWidget(card: null, scale: 0.82),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ─── Menu buttons ─────────────────────────────────────────────────────────────

class _MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final _Style _style;

  const _MenuButton._({
    required this.label,
    required this.onTap,
    required _Style style,
  }) : _style = style;

  factory _MenuButton.filled({required String label, required VoidCallback onTap}) =>
      _MenuButton._(label: label, onTap: onTap, style: _Style.filled);

  factory _MenuButton.outlined({required String label, required VoidCallback onTap}) =>
      _MenuButton._(label: label, onTap: onTap, style: _Style.outlined);

  factory _MenuButton.ghost({required String label, required VoidCallback onTap}) =>
      _MenuButton._(label: label, onTap: onTap, style: _Style.ghost);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 52),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: _decoration(),
          child: Center(
            child: Text(
              label,
              style: AppTheme.cinzel(
                fontSize: _style == _Style.ghost ? 15 : 17,
                color: _style == _Style.filled
                    ? const Color(0xFF08080F)
                    : AppTheme.gold,
                fontWeight: _style == _Style.filled
                    ? FontWeight.bold
                    : FontWeight.normal,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _decoration() {
    switch (_style) {
      case _Style.filled:
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8C6B10), Color(0xFFD4AF37), Color(0xFF8C6B10)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: AppTheme.gold.withValues(alpha: 0.40),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        );
      case _Style.outlined:
        return BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppTheme.gold, width: 1.4),
        );
      case _Style.ghost:
        return const BoxDecoration();
    }
  }
}

enum _Style { filled, outlined, ghost }

