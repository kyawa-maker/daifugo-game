import 'dart:math';
import '../models/card_model.dart';
import '../models/player.dart';
import 'game_engine.dart';

class AiEngine {
  final GameEngine engine;
  final Random _rng = Random();

  AiEngine(this.engine);

  /// Returns the cards AI decides to play, or empty list to pass.
  List<CardModel> decidePlay(Player player) {
    final plays = engine.validPlays(player);
    if (plays.isEmpty) return [];

    final difficulty = player.cpuDifficulty;

    // ── 弱い: random play, high pass rate, may cause 反則上がり ───────────────
    if (difficulty == CpuDifficulty.easy) {
      if (_rng.nextDouble() < 0.40) return [];
      plays.shuffle(_rng);
      return plays.first;
    }

    // ── Normal+: filter plays that would cause 反則上がり ─────────────────────
    final safePlays = plays.where((p) => !_wouldCauseFoul(player, p)).toList();

    if (safePlays.isEmpty) {
      // All plays would foul. If field is empty there's no escape — accept foul.
      // Otherwise pass and wait for the field to clear.
      if (engine.state.fieldIsEmpty) {
        plays.sort((a, b) => _baseScore(a).compareTo(_baseScore(b)));
        return plays.first;
      }
      return [];
    }

    switch (difficulty) {
      // ── 普通: play weakest safe hand, never pass voluntarily ───────────────
      case CpuDifficulty.normal:
        safePlays.sort((a, b) => _baseScore(a).compareTo(_baseScore(b)));
        return safePlays.first;

      // ── 強い: prefer more cards, consider safe-exit after play ─────────────
      case CpuDifficulty.hard:
        safePlays.sort((a, b) => _hardScore(player, a).compareTo(_hardScore(player, b)));
        return safePlays.first;

      // ── 最強: maximize cards shed while preserving safe-exit options ────────
      case CpuDifficulty.expert:
        safePlays.sort((a, b) => _expertScore(player, a).compareTo(_expertScore(player, b)));
        return safePlays.first;

      case CpuDifficulty.easy:
        return safePlays.first; // unreachable
    }
  }

  // ─── Foul detection ────────────────────────────────────────────────────────

  bool _wouldCauseFoul(Player player, List<CardModel> cards) {
    final remainingPlayable = player.playableCards.length - cards.length;
    // Player finishes only when no playable cards AND no face-down cards remain
    final willFinish = remainingPlayable == 0 && player.faceDownCards.isEmpty;
    if (!willFinish) return false;
    return cards.any(_isForbidden);
  }

  bool _isForbidden(CardModel c) =>
      c.isJoker ||
      c.value == CardValue.two ||
      c.value == CardValue.three ||
      c.value == CardValue.eight;

  // ─── Scoring (lower = preferred) ──────────────────────────────────────────

  /// Sum of effective strengths for the play. Lower = weaker play.
  int _baseScore(List<CardModel> cards) {
    int s = 0;
    for (final c in cards) {
      s += c.isJoker ? 20 : engine.state.effectiveStrength(c);
    }
    return s;
  }

  /// Hard: prefer more cards, penalise if play leaves no non-forbidden exit.
  int _hardScore(Player player, List<CardModel> cards) {
    final base = _baseScore(cards);
    final remaining = player.playableCards.where((c) => !cards.contains(c)).toList();
    final hasSafeExit = remaining.any((c) => !_isForbidden(c)) ||
        player.faceDownCards.isNotEmpty;
    return base - cards.length * 5 + (hasSafeExit ? 0 : 50);
  }

  /// Expert: shed as many cards as possible while keeping a safe-exit path.
  int _expertScore(Player player, List<CardModel> cards) {
    final base = _baseScore(cards);
    final remaining = player.playableCards.where((c) => !cards.contains(c)).toList();
    final hasSafeExit = remaining.any((c) => !_isForbidden(c)) ||
        player.faceDownCards.isNotEmpty;
    // -100 per card played (maximise hand reduction); +base (prefer weaker cards);
    // +500 if this play would leave no safe exit (effectively impossible after foul filter,
    //       but guards against edge cases where face-down cards are the only safe exit).
    return -cards.length * 100 + base + (hasSafeExit ? 0 : 500);
  }

  // ─── 7渡し ────────────────────────────────────────────────────────────────

  /// Easy: give strongest (hurts self). Normal/Hard/Expert: give weakest (smart).
  List<CardModel> decideSevenPass(Player player, int count) {
    final hand = List<CardModel>.from(player.playableCards);
    final actual = count.clamp(0, hand.length);

    if (player.cpuDifficulty == CpuDifficulty.easy) {
      hand.sort((a, b) =>
          engine.state.effectiveStrength(b).compareTo(engine.state.effectiveStrength(a)));
    } else {
      hand.sort((a, b) =>
          engine.state.effectiveStrength(a).compareTo(engine.state.effectiveStrength(b)));
    }
    return hand.take(actual).toList();
  }

  // ─── 10捨て ───────────────────────────────────────────────────────────────

  /// Easy: discard strongest (hurts self). Normal/Hard/Expert: discard weakest.
  List<CardModel> decideTenDiscard(Player player, int count) {
    final hand = List<CardModel>.from(player.playableCards);
    final actual = count.clamp(0, hand.length);

    if (player.cpuDifficulty == CpuDifficulty.easy) {
      hand.sort((a, b) =>
          engine.state.effectiveStrength(b).compareTo(engine.state.effectiveStrength(a)));
    } else {
      hand.sort((a, b) =>
          engine.state.effectiveStrength(a).compareTo(engine.state.effectiveStrength(b)));
    }
    return hand.take(actual).toList();
  }
}
