import 'dart:async';
import 'package:flutter/material.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../services/online_service.dart';
import '../services/persistence_service.dart';
import 'game_engine.dart';
import 'ai_engine.dart';

// ─── Game result record ───────────────────────────────────────────────────────
class GameResult {
  final int humanRank;   // 1 = 1st place (best)
  final int playerCount;
  GameResult({required this.humanRank, required this.playerCount});
}

class GameProvider extends ChangeNotifier {
  late GameState _state;
  late GameEngine _engine;
  late AiEngine _ai;
  Timer? _notifTimer;

  final _persistence = PersistenceService();

  String _nickname = 'あなた';
  String get nickname => _nickname;

  // ── Online multiplayer ─────────────────────────────────────────────────────
  OnlineService? _online;
  bool get isOnlineMode => _online != null;
  bool get isOnlineHost  => _online?.isHost ?? false;
  int  get myOnlineSeat  => _online?.myPlayerId ?? humanIndex;

  OnlineService? get onlineService => _online;

  // Room lobby state (before game starts)
  final List<Map<String, dynamic>> lobbyPlayers = [];
  String? get roomCode => _online?.roomCode;
  bool lobbyStarted = false;
  String? onlineError;

  /// Connect to server and prepare for online game.
  Future<bool> connectOnline(String serverUrl, String nickname) async {
    _online = OnlineService();
    await _online!.connect(serverUrl);
    if (_online!.status == OnlineStatus.error) {
      _online = null;
      return false;
    }
    _online!.messages.listen(_handleOnlineMessage);
    return true;
  }

  void createOnlineRoom(int maxPlayers,
      {String roomName = '', String password = ''}) {
    _online?.createRoom(
      playerName: _nickname,
      maxPlayers: maxPlayers,
      roomName: roomName,
      password: password,
    );
  }

  void joinOnlineRoom(String code, {String password = ''}) {
    _online?.joinRoom(
        playerName: _nickname, code: code, password: password);
  }

  void disconnectOnline() {
    _online?.dispose();
    _online = null;
    lobbyPlayers.clear();
    lobbyStarted = false;
    onlineError = null;
    notifyListeners();
  }

