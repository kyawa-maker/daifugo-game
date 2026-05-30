import 'dart:math';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../models/player.dart';

class GameEngine {
  final GameState state;
  final Random _rng = Random();

  GameEngine(this.state);

  // ─── Setup ───────────────────────────────────────────────────────────────

  void dealCards(int playerCount) {
    final deck = buildDeck()..shuffle(_rng);
    const cardsPerPlayer = 12;
    const faceDown = 6;

    for (int i = 0; i < playerCount; i++) {
      final start = i * cardsPerPlayer;
      final slice = deck.sublist(start, start + cardsPerPlayer);
      state.players[i].faceDownCards = slice.sublist(0, faceDown);
      state.players[i].handCards = slice.sublist(faceDown);
    }

    _setFirstPlayer();
    state.phase = GamePhase.playing;
    state.addLog('ゲーム開始！');
  }

  void _setFirstPlayer() {
    for (int i = 0; i < state.players.length; i++) {
      final has = state.players[i].handCards.any(
        (c) => c.suit == Suit.diamond && c.value == CardValue.three,
      );
      if (has) {
        state.currentPlayerIndex = i;
        _flipCurrentPlayerCard();
        return;
      }
    }
    int best = -1;
    int bestPlayer = 0;
    for (int i = 0; i < state.players.length; i++) {
      for (final c in state.players[i].handCards) {
        final s = state.effectiveStrength(c);
        if (best == -1 || s < best) {
          best = s;
          bestPlayer = i;
        }
      }
    }
    state.currentPlayerIndex = bestPlayer;
    _flipCurrentPlayerCard();
  }

  // ─── Turn helpers ─────────────────────────────────────────────────────────

  /// Flip the current player's top face-down card (called when their turn starts).
  void _flipCurrentPlayerCard() {
    if (!state.currentPlayer.isOut) {
      state.currentPlayer.flipOneCard();
    }
  }

  // ─── Play validation ─────────────────────────────────────────────────────

  bool canPlay(Player player, List<CardModel> cards) {
    // Forced-pass: player already passed this round
    if (state.passedThisRound.contains(player.id)) return false;

    if (cards.isEmpty) return false;

    final jokers = cards.where((c) => c.isJoker).length;
    final nonJokers = cards.where((c) => !c.isJoker).toList();

    // All non-joker cards must share the same rank
    if (nonJokers.isNotEmpty) {
      final v = nonJokers.first.value;
      if (nonJokers.any((c) => c.value != v)) return false;
    }

    // Count must match field (or field is empty)
    if (!state.fieldIsEmpty && cards.length != state.fieldCardCount) {
      return false;
    }

    // Suit lock
    if (state.suitLock != null && !state.fieldIsEmpty) {
      for (final c in nonJokers) {
        if (c.suit != state.suitLock) return false;
      }
    }

    if (!state.fieldIsEmpty) {
      // スペ3返し: all-joker field beaten by same-count spade 3s
      final fieldAllJoker = state.fieldCards.every((c) => c.isJoker);
      if (fieldAllJoker && jokers == 0) {
        final allSpade3 = nonJokers.every((c) => c.isSpadeThree);
        if (allSpade3 && nonJokers.length == state.fieldCardCount) {
          return true;
        }
        return false;
      }

      final fieldStrength = _playStrength(state.fieldCards);
      final playStrength = _playStrength(cards);
      if (playStrength <= fieldStrength) return false;
    }

    return true;
  }

  int _playStrength(List<CardModel> cards) {
    if (cards.every((c) => c.isJoker)) return 100;
    final nonJoker = cards.firstWhere((c) => !c.isJoker);
    return state.effectiveStrength(nonJoker);
  }

  // ─── Play execution ──────────────────────────────────────────────────────

