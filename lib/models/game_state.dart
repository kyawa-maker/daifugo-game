import 'card_model.dart';
import 'player.dart';

enum GamePhase { setup, playing, finished }

enum SpecialEffect {
  none,
  sevenPass,          // 7渡し
  eightCut,           // 8切り
  tenDiscard,         // 10捨て
  jBack,              // Jバック
  spadeThreeCounter,  // スペ3返し
}

class GameState {
  List<Player> players;
  int currentPlayerIndex;
  GamePhase phase;

  // Field state
  List<CardModel> fieldCards;     // cards currently on the field
  Suit? suitLock;                 // 縛り: locked suit (null = no lock)
  bool revolution;                // 革命: true = strength reversed
  bool jBackActive;               // Jバック active for current round
  int consecutivePasses;          // how many players passed in a row
  Suit? lastFieldSuit;            // suit of previous play for 縛り check
  int passCount;                  // passes since last play
  int lastPlayedPlayerIndex;      // player who last put cards on the field

  // Special effect pending
  SpecialEffect pendingEffect;
  int pendingEffectCount;         // e.g. how many cards to pass/discard

  // Finish order
  List<int> finishOrder;          // player ids who finished normally, in order
  List<int> foulOrder;            // player ids who committed 反則上がり, in order

  // Forced pass tracking: players who have passed this round cannot play again
  Set<int> passedThisRound;

  // Transient card-reveal notifications (cleared by GameProvider timer)
  List<CardModel>? sevenPassReceivedCards; // cards the recipient just got
  int?            sevenPassToPlayerId;
  String?         sevenPassFromName;
  List<CardModel>? tenDiscardCards;        // cards just discarded (10捨て)
  String?         tenDiscardByName;

  // Log
  List<String> log;

  GameState({required this.players})
      : currentPlayerIndex = 0,
        phase = GamePhase.setup,
        fieldCards = [],
        suitLock = null,
        revolution = false,
        jBackActive = false,
        consecutivePasses = 0,
        lastFieldSuit = null,
        passCount = 0,
        lastPlayedPlayerIndex = 0,
        pendingEffect = SpecialEffect.none,
        pendingEffectCount = 0,
        finishOrder = [],
        foulOrder = [],
        passedThisRound = {},
        sevenPassReceivedCards = null,
        sevenPassToPlayerId = null,
        sevenPassFromName = null,
        tenDiscardCards = null,
        tenDiscardByName = null,
        log = [];

  Player get currentPlayer => players[currentPlayerIndex];

  int get activePlayers => players.where((p) => !p.isOut).length;

  // Effective strength.
  // Joker is ALWAYS 14 (strongest), unaffected by revolution / jBack.
  // Non-joker cards reverse when revolution XOR jBack is active.
  int effectiveStrength(CardModel card) {
    if (card.isJoker) return 14;
    final base = card.baseStrength;
    final reversed = revolution ^ jBackActive;
    return reversed ? (13 - base) : base;
  }

  // Number of cards in current field play
  int get fieldCardCount => fieldCards.length;

  bool get fieldIsEmpty => fieldCards.isEmpty;

  void addLog(String message) {
    log.add(message);
    if (log.length > 50) log.removeAt(0);
  }

  // ── JSON serialisation ────────────────────────────────────────────────────
  /// [myPlayerId] = the receiving player's id.
  /// Their own hand cards are visible; others' hands are hidden.
  Map<String, dynamic> toJson(int myPlayerId) => {
        'currentPlayerIndex': currentPlayerIndex,
        'phase': phase.index,
        'fieldCards': fieldCards.map((c) => c.toJson()).toList(),
        'suitLock': suitLock?.index,
        'revolution': revolution,
        'jBackActive': jBackActive,
        'consecutivePasses': consecutivePasses,
        'lastFieldSuit': lastFieldSuit?.index,
        'passCount': passCount,
        'lastPlayedPlayerIndex': lastPlayedPlayerIndex,
        'pendingEffect': pendingEffect.index,
        'pendingEffectCount': pendingEffectCount,
        'finishOrder': finishOrder,
        'foulOrder': foulOrder,
        'passedThisRound': passedThisRound.toList(),
        'log': log,
        'players': players
            .map((p) => p.toJson(hideHand: p.id != myPlayerId && p.type == PlayerType.human))
            .toList(),
      };

  factory GameState.fromJson(Map<String, dynamic> j) {
    final ps = (j['players'] as List)
        .map((p) => Player.fromJson(p as Map<String, dynamic>))
        .toList();
    final gs = GameState(players: ps)
      ..currentPlayerIndex = j['currentPlayerIndex'] as int
      ..phase = GamePhase.values[j['phase'] as int]
      ..fieldCards = (j['fieldCards'] as List)
          .map((c) => CardModel.fromJson(c as Map<String, dynamic>))
          .toList()
      ..suitLock = j['suitLock'] != null ? Suit.values[j['suitLock'] as int] : null
      ..revolution = j['revolution'] as bool
      ..jBackActive = j['jBackActive'] as bool
      ..consecutivePasses = j['consecutivePasses'] as int
      ..lastFieldSuit =
          j['lastFieldSuit'] != null ? Suit.values[j['lastFieldSuit'] as int] : null
      ..passCount = j['passCount'] as int
      ..lastPlayedPlayerIndex = j['lastPlayedPlayerIndex'] as int
      ..pendingEffect = SpecialEffect.values[j['pendingEffect'] as int]
      ..pendingEffectCount = j['pendingEffectCount'] as int
      ..finishOrder = List<int>.from(j['finishOrder'] as List)
      ..foulOrder = List<int>.from(j['foulOrder'] as List)
      ..passedThisRound = Set<int>.from(j['passedThisRound'] as List)
      ..log = List<String>.from(j['log'] as List);
    return gs;
  }
}
