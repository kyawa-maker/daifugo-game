enum Suit { diamond, heart, club, spade }

enum CardValue {
  three,
  four,
  five,
  six,
  seven,
  eight,
  nine,
  ten,
  jack,
  queen,
  king,
  ace,
  two,
  joker,
}

class CardModel {
  final Suit? suit;
  final CardValue value;
  final bool isJoker;
  final int id; // unique id for duplicate cards (e.g. 2x spade3, 8x 7s, 4x jokers)

  const CardModel({
    required this.value,
    required this.id,
    this.suit,
    this.isJoker = false,
  });

  // Normal card strength order (3 weakest, 2 strongest, joker above all)
  int get baseStrength {
    if (isJoker) return 14;
    return value.index; // 0=3, 1=4, ... 12=2
  }

  String get displayName {
    if (isJoker) return 'JK';
    const names = ['3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A', '2'];
    return names[value.index];
  }

  String get suitSymbol {
    if (suit == null) return '';
    return ['♦', '♥', '♣', '♠'][suit!.index];
  }

  bool get isRed => suit == Suit.diamond || suit == Suit.heart;

  bool get isSpadeThree =>
      suit == Suit.spade && value == CardValue.three;

  // ── JSON serialisation ───────────────────────────────────────────────────
  Map<String, dynamic> toJson() => {
        'id': id,
        'value': value.index,
        'suit': suit?.index,
        'isJoker': isJoker,
      };

  factory CardModel.fromJson(Map<String, dynamic> j) => CardModel(
        id: j['id'] as int,
        value: CardValue.values[j['value'] as int],
        suit: j['suit'] != null ? Suit.values[j['suit'] as int] : null,
        isJoker: j['isJoker'] as bool,
      );

  @override
  String toString() => isJoker ? 'Joker' : '$suitSymbol$displayName';

  @override
  bool operator ==(Object other) =>
      other is CardModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

List<CardModel> buildDeck() {
  final cards = <CardModel>[];
  int id = 0;

  for (final suit in Suit.values) {
    for (final value in CardValue.values) {
      if (value == CardValue.joker) continue;

      // 7: 2 copies per suit (8 total)
      final copies = (value == CardValue.seven) ? 2 : 1;
      // Spade 3: 2 copies
      final isSpade3 = suit == Suit.spade && value == CardValue.three;
      final count = isSpade3 ? 2 : copies;

      for (int i = 0; i < count; i++) {
        cards.add(CardModel(value: value, suit: suit, id: id++));
      }
    }
  }

  // 4 Jokers
  for (int i = 0; i < 4; i++) {
    cards.add(CardModel(value: CardValue.joker, isJoker: true, id: id++));
  }

  return cards;
}