  SpecialEffect playCards(Player player, List<CardModel> cards) {
    assert(canPlay(player, cards));

    // Detect スペ3返し before overwriting fieldCards
    final fieldWasAllJoker =
        state.fieldCards.isNotEmpty && state.fieldCards.every((c) => c.isJoker);
    final nonJokers = cards.where((c) => !c.isJoker).toList();
    final jokers = cards.where((c) => c.isJoker).length;
    final isSpade3Counter = fieldWasAllJoker &&
        jokers == 0 &&
        nonJokers.every((c) => c.isSpadeThree);

    player.removeCards(cards);
    // Card flip happens at turn START, not here

    final count = cards.length;

    _updateSuitLock(cards);

    state.fieldCards = List.from(cards);
    state.consecutivePasses = 0;
    state.lastPlayedPlayerIndex = state.currentPlayerIndex;

    state.addLog('${player.name} が ${cards.map((c) => c.toString()).join(',')} を出した');

    // 革命
    if (count >= 4) {
      final allSame = nonJokers.isEmpty ||
          nonJokers.every((c) => c.value == nonJokers.first.value);
      if (allSame) {
        state.revolution = !state.revolution;
        state.addLog(state.revolution ? '革命！' : '革命返し！');
      }
    }

    SpecialEffect effect = SpecialEffect.none;

    if (isSpade3Counter) {
      effect = SpecialEffect.spadeThreeCounter;
      state.addLog('スペ3返し！');
    } else if (nonJokers.isNotEmpty) {
      final v = nonJokers.first.value;

      if (v == CardValue.seven) {
        effect = SpecialEffect.sevenPass;
        state.pendingEffectCount = count;
        state.addLog('7渡し: $count枚渡す');
      } else if (v == CardValue.eight) {
        effect = SpecialEffect.eightCut;
        state.addLog('8切り！');
      } else if (v == CardValue.ten) {
        effect = SpecialEffect.tenDiscard;
        state.pendingEffectCount = count;
        state.addLog('10捨て: $count枚捨てる');
      } else if (v == CardValue.jack) {
        state.jBackActive = true;
        effect = SpecialEffect.jBack;
        state.addLog('Jバック！');
      }
    }

    // 上がり判定 (反則チェックあり)
    if (_checkAndMarkFinish(player, playedCards: cards)) {
      if (effect == SpecialEffect.sevenPass || effect == SpecialEffect.tenDiscard) {
        effect = SpecialEffect.none;
        state.pendingEffectCount = 0;
      }
    }

    state.pendingEffect = effect;
    return effect;
  }

  // ─── Finish helper ───────────────────────────────────────────────────────

  bool _isFoulFinish(List<CardModel> cards) {
    return cards.any((c) =>
        c.isJoker ||
        c.value == CardValue.two ||
        c.value == CardValue.three ||
        c.value == CardValue.eight);
  }

  bool _checkAndMarkFinish(Player player, {List<CardModel>? playedCards}) {
    if (player.isOut || player.hasCards) return false;
    player.isOut = true;
    final isFoul = playedCards != null && _isFoulFinish(playedCards);
    if (isFoul) {
      state.foulOrder.add(player.id);
      state.addLog('${player.name} 反則上がり！');
    } else {
      state.finishOrder.add(player.id);
      state.addLog('${player.name} 上がり！ (${state.finishOrder.length}位)');
    }
    return true;
  }

  // ─── Suit lock ───────────────────────────────────────────────────────────

  void _updateSuitLock(List<CardModel> cards) {
    final nonJokers = cards.where((c) => !c.isJoker).toList();
    if (nonJokers.isEmpty) {
      state.suitLock = null;
      state.lastFieldSuit = null;
      return;
    }

    final suits = nonJokers.map((c) => c.suit).toSet();
    if (suits.length == 1) {
      final suit = suits.first!;
      if (state.lastFieldSuit == suit && !state.fieldIsEmpty) {
        state.suitLock = suit;
        state.addLog('縛り！ ${_suitName(suit)}のみ');
      } else {
        state.suitLock = null;
      }
      state.lastFieldSuit = suit;
    } else {
      state.suitLock = null;
      state.lastFieldSuit = null;
    }
  }

  String _suitName(Suit s) => ['♦', '♥', '♣', '♠'][s.index];

  // ─── Pass ────────────────────────────────────────────────────────────────

  void pass(Player player) {
    // Card flip happens at turn START, not here
    state.passedThisRound.add(player.id);
    state.consecutivePasses++;
    state.addLog('${player.name} パス');

    final active = state.players.where((p) => !p.isOut).length;
    // Field clears when all but the last-played player have passed
    if (state.passedThisRound.length >= active - 1) {
      _clearField();
      state.currentPlayerIndex = state.lastPlayedPlayerIndex;
      while (state.currentPlayer.isOut) {
        state.currentPlayerIndex =
            (state.currentPlayerIndex + 1) % state.players.length;
      }
      state.addLog('${state.currentPlayer.name} からスタート');
      _flipCurrentPlayerCard();
    } else {
      _advanceTurn();
    }
  }

