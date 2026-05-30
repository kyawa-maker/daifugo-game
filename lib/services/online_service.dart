import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

enum OnlineStatus { disconnected, connecting, connected, error }

/// Manages the WebSocket connection for online multiplayer.
class OnlineService {
  WebSocketChannel? _channel;
  final _ctrl = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get messages => _ctrl.stream;
  OnlineStatus status = OnlineStatus.disconnected;

  String? roomCode;
  String? roomName;
  int?    myPlayerId;
  bool    isHost = false;

  // ── Connect ───────────────────────────────────────────────────────────────

  Future<void> connect(String serverUrl) async {
    status = OnlineStatus.connecting;
    try {
      _channel = WebSocketChannel.connect(Uri.parse(serverUrl));
      _channel!.stream.listen(
        (data) {
          try {
            final msg = jsonDecode(data as String) as Map<String, dynamic>;
            _ctrl.add(msg);
          } catch (_) {}
        },
        onError: (_) {
          status = OnlineStatus.error;
          _ctrl.add({'type': 'connection_error'});
        },
        onDone: () {
          status = OnlineStatus.disconnected;
          _ctrl.add({'type': 'disconnected'});
        },
      );
      status = OnlineStatus.connected;
    } catch (e) {
      status = OnlineStatus.error;
      _ctrl.add({'type': 'connection_error', 'message': e.toString()});
    }
  }

  void _send(Map<String, dynamic> msg) {
    if (_channel != null && status == OnlineStatus.connected) {
      _channel!.sink.add(jsonEncode(msg));
    }
  }

  // ── Room management ───────────────────────────────────────────────────────

  void createRoom({
    required String playerName,
    required int maxPlayers,
    String roomName = '',
    String password = '',
  }) {
    isHost = true;
    myPlayerId = 0;
    _send({
      'type':        'create_room',
      'player_name': playerName,
      'room_name':   roomName.trim(),
      'password':    password.trim(),
      'max_players': maxPlayers,
    });
  }

  void joinRoom({
    required String playerName,
    String code = '',
    String roomNameSearch = '',
    String password = '',
  }) {
    isHost = false;
    _send({
      'type':        'join_room',
      'player_name': playerName,
      'room_code':   code.toUpperCase(),
      'room_name':   roomNameSearch,
      'password':    password.trim(),
    });
  }

  void findRoomByName(String name) {
    _send({'type': 'find_room', 'room_name': name.trim()});
  }

  void listRooms() {
    _send({'type': 'list_rooms'});
  }

  // ── Game state ────────────────────────────────────────────────────────────

  void broadcastState(Map<String, dynamic> stateJson) {
    _send({'type': 'state_update', 'data': stateJson});
  }

  void broadcastStartGame(Map<String, dynamic> stateJson) {
    _send({'type': 'start_game', 'data': stateJson});
  }

  void sendAction(Map<String, dynamic> action) {
    _send({'type': 'player_action', 'data': action});
  }

  void sendChat(String message) {
    _send({'type': 'chat', 'message': message});
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  void dispose() {
    _channel?.sink.close();
    _ctrl.close();
    status    = OnlineStatus.disconnected;
    roomCode  = null;
    roomName  = null;
    myPlayerId = null;
    isHost    = false;
  }
}
