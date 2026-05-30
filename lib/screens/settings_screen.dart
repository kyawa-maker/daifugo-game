import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../engine/game_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
        text: context.read<GameProvider>().nickname);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: AppCornerPainter())),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios,
                          color: AppTheme.gold, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        '設定',
                        textAlign: TextAlign.center,
                        style: AppTheme.cinzel(
                          fontSize: 26,
                          color: AppTheme.gold,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Container(height: 1,
                      decoration: const BoxDecoration(
                          gradient: AppTheme.goldGradient)),
                ),
                const SizedBox(height: 48),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ニックネーム',
                        style: AppTheme.cinzel(
                          fontSize: 13,
                          color: AppTheme.gold.withValues(alpha: 0.75),
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ctrl,
                        maxLength: 12,
                        style: AppTheme.cinzel(fontSize: 18, color: Colors.white),
                        cursorColor: AppTheme.gold,
                        decoration: InputDecoration(
                          counterStyle: const TextStyle(color: Colors.white38),
                          hintText: 'あなたの名前',
                          hintStyle: AppTheme.cinzel(
                              fontSize: 16, color: Colors.white24),
                          enabledBorder: const UnderlineInputBorder(
                            borderSide:
                                BorderSide(color: AppTheme.goldDim, width: 1.5),
                          ),
                          focusedBorder: const UnderlineInputBorder(
                            borderSide:
                                BorderSide(color: AppTheme.gold, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: GestureDetector(
                          onTap: _save,
                          child: Container(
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
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppTheme.gold.withValues(alpha: 0.35),
                                  blurRadius: 14,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                '保存',
                                style: AppTheme.cinzel(
                                  fontSize: 18,
                                  color: const Color(0xFF08080F),
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _save() {
    context.read<GameProvider>().setNickname(_ctrl.text);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('保存しました',
            style: AppTheme.cinzel(fontSize: 14, color: Colors.white)),
        backgroundColor: AppTheme.bgMid,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