  void _clearField() {
    state.fieldCards = [];
    state.suitLock = null;
    state.lastFieldSuit = null;
    state.jBackActive = false;
    state.consecutivePasses = 0;
    state.passedThisRound.clear();
    state.pendingEffect = SpecialEffect.none;
    state.addLog('場がリセットされた');
  }

  // ─── Turn advancement ─────────────────────────────────────────────────────

  void _advanceTurn() {
    int next = (state.currentPlayerIndex + 1) % state.players.length;
    int safety = 0;
    while (safety < state.players.length) {
      final p = state.players[next];
      if (!p.isOut && !state.passedThisRound.contains(p.id)) break;
      next = (next + 1) % state.players.length;
      safety++;
    }
    state.currentPlayerIndex = next;
    _flipCurrentPlayerCard();
  }

  void advanceAfterEffect() {
    state.pendingEffect = SpecialEffect.none;
    state.pendingEffectCount = 0;

    final remaining = state.players.where((p) => !p.isOut).length;
    if (remaining <= 1) {
      if (remaining == 1) {
        final loser = state.players.firstWhere((p) => !p.isOut);
        loser.isOut = true;
        state.finishOrder.add(loser.id);
        state.addLog('${loser.name} 最後まで残った');
      }
      state.finishOrder.addAll(state.foulOrder.reversed);
      state.phase = GamePhase.finished;
      state.addLog('ゲーム終了！');
      return;
    }

    _advanceTurn();
  }

  void resolveEightCut() {
    _clearField();
    state.pendingEffect = SpecialEffect.none;
    // Turn continues for the same player → flip their next face-down card
    _flipCurrentPlayerCard();
    if (!state.currentPlayer.isOut) {
      state.addLog('8切り: ${state.currentPlayer.name} の番が続く');
    }
  }

  void resolveSpadeThreeCounter() {
    _clearField();
    state.pendingEffect = SpecialEffect.none;
    // Turn continues for the same player → flip their next face-down card
    _flipCurrentPlayerCard();
    if (!state.currentPlayer.isOut) {
      state.addLog('スペ3返し: ${state.currentPlayer.name} の番が続く');
    }
  }

  Player get player => state.currentPlayer;

  /// 7渡し: give up to [pendingEffectCount] cards (fewer if player is short).
  void resolveSevenPass(List<CardModel> cards) {
    assert(cards.length <= state.pendingEffectCount);
    final current = state.currentPlayer;
    current.removeCards(cards);
    _checkAndMarkFinish(current);

    int nextIdx = (state.currentPlayerIndex + 1) % state.players.length;
    while (state.players[nextIdx].isOut) {
      nextIdx = (nextIdx + 1) % state.players.length;
    }
    state.players[nextIdx].addCards(cards);
    // Store notification so UI can reveal the received cards
    state.sevenPassReceivedCards = List.from(cards);
    state.sevenPassToPlayerId = state.players[nextIdx].id;
    state.sevenPassFromName = current.name;
    final shortfall = state.pendingEffectCount - cards.length;
    final msg = shortfall > 0
        ? '${current.name} → ${state.players[nextIdx].name} に ${cards.length}枚渡した (手札不足)'
        : '${current.name} → ${state.players[nextIdx].name} に ${cards.length}枚渡した';
    state.addLog(msg);
    advanceAfterEffect();
  }

  /// 10捨て: discard up to [pendingEffectCount] cards (fewer if player is short).
  void resolveTenDiscard(List<CardModel> cards) {
    assert(cards.length <= state.pendingEffectCount);
    final current = state.currentPlayer;
    current.removeCards(cards);
    _checkAndMarkFinish(current);

    // Store notification so UI can reveal the discarded cards
    state.tenDiscardCards = List.from(cards);
    state.tenDiscardByName = current.name;
    state.addLog('${current.name} が ${cards.length}枚を捨てた');
    advanceAfterEffect();
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  List<List<CardModel>> validPlays(Player player) {
    final hand = player.playableCards;
    final results = <List<CardModel>>[];
    final n = hand.length;

    for (int mask = 1; mask < (1 << n); mask++) {
      final sel = <CardModel>[];
      for (int i = 0; i < n; i++) {
        if (mask & (1 << i) != 0) sel.add(hand[i]);
      }
      if (canPlay(player, sel)) results.add(sel);
    }
    return results;
  }
}
