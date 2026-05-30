import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../engine/game_provider.dart';
import '../models/player.dart';
import 'game_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _playerCount = 3;
  final Map<int, CpuDifficulty> _cpuDiffs = {};

  CpuDifficulty _diffFor(int cpuIdx) =>
      _cpuDiffs[cpuIdx] ?? CpuDifficulty.normal;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        children: [
          // Gold corner decorations
          const Positioned.fill(child: CustomPaint(painter: AppCornerPainter())),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 12),
                // Back button + title
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios,
                          color: AppTheme.gold, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        '対戦設定',
                        textAlign: TextAlign.center,
                        style: AppTheme.cinzel(
                          fontSize: 26,
                          color: AppTheme.gold,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48), // balance the back button
                  ],
                ),
                const SizedBox(height: 8),
                // Gold divider
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Container(height: 1,
                      decoration: const BoxDecoration(
                          gradient: AppTheme.goldGradient)),
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: [
                        // Player count
                        _sectionLabel('プレイヤー数'),
                        const SizedBox(height: 16),
                        _playerCountRow(),
                        const SizedBox(height: 36),
                        // CPU difficulty
                        _sectionLabel('COMの強さ'),
                        const SizedBox(height: 16),
                        ..._cpuRows(),
                        const SizedBox(height: 48),
                      ],
                    ),
                  ),
                ),
                // Start button
                Padding(
                  padding: const EdgeInsets.fromLTRB(40, 0, 40, 32),
                  child: _startButton(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: AppTheme.cinzel(
            fontSize: 14,
            color: AppTheme.gold.withValues(alpha: 0.75),
            letterSpacing: 2),
      );

  Widget _playerCountRow() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [2, 3, 4].map((n) {
          final sel = n == _playerCount;
          return GestureDetector(
            onTap: () => setState(() => _playerCount = n),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sel
                    ? AppTheme.gold.withValues(alpha: 0.15)
                    : Colors.transparent,
                border: Border.all(
                  color: sel ? AppTheme.gold : Colors.white24,
                  width: sel ? 2 : 1,
                ),
                boxShadow: sel
                    ? [BoxShadow(
                        color: AppTheme.gold.withValues(alpha: 0.35),
                        blurRadius: 14)]
                    : null,
              ),
              child: Center(
                child: Text(
                  '$n人',
                  style: AppTheme.cinzel(
                    fontSize: 18,
                    color: sel ? AppTheme.gold : Colors.white38,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      );

  List<Widget> _cpuRows() {
    return List.generate(_playerCount - 1, (i) {
      final cpuIdx = i + 1;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text('CPU $cpuIdx',
                  style: AppTheme.cinzel(
                      fontSize: 13, color: Colors.white60)),
            ),
            Expanded(
              child: _DiffToggle(
                selected: _diffFor(cpuIdx),
                onChanged: (d) =>
                    setState(() => _cpuDiffs[cpuIdx] = d),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _startButton(BuildContext context) {
    return GestureDetector(
      onTap: () {
        final diffs = List.generate(
            _playerCount - 1, (i) => _diffFor(i + 1));
        context.read<GameProvider>().startGame(_playerCount,
            cpuDifficulties: diffs);
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GameScreen()),
        );
      },
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8C6B10), Color(0xFFD4AF37), Color(0xFF8C6B10)],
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
        child: Center(
          child: Text(
            'ゲーム開始',
            style: AppTheme.cinzel(
              fontSize: 20,
              color: const Color(0xFF08080F),
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Difficulty toggle ─────────────────────────────────────────────────────────

class _DiffToggle extends StatelessWidget {
  final CpuDifficulty selected;
  final ValueChanged<CpuDifficulty> onChanged;
  const _DiffToggle({required this.selected, required this.onChanged});

  static const _opts = [
    CpuDifficulty.easy,
    CpuDifficulty.normal,
    CpuDifficulty.hard,
    CpuDifficulty.expert,
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: _opts.map((d) {
        final isSel = d == selected;
        return Expanded(
          child: GestureDetector(
            onTap: () => onChanged(d),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: isSel ? _color(d).withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSel ? _color(d) : Colors.white12,
                  width: isSel ? 1.5 : 1,
                ),
              ),
              child: Text(
                d.label,
                textAlign: TextAlign.center,
                style: AppTheme.cinzel(
                  fontSize: 11,
                  color: isSel ? _color(d) : Colors.white38,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Color _color(CpuDifficulty d) {
    switch (d) {
      case CpuDifficulty.easy:   return const Color(0xFF4CAF50);
      case CpuDifficulty.normal: return const Color(0xFF42A5F5);
      case CpuDifficulty.hard:   return const Color(0xFFFFA726);
      case CpuDifficulty.expert: return const Color(0xFFEF5350);
    }
  }
}

