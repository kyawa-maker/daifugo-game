import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../engine/game_provider.dart';
import 'game_screen.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

enum _Panel { connect, create, join, lobby }

class _RoomScreenState extends State<RoomScreen> with SingleTickerProviderStateMixin {
  // Render デプロイ後は wss://your-app.onrender.com に変更してください
  static const _defaultServer = 'wss://daifugo-server.onrender.com';

  final _serverCtrl   = TextEditingController(text: _defaultServer);
  final _roomNameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _searchCtrl   = TextEditingController();
  final _codeCtrl     = TextEditingController();

  _Panel _panel = _Panel.connect;
  bool   _connecting     = false;
  bool   _pwdObscure     = true;
  bool   _joinByCode     = true; // toggle: code vs name
  int    _maxPlayers     = 3;

  // Open rooms fetched from server
  List<Map<String, dynamic>> _openRooms = [];
  bool _loadingRooms = false;

  // Found room info (after name search)
  Map<String, dynamic>? _foundRoom;
  bool _foundNeedsPwd = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GameProvider>().onlineService?.messages.listen(_onMsg);
    });
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _roomNameCtrl.dispose();
    _passwordCtrl.dispose();
    _searchCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  // ── Message handler ────────────────────────────────────────────────────────

  void _onMsg(Map<String, dynamic> msg) {
    if (!mounted) return;
    final t = msg['type'] as String?;

    switch (t) {
      case 'room_created':
      case 'room_joined':
        setState(() => _panel = _Panel.lobby);
        break;

      case 'player_joined':
        setState(() {}); // refresh lobby
        break;

      case 'room_found':
        setState(() {
          _foundRoom    = msg;
          _foundNeedsPwd = msg['has_password'] as bool? ?? false;
        });
        break;

      case 'room_list':
        setState(() {
          _openRooms    = (msg['rooms'] as List)
              .map((r) => Map<String, dynamic>.from(r as Map))
              .toList();
          _loadingRooms = false;
        });
        break;

      case 'game_started':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const GameScreen()),
        );
        break;

      case 'error':
        _snack(msg['message'] as String? ?? 'エラーが発生しました',
            isError: true);
        break;

      case 'connection_error':
      case 'disconnected':
        _snack('接続が切れました', isError: true);
        setState(() { _panel = _Panel.connect; _connecting = false; });
        break;
    }
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _connect() async {
    setState(() => _connecting = true);
    final gp = context.read<GameProvider>();
    final ok = await gp.connectOnline(_serverCtrl.text.trim(), gp.nickname);
    if (!mounted) return;
    if (ok) {
      setState(() { _connecting = false; _panel = _Panel.join; });
      _fetchRooms();
    } else {
      setState(() => _connecting = false);
      _snack('接続できませんでした', isError: true);
    }
    // (Re-)register listener after connect
    gp.onlineService?.messages.listen(_onMsg);
  }

  void _fetchRooms() {
    setState(() => _loadingRooms = true);
    context.read<GameProvider>().onlineService?.listRooms();
  }

  void _createRoom() {
    final gp = context.read<GameProvider>();
    gp.onlineService?.createRoom(
      playerName: gp.nickname,
      maxPlayers: _maxPlayers,
      roomName:   _roomNameCtrl.text.trim().isEmpty
          ? '${gp.nickname}のルーム'
          : _roomNameCtrl.text.trim(),
      password:   _passwordCtrl.text.trim(),
    );
    // roomCode / panel updated via _onMsg('room_created')
  }

  void _joinByCodeOrName() {
    if (_joinByCode) {
      final code = _codeCtrl.text.trim().toUpperCase();
      if (code.length != 4) { _snack('4文字のコードを入力してください', isError: true); return; }
      _doJoin(code: code);
    } else {
      if (_foundRoom == null) { _snack('ルームを検索してください', isError: true); return; }
      _doJoin(code: _foundRoom!['room_code'] as String? ?? '');
    }
  }

  void _doJoin({required String code, String? password}) {
    final pwd = password ?? (_foundNeedsPwd ? _passwordCtrl.text.trim() : '');
    context.read<GameProvider>().onlineService?.joinRoom(
      playerName: context.read<GameProvider>().nickname,
      code:       code,
      password:   pwd,
    );
  }

  void _startGame() => context.read<GameProvider>().startOnlineGame();

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: const TextStyle(color: Colors.white, fontFamily: 'Cinzel')),
      backgroundColor: isError ? Colors.red.shade800 : AppTheme.bgMid,
      duration: const Duration(seconds: 3),
    ));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(
              child: CustomPaint(painter: AppCornerPainter())),
          SafeArea(
            child: Column(
              children: [
                _topBar(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Container(height: 1,
                      decoration: const BoxDecoration(
                          gradient: AppTheme.goldGradient)),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                    child: Consumer<GameProvider>(
                      builder: (_, gp, __) => _buildPanel(gp),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    final titles = {
      _Panel.connect: 'サーバー接続',
      _Panel.create:  'ルームを作る',
      _Panel.join:    'ルームに参加',
      _Panel.lobby:   'ロビー',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios,
                color: AppTheme.gold, size: 20),
            onPressed: () {
              if (_panel == _Panel.create || _panel == _Panel.join) {
                setState(() => _panel = _Panel.join);
              } else if (_panel == _Panel.lobby) {
                context.read<GameProvider>().disconnectOnline();
                setState(() { _panel = _Panel.connect; });
              } else {
                context.read<GameProvider>().disconnectOnline();
                Navigator.pop(context);
              }
            },
          ),
          Expanded(
            child: Text(titles[_panel] ?? 'オンライン対戦',
                textAlign: TextAlign.center,
                style: AppTheme.cinzel(
                    fontSize: 20, color: AppTheme.gold,
                    fontWeight: FontWeight.bold, letterSpacing: 2)),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildPanel(GameProvider gp) {
    switch (_panel) {
      case _Panel.connect: return _connectPanel();
      case _Panel.create:  return _createPanel(gp);
      case _Panel.join:    return _joinPanel(gp);
      case _Panel.lobby:   return _lobbyPanel(gp);
    }
  }

  // ── Connect panel ──────────────────────────────────────────────────────────

  Widget _connectPanel() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('サーバー URL'),
          const SizedBox(height: 6),
          TextField(
            controller: _serverCtrl,
            style: AppTheme.cinzel(fontSize: 13, color: Colors.white),
            cursorColor: AppTheme.gold,
            decoration: _inputDeco('ws://サーバーアドレス:8765'),
          ),
          const SizedBox(height: 8),
          const Text(
            '• Render公開サーバー: wss://daifugo-server.onrender.com\n'
            '• 同じWi-Fi: ws://ホストのIPアドレス:8765\n'
            '• ローカルテスト: ws://localhost:8765',
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.6),
          ),
          const SizedBox(height: 28),
          _goldBtn(
            _connecting ? '接続中...' : '接続する',
            _connecting ? null : _connect,
          ),
        ],
      );

  // ── Create panel ───────────────────────────────────────────────────────────

  Widget _createPanel(GameProvider gp) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('ルーム名'),
          const SizedBox(height: 6),
          TextField(
            controller: _roomNameCtrl,
            style: AppTheme.cinzel(fontSize: 14, color: Colors.white),
            cursorColor: AppTheme.gold,
            decoration: _inputDeco('${gp.nickname}のルーム'),
          ),
          const SizedBox(height: 18),
          _label('パスワード（空白 = 公開ルーム）'),
          const SizedBox(height: 6),
          TextField(
            controller: _passwordCtrl,
            obscureText: _pwdObscure,
            style: AppTheme.cinzel(fontSize: 14, color: Colors.white),
            cursorColor: AppTheme.gold,
            decoration: _inputDeco('省略可能').copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _pwdObscure ? Icons.visibility_off : Icons.visibility,
                  color: AppTheme.goldDim, size: 20),
                onPressed: () => setState(() => _pwdObscure = !_pwdObscure),
              ),
            ),
          ),
          const SizedBox(height: 22),
          _label('プレイヤー数'),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [2, 3, 4].map((n) {
              final sel = n == _maxPlayers;
              return GestureDetector(
                onTap: () => setState(() => _maxPlayers = n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sel
                        ? AppTheme.gold.withValues(alpha: 0.15)
                        : Colors.transparent,
                    border: Border.all(
                        color: sel ? AppTheme.gold : Colors.white24,
                        width: sel ? 2 : 1),
                  ),
                  child: Center(
                    child: Text('$n人',
                        style: AppTheme.cinzel(
                            fontSize: 15,
                            color: sel ? AppTheme.gold : Colors.white38,
                            fontWeight:
                                sel ? FontWeight.bold : FontWeight.normal)),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 28),
          _goldBtn('ルームを作成', _createRoom),
        ],
      );

  // ── Join panel ─────────────────────────────────────────────────────────────

  Widget _joinPanel(GameProvider gp) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Tab: Code vs Name ───────────────────────────────────────
          Row(
            children: [
              Expanded(child: _tab('コードで参加', _joinByCode,
                  () => setState(() { _joinByCode = true; _foundRoom = null; }))),
              const SizedBox(width: 8),
              Expanded(child: _tab('名前で参加', !_joinByCode,
                  () => setState(() { _joinByCode = false; _fetchRooms(); }))),
            ],
          ),
          const SizedBox(height: 20),

          if (_joinByCode) ..._codePanel()
          else              ..._namePanel(gp),

          const SizedBox(height: 14),
          // Password (for found room that needs one)
          if (!_joinByCode && _foundRoom != null && _foundNeedsPwd) ...[
            _label('パスワード'),
            const SizedBox(height: 6),
            TextField(
              controller: _passwordCtrl,
              obscureText: _pwdObscure,
              style: AppTheme.cinzel(fontSize: 14, color: Colors.white),
              cursorColor: AppTheme.gold,
              decoration: _inputDeco('パスワードを入力').copyWith(
                suffixIcon: IconButton(
                  icon: Icon(
                    _pwdObscure ? Icons.visibility_off : Icons.visibility,
                    color: AppTheme.goldDim, size: 20),
                  onPressed: () =>
                      setState(() => _pwdObscure = !_pwdObscure),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          _goldBtn('参加する', _joinByCodeOrName),

          const SizedBox(height: 24),
          Divider(color: AppTheme.goldDim.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('公開ルーム一覧',
                  style: AppTheme.cinzel(
                      fontSize: 13, color: Colors.white70)),
              if (_loadingRooms)
                const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(
                      color: AppTheme.gold, strokeWidth: 2))
              else
                GestureDetector(
                  onTap: _fetchRooms,
                  child: const Icon(Icons.refresh,
                      color: AppTheme.gold, size: 18)),
            ],
          ),
          const SizedBox(height: 8),
          ..._openRoomsList(gp),

          const SizedBox(height: 24),
          _outlineBtn('ルームを作る', () {
            _passwordCtrl.clear();
            setState(() => _panel = _Panel.create);
          }),
        ],
      );

  List<Widget> _codePanel() => [
        _label('4文字コード'),
        const SizedBox(height: 6),
        TextField(
          controller: _codeCtrl,
          maxLength: 4,
          textCapitalization: TextCapitalization.characters,
          textAlign: TextAlign.center,
          style: AppTheme.cinzel(
              fontSize: 26, color: AppTheme.gold, letterSpacing: 8),
          cursorColor: AppTheme.gold,
          decoration: _inputDeco('XXXX').copyWith(counterText: ''),
        ),
      ];

  List<Widget> _namePanel(GameProvider gp) => [
        _label('ルーム名で検索'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                style: AppTheme.cinzel(fontSize: 13, color: Colors.white),
                cursorColor: AppTheme.gold,
                decoration: _inputDeco('ルーム名を入力'),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                setState(() => _foundRoom = null);
                gp.onlineService?.findRoomByName(_searchCtrl.text.trim());
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.gold),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.search,
                    color: AppTheme.gold, size: 20),
              ),
            ),
          ],
        ),
        if (_foundRoom != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.gold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.gold),
            ),
            child: Row(
              children: [
                Icon(
                  _foundNeedsPwd ? Icons.lock : Icons.lock_open,
                  color: AppTheme.gold, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_foundRoom!['room_name'] as String? ?? '',
                          style: AppTheme.cinzel(
                              fontSize: 14, color: AppTheme.gold,
                              fontWeight: FontWeight.bold)),
                      Text(
                          '${_foundRoom!["player_count"]}/${_foundRoom!["max_players"]}人',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ];

  List<Widget> _openRoomsList(GameProvider gp) {
    if (_openRooms.isEmpty && !_loadingRooms) {
      return [
        Center(
          child: Text('公開ルームなし',
              style: AppTheme.cinzel(fontSize: 11, color: Colors.white38)),
        ),
      ];
    }
    return _openRooms.map((r) {
      final hasPwd  = r['has_password'] as bool? ?? false;
      final count   = r['player_count'] as int? ?? 0;
      final maxP    = r['max_players'] as int? ?? 4;
      final code    = r['room_code'] as String? ?? '';
      final rname   = r['room_name'] as String? ?? code;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: GestureDetector(
          onTap: () {
            if (hasPwd) {
              _searchCtrl.text = rname;
              setState(() {
                _joinByCode    = false;
                _foundRoom     = r;
                _foundNeedsPwd = true;
              });
            } else {
              _doJoin(code: code);
            }
          },
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Icon(
                  hasPwd ? Icons.lock : Icons.lock_open,
                  color: hasPwd ? Colors.orange : Colors.green,
                  size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(rname,
                      style: AppTheme.cinzel(
                          fontSize: 13, color: Colors.white70)),
                ),
                Text('$count/$maxP',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 11)),
                const SizedBox(width: 8),
                Text(code,
                    style: AppTheme.cinzel(
                        fontSize: 11, color: AppTheme.goldDim)),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  // ── Lobby panel ────────────────────────────────────────────────────────────

  Widget _lobbyPanel(GameProvider gp) {
    final code    = gp.roomCode ?? '----';
    final rname   = gp.onlineService?.roomName ?? '';
    final players = gp.lobbyPlayers;
    final canStart = gp.isOnlineHost && players.length >= 2;

    return Column(
      children: [
        // Room name
        if (rname.isNotEmpty) ...[
          Text(rname,
              style: AppTheme.cinzel(
                  fontSize: 20, color: AppTheme.gold,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
        ],
        // Code chip (tap to copy)
        GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: code));
            _snack('コードをコピーしました');
          },
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.gold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.gold, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(code,
                    style: AppTheme.cinzel(
                        fontSize: 28, color: AppTheme.gold,
                        fontWeight: FontWeight.bold, letterSpacing: 8)),
                const SizedBox(width: 8),
                const Icon(Icons.copy, color: AppTheme.gold, size: 14),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text('コードを共有してほかのプレイヤーを招待',
            style: AppTheme.cinzel(fontSize: 10, color: Colors.white38)),
        const SizedBox(height: 20),

        // Player list
        Text('参加者 ${players.length}人',
            style: AppTheme.cinzel(fontSize: 13, color: Colors.white70)),
        const SizedBox(height: 8),
        ...players.map((p) {
          final seat = p['seat'] as int? ?? 0;
          final isMe = seat == gp.myOnlineSeat;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isMe
                    ? AppTheme.gold.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isMe ? AppTheme.gold : Colors.white12),
              ),
              child: Row(
                children: [
                  Icon(Icons.person,
                      color: isMe ? AppTheme.gold : Colors.white38,
                      size: 14),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(p['name'] as String? ?? '?',
                        style: AppTheme.cinzel(
                            fontSize: 13,
                            color: isMe
                                ? AppTheme.gold
                                : Colors.white70)),
                  ),
                  if (seat == 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.goldDim,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('ホスト',
                          style: TextStyle(
                              color: Colors.black87, fontSize: 9)),
                    ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 24),

        if (gp.isOnlineHost)
          _goldBtn(canStart ? 'ゲーム開始' : '参加者を待っています...',
              canStart ? _startGame : null)
        else ...[
          Text('ホストのゲーム開始を待っています',
              style: AppTheme.cinzel(fontSize: 12, color: Colors.white38)),
          const SizedBox(height: 12),
          const SizedBox(
            width: 24, height: 24,
            child: CircularProgressIndicator(
                color: AppTheme.gold, strokeWidth: 2)),
        ],
      ],
    );
  }

  // ── UI helpers ─────────────────────────────────────────────────────────────

  Widget _tab(String label, bool active, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppTheme.gold.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: active ? AppTheme.gold : Colors.white12,
                width: active ? 1.5 : 1),
          ),
          child: Center(
            child: Text(label,
                style: AppTheme.cinzel(
                    fontSize: 12,
                    color: active ? AppTheme.gold : Colors.white38,
                    fontWeight:
                        active ? FontWeight.bold : FontWeight.normal,
                    letterSpacing: 0.5)),
          ),
        ),
      );

  Widget _label(String t) => Text(t,
      style: AppTheme.cinzel(
          fontSize: 12,
          color: AppTheme.gold.withValues(alpha: 0.7),
          letterSpacing: 1));

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: AppTheme.cinzel(fontSize: 12, color: Colors.white24),
        enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppTheme.goldDim, width: 1.2)),
        focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppTheme.gold, width: 2)),
      );

  Widget _goldBtn(String label, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: onTap == null ? 0.35 : 1.0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 52,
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
              boxShadow: onTap != null
                  ? [
                      BoxShadow(
                          color: AppTheme.gold.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 3))
                    ]
                  : null,
            ),
            child: Center(
              child: Text(label,
                  style: AppTheme.cinzel(
                      fontSize: 15,
                      color: const Color(0xFF08080F),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1)),
            ),
          ),
        ),
      );

  Widget _outlineBtn(String label, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppTheme.gold, width: 1.4),
          ),
          child: Center(
            child: Text(label,
                style: AppTheme.cinzel(
                    fontSize: 15, color: AppTheme.gold, letterSpacing: 1)),
          ),
        ),
      );
}