  void _handleOnlineMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String?;
    switch (type) {
      case 'room_created':
        _online!.roomCode  = msg['room_code'] as String;
        _online!.roomName  = msg['room_name'] as String?;
        _online!.myPlayerId = msg['seat'] as int;
        lobbyPlayers.clear();
        for (final p in (msg['players'] as List)) {
          lobbyPlayers.add(Map<String, dynamic>.from(p as Map));
        }
        notifyListeners();
        break;

      case 'room_joined':
        _online!.roomCode  = msg['room_code'] as String;
        _online!.roomName  = msg['room_name'] as String?;
        _online!.myPlayerId = msg['seat'] as int;
        _online!.isHost = false;
        lobbyPlayers.clear();
        for (final p in (msg['players'] as List)) {
          lobbyPlayers.add(Map<String, dynamic>.from(p as Map));
        }
        notifyListeners();
        break;

      case 'player_joined':
        lobbyPlayers.clear();
        for (final p in (msg['players'] as List)) {
          lobbyPlayers.add(Map<String, dynamic>.from(p as Map));
        }
        notifyListeners();
        break;

      case 'player_left':
        final seat = msg['seat'] as int;
        lobbyPlayers.removeWhere((p) => p['seat'] == seat);
        notifyListeners();
        break;

      case 'game_started':
        lobbyStarted = true;
        final data = msg['data'] as Map<String, dynamic>;
        _applyRemoteState(data);
        notifyListeners();
        break;

      case 'state_update':
        final data = msg['data'] as Map<String, dynamic>;
        _applyRemoteState(data);
        notifyListeners();
        break;

      case 'player_action':
        // Host receives action from remote player
        if (isOnlineHost) {
          _processRemoteAction(
            msg['seat'] as int,
            msg['data'] as Map<String, dynamic>,
          );
        }
        break;

      case 'error':
        onlineError = msg['message'] as String?;
        notifyListeners();
        break;

      case 'connection_error':
      case 'disconnected':
        onlineError = '接続が切れました';
        notifyListeners();
        break;
    }
  }

  /// Apply a serialised game state received from the host.
  void _applyRemoteState(Map<String, dynamic> json) {
    try {
      _state = GameState.fromJson(json);
      // Re-create engine (for host actions); clients only need state
      _engine = GameEngine(_state);
      _ai     = AiEngine(_engine);
      _resultRecorded = false;
    } catch (e) {
      // ignore parse errors
    }
  }

  /// Host processes an action sent by a remote (non-host) player.
  void _processRemoteAction(int seat, Map<String, dynamic> action) {
    if (seat < 0 || seat >= _state.players.length) return;
    final player = _state.players[seat];
    final atype = action['type'] as String?;

    switch (atype) {
      case 'play':
        final ids = List<int>.from(action['cardIds'] as List);
        final cards = player.playableCards.where((c) => ids.contains(c.id)).toList();
        if (cards.isEmpty || !_engine.canPlay(player, cards)) break;
        final effect = _engine.playCards(player, cards);
        _broadcastState();
        _handleEffectAfterRemotePlay(player, effect);
        break;
      case 'pass':
        _engine.pass(player);
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case 'seven_pass':
        final ids = List<int>.from(action['cardIds'] as List);
        final cards = player.playableCards.where((c) => ids.contains(c.id)).toList();
        _engine.resolveSevenPass(cards);
        _scheduleNotifClear();
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case 'ten_discard':
        final ids = List<int>.from(action['cardIds'] as List);
        final cards = player.playableCards.where((c) => ids.contains(c.id)).toList();
        _engine.resolveTenDiscard(cards);
        _scheduleNotifClear();
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
    }
    notifyListeners();
  }

  void _handleEffectAfterRemotePlay(Player player, SpecialEffect effect) {
    switch (effect) {
      case SpecialEffect.eightCut:
        _engine.resolveEightCut();
        _broadcastState();
        if (player.isOut) {
          _engine.advanceAfterEffect();
        }
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case SpecialEffect.spadeThreeCounter:
        _engine.resolveSpadeThreeCounter();
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case SpecialEffect.jBack:
        _engine.advanceAfterEffect();
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case SpecialEffect.none:
        _engine.advanceAfterEffect();
        _broadcastState();
        _scheduleCpuIfNeeded();
        break;
      case SpecialEffect.sevenPass:
      case SpecialEffect.tenDiscard:
        // Remote player needs to resolve; wait for their action
        _broadcastState();
        break;
    }
  }

  /// Broadcast current state to all remote players (host only).
  void _broadcastState() {
    if (!isOnlineHost || !isOnlineMode) return;
    final json = _state.toJson(humanIndex);
    _online!.broadcastState(json);
  }

  // ── Game history ──────────────────────────────────────────────────────────
  final List<GameResult> _gameHistory = [];
  bool _resultRecorded = false;
  List<GameResult> get gameHistory => List.unmodifiable(_gameHistory);

  /// Load persisted data on startup.
  Future<void> init() async {
    _nickname = await _persistence.loadNickname();
    final saved = await _persistence.loadHistory();
    _gameHistory.clear();
    for (final m in saved) {
      _gameHistory.add(
          GameResult(humanRank: m['humanRank']!, playerCount: m['playerCount']!));
    }
    notifyListeners();
  }

  /// Called once when the result screen is shown.
  void recordResult() {
    if (_resultRecorded) return;
    _resultRecorded = true;
    final rank = _state.finishOrder.indexOf(humanIndex);
    if (rank < 0) return;
    final result = GameResult(humanRank: rank + 1, playerCount: _state.players.length);
    _gameHistory.add(result);
    if (_gameHistory.length > 10) _gameHistory.removeAt(0);
    // Persist to storage
    _persistence.appendResult(result.humanRank, result.playerCount);
    notifyListeners();
  }

  void setNickname(String name) {
    _nickname = name.trim().isEmpty ? 'あなた' : name.trim();
    _persistence.saveNickname(_nickname); // persist
    notifyListeners();
  }

  final Set<CardModel> selectedCards = {};

  GameState get state => _state;
  GameEngine get engine => _engine;

  // Local games: humanIndex is always seat 0.
  // Online games: the actual human seat can be 0–3 depending on join order.
  static const int humanIndex = 0;
  int get activeHumanSeat => isOnlineMode ? (myOnlineSeat) : humanIndex;

  bool get isHumanTurn =>
      _state.currentPlayerIndex == activeHumanSeat &&
      _state.phase == GamePhase.playing &&
      _state.pendingEffect == SpecialEffect.none;

  bool get hasPendingEffect => _state.pendingEffect != SpecialEffect.none;

  void startGame(int playerCount, {List<CpuDifficulty>? cpuDifficulties}) {
    _notifTimer?.cancel();
    _resultRecorded = false;
    final players = <Player>[];
    players.add(Player(id: 0, name: _nickname, type: PlayerType.human));
    for (int i = 1; i < playerCount; i++) {
      final diff = (cpuDifficulties != null && i - 1 < cpuDifficulties.length)
          ? cpuDifficulties[i - 1]
          : CpuDifficulty.normal;
      players.add(Player(id: i, name: 'CPU $i', type: PlayerType.cpu, cpuDifficulty: diff));
    }

    _state = GameState(players: players);
    _engine = GameEngine(_state);
    _ai = AiEngine(_engine);

    _engine.dealCards(playerCount);
    selectedCards.clear();
    notifyListeners();

    // If first turn is CPU (local mode only), let them play
    if (!isOnlineMode && _state.currentPlayerIndex != humanIndex) {
      Future.delayed(const Duration(milliseconds: 800), _runCpuTurns);
    }
  }

  /// Start an online game as host — all seats are human players.
  void startOnlineGame() {
    if (!isOnlineHost || !isOnlineMode) return;
    _notifTimer?.cancel();
    _resultRecorded = false;

    final players = <Player>[];
    for (int i = 0; i < lobbyPlayers.length; i++) {
      final name = i == 0
          ? _nickname
          : (lobbyPlayers[i]['name'] as String? ?? 'Player ${i + 1}');
      players.add(Player(id: i, name: name, type: PlayerType.human));
    }

    _state = GameState(players: players);
    _engine = GameEngine(_state);
    _ai = AiEngine(_engine);

    _engine.dealCards(players.length);
    selectedCards.clear();

    // Send each player their personalised state
    final json = _state.toJson(humanIndex);
    _online!.broadcastStartGame(json);
    lobbyStarted = true;
    notifyListeners();
  }

  // ─── Notification clearing ───────────────────────────────────────────────

  void _scheduleNotifClear() {
    _notifTimer?.cancel();
    _notifTimer = Timer(const Duration(seconds: 3), _clearNotifications);
  }

  void _clearNotifications() {
    _state.sevenPassReceivedCards = null;
    _state.sevenPassToPlayerId = null;
    _state.sevenPassFromName = null;
    _state.tenDiscardCards = null;
    _state.tenDiscardByName = null;
    notifyListeners();
  }

  // ─── Human actions ───────────────────────────────────────────────────────

  void toggleCard(CardModel card) {
    final isHumanEffect = _state.currentPlayerIndex == humanIndex &&
        (_state.pendingEffect == SpecialEffect.tenDiscard ||
         _state.pendingEffect == SpecialEffect.sevenPass);
    if (!isHumanTurn && !isHumanEffect) return;
    if (selectedCards.contains(card)) {
      selectedCards.remove(card);
    } else {
      selectedCards.add(card);
    }
    notifyListeners();
  }

  void humanPlay() {
    if (!isHumanTurn) return;
    final cards = selectedCards.toList();

    // ── Online non-host: send action to host via server ──────────────────
    if (isOnlineMode && !isOnlineHost) {
      _online!.sendAction({
        'type': 'play',
        'cardIds': cards.map((c) => c.id).toList(),
      });
      selectedCards.clear();
      notifyListeners();
      return;
    }

    // ── Local / host ─────────────────────────────────────────────────────
    final seat = activeHumanSeat;
    if (!_engine.canPlay(_state.players[seat], cards)) return;

    final effect = _engine.playCards(_state.players[seat], cards);
    selectedCards.clear();
    _broadcastState();
    notifyListeners();
    _handleEffectForHuman(effect);
  }

  void humanPass() {
    if (!isHumanTurn) return;

    if (isOnlineMode && !isOnlineHost) {
      _online!.sendAction({'type': 'pass'});
      selectedCards.clear();
      notifyListeners();
      return;
    }

    _engine.pass(_state.players[activeHumanSeat]);
    selectedCards.clear();
    _broadcastState();
    notifyListeners();
    _scheduleCpuIfNeeded();
  }

  void _handleEffectForHuman(SpecialEffect effect) {
    final seat = activeHumanSeat;
    switch (effect) {
      case SpecialEffect.eightCut:
        _engine.resolveEightCut();
        _broadcastState();
        notifyListeners();
        if (_state.players[seat].isOut) {
          _engine.advanceAfterEffect();
          _broadcastState();
          notifyListeners();
          _scheduleCpuIfNeeded();
        }
        break;
      case SpecialEffect.spadeThreeCounter:
        _engine.resolveSpadeThreeCounter();
        _broadcastState();
        notifyListeners();
        if (_state.players[seat].isOut) {
          _engine.advanceAfterEffect();
          _broadcastState();
          notifyListeners();
          _scheduleCpuIfNeeded();
        }
        break;
      case SpecialEffect.sevenPass:
        _resolveShortfallOrShowUi(SpecialEffect.sevenPass);
        break;
      case SpecialEffect.tenDiscard:
        _resolveShortfallOrShowUi(SpecialEffect.tenDiscard);
        break;
      case SpecialEffect.jBack:
        _engine.advanceAfterEffect();
        notifyListeners();
        _scheduleCpuIfNeeded();
        break;
      case SpecialEffect.none:
        _engine.advanceAfterEffect();
        notifyListeners();
        _scheduleCpuIfNeeded();
        break;
    }
  }

  // If the human doesn't have enough cards (including face-down), auto-resolve.
  // Otherwise show the selection UI (face-down cards are also selectable).
  void _resolveShortfallOrShowUi(SpecialEffect effect) {
    final human = _state.players[activeHumanSeat];
    final available = human.totalCardCount; // includes face-down
    if (available < _state.pendingEffectCount) {
      // Auto-give/discard all cards (playable + face-down)
      final cards = [
        ...human.handCards,
        ...human.revealedTopCards,
        ...human.faceDownCards,
      ];
      if (effect == SpecialEffect.sevenPass) {
        _engine.resolveSevenPass(cards);
        _scheduleNotifClear();
      } else {
        _engine.resolveTenDiscard(cards);
        _scheduleNotifClear();
      }
      selectedCards.clear();
      notifyListeners();
      _scheduleCpuIfNeeded();
    } else {
      notifyListeners();
    }
  }

  /// Human selects cards for 7-pass (face-down cards allowed)
  void humanResolveSevenPass() {
    final seat  = activeHumanSeat;
    final human = _state.players[seat];
    final needed = human.totalCardCount < _state.pendingEffectCount
        ? human.totalCardCount
        : _state.pendingEffectCount;
    if (selectedCards.length != needed) return;

    if (isOnlineMode && !isOnlineHost) {
      _online!.sendAction({
        'type': 'seven_pass',
        'cardIds': selectedCards.map((c) => c.id).toList(),
      });
      selectedCards.clear();
      notifyListeners();
      return;
    }

    _engine.resolveSevenPass(selectedCards.toList());
    _scheduleNotifClear();
    _broadcastState();
    selectedCards.clear();
    notifyListeners();
    _scheduleCpuIfNeeded();
  }

  /// Human selects cards for 10-discard (face-down cards allowed)
  void humanResolveTenDiscard() {
    final seat  = activeHumanSeat;
    final human = _state.players[seat];
    final needed = human.totalCardCount < _state.pendingEffectCount
        ? human.totalCardCount
        : _state.pendingEffectCount;
    if (selectedCards.length != needed) return;

    if (isOnlineMode && !isOnlineHost) {
      _online!.sendAction({
        'type': 'ten_discard',
        'cardIds': selectedCards.map((c) => c.id).toList(),
      });
      selectedCards.clear();
      notifyListeners();
      return;
    }

    _engine.resolveTenDiscard(selectedCards.toList());
    _scheduleNotifClear();
    _broadcastState();
    selectedCards.clear();
    notifyListeners();
    _scheduleCpuIfNeeded();
  }

  // ─── CPU logic ───────────────────────────────────────────────────────────

  void _scheduleCpuIfNeeded() {
    if (_state.phase != GamePhase.playing) return;
    // In online mode: no CPU turns — all players are human
    if (isOnlineMode) return;
    if (_state.currentPlayerIndex == activeHumanSeat) return;
    Future.delayed(const Duration(milliseconds: 900), _runCpuTurns);
  }

  void _runCpuTurns() {
    if (_state.phase != GamePhase.playing) return;
    if (_state.currentPlayerIndex == activeHumanSeat) return;
    if (_state.pendingEffect != SpecialEffect.none) {
      _resolveCpuEffect();
      return;
    }

    final cpu = _state.currentPlayer;
    final cards = _ai.decidePlay(cpu);

    if (cards.isEmpty) {
      _engine.pass(cpu);
      notifyListeners();
      _scheduleCpuIfNeeded();
      return;
    }

    final effect = _engine.playCards(cpu, cards);
    notifyListeners();

    if (effect == SpecialEffect.eightCut ||
        effect == SpecialEffect.spadeThreeCounter) {
      if (effect == SpecialEffect.eightCut) {
        _engine.resolveEightCut();
      } else {
        _engine.resolveSpadeThreeCounter();
      }
      notifyListeners();
      if (cpu.isOut) {
        _engine.advanceAfterEffect();
        notifyListeners();
        if (_state.phase == GamePhase.playing &&
            _state.currentPlayerIndex != activeHumanSeat) {
          Future.delayed(const Duration(milliseconds: 900), _runCpuTurns);
        }
      } else {
        Future.delayed(const Duration(milliseconds: 900), _runCpuTurns);
      }
      return;
    }

    if (_state.pendingEffect != SpecialEffect.none) {
      Future.delayed(const Duration(milliseconds: 600), _resolveCpuEffect);
      return;
    }

    _engine.advanceAfterEffect();
    notifyListeners();

    if (_state.phase != GamePhase.playing) return;

    if (_state.currentPlayerIndex != humanIndex) {
      Future.delayed(const Duration(milliseconds: 900), _runCpuTurns);
    }
  }

  void _resolveCpuEffect() {
    final cpu = _state.currentPlayer;
    switch (_state.pendingEffect) {
      case SpecialEffect.sevenPass:
        final cards = _ai.decideSevenPass(cpu, _state.pendingEffectCount);
        _engine.resolveSevenPass(cards);
        _scheduleNotifClear();
        break;
      case SpecialEffect.tenDiscard:
        final cards = _ai.decideTenDiscard(cpu, _state.pendingEffectCount);
        _engine.resolveTenDiscard(cards);
        _scheduleNotifClear();
        break;
      case SpecialEffect.jBack:
        _engine.advanceAfterEffect();
        break;
      case SpecialEffect.eightCut:
        _engine.resolveEightCut();
        break;
      case SpecialEffect.spadeThreeCounter:
        _engine.resolveSpadeThreeCounter();
        break;
      default:
        _engine.advanceAfterEffect();
    }
    notifyListeners();

    if (_state.currentPlayerIndex != activeHumanSeat &&
        _state.phase == GamePhase.playing) {
      Future.delayed(const Duration(milliseconds: 900), _runCpuTurns);
    }
    _broadcastState();
  }

  bool get canHumanPlay =>
      isHumanTurn &&
      selectedCards.isNotEmpty &&
      _engine.canPlay(_state.players[activeHumanSeat], selectedCards.toList());

  /// Cards that can participate in at least one valid play from the current
  /// selection state. When no cards are selected, all cards in any valid play
  /// are returned. When cards are already selected, only cards that can extend
  /// that selection into a valid play are returned.
  /// Returns empty set when it is not the human's turn.
  Set<CardModel> get humanValidCards {
    if (!isHumanTurn) return const {};
    final human = _state.players[activeHumanSeat];
    final allPlays = _engine.validPlays(human);
    if (selectedCards.isEmpty) {
      return allPlays.expand((p) => p).toSet();
    }
    final sel = selectedCards.toList();
    return allPlays
        .where((p) => sel.every(p.contains))
        .expand((p) => p)
        .toSet();
  }
}
