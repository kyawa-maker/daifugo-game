import 'card_model.dart';

enum PlayerType { human, cpu }

enum CpuDifficulty { easy, normal, hard, expert }

extension CpuDifficultyLabel on CpuDifficulty {
  String get label {
    switch (this) {
      case CpuDifficulty.easy:   return '弱い';
      case CpuDifficulty.normal: return '普通';
      case CpuDifficulty.hard:   return '強い';
      case CpuDifficulty.expert: return '最強';
    }
  }
}

class Player {
  final int id;
  final String name;
  final PlayerType type;
  final CpuDifficulty cpuDifficulty;

  // Top row – still hidden (face-down)
  List<CardModel> faceDownCards;
  // Top row – flipped face-up, visible to all, still in their original positions
  List<CardModel> revealedTopCards;
  // Bottom row – always visible hand cards
  List<CardModel> handCards;

  bool isOut;

  Player({
    required this.id,
    required this.name,
    required this.type,
    this.cpuDifficulty = CpuDifficulty.normal,
    List<CardModel>? faceDownCards,
    List<CardModel>? handCards,
  })  : faceDownCards = faceDownCards ?? [],
        revealedTopCards = [],
        handCards = handCards ?? [],
        isOut = false;

  // Cards that can be chosen for a play
  List<CardModel> get playableCards => [...handCards, ...revealedTopCards];

  // All cards in possession (for count / finish check)
  List<CardModel> get allCards => [...handCards, ...faceDownCards, ...revealedTopCards];

  int get totalCardCount =>
      handCards.length + faceDownCards.length + revealedTopCards.length;

  bool get hasCards => totalCardCount > 0;

  // Flip one face-down card: it becomes visible in the top row (stays in place)
  CardModel? flipOneCard() {
    if (faceDownCards.isEmpty) return null;
    final card = faceDownCards.removeAt(0);
    revealedTopCards.add(card);
    return card;
  }

  void removeCards(List<CardModel> cards) {
    for (final c in cards) {
      handCards.remove(c);
      revealedTopCards.remove(c);
      faceDownCards.remove(c); // face-down cards can be given/discarded via 7渡し/10捨て
    }
  }

  void addCards(List<CardModel> cards) {
    handCards.addAll(cards);
  }

  // ── JSON serialisation ────────────────────────────────────────────────────
  /// [hideHand] = true for opponents: hide actual hand card values.
  Map<String, dynamic> toJson({bool hideHand = false}) => {
        'id': id,
        'name': name,
        'type': type.index,
        'cpuDifficulty': cpuDifficulty.index,
        'isOut': isOut,
        'handCount': handCards.length,
        'handCards': hideHand
            ? <Map<String, dynamic>>[]
            : handCards.map((c) => c.toJson()).toList(),
        'faceDownCount': faceDownCards.length,
        'revealedTopCards':
            revealedTopCards.map((c) => c.toJson()).toList(),
      };

  factory Player.fromJson(Map<String, dynamic> j) {
    final p = Player(
      id: j['id'] as int,
      name: j['name'] as String,
      type: PlayerType.values[j['type'] as int],
      cpuDifficulty: CpuDifficulty.values[j['cpuDifficulty'] as int],
    );
    p.isOut = j['isOut'] as bool;
    p.handCards = (j['handCards'] as List)
        .map((c) => CardModel.fromJson(c as Map<String, dynamic>))
        .toList();
    // faceDownCards reconstructed as placeholder nulls (count only for remotes)
    p.faceDownCards = List.generate(
        j['faceDownCount'] as int,
        (i) => const CardModel(value: CardValue.three, id: -999, isJoker: false));
    p.revealedTopCards = (j['revealedTopCards'] as List)
        .map((c) => CardModel.fromJson(c as Map<String, dynamic>))
        .toList();
    return p;
  }
}
