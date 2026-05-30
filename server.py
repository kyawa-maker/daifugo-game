"""
大富豪 オンライン対戦サーバー
Usage: python server.py [port]   (default: 8765)
       pip install websockets
"""

import asyncio
import websockets
import json
import random
import string
import sys
import os

# ── Data structures ───────────────────────────────────────────────────────────
# rooms[code] = {
#   'name':       str,        # human-readable room name
#   'password':   str,        # '' = no password
#   'players':    [ws, ...],
#   'names':      [str, ...],
#   'player_ids': [int, ...],  # seat 0-based
#   'max_players': int,
#   'host_ws':    ws,
#   'started':    bool,
# }
rooms: dict = {}
name_to_code: dict = {}  # room_name_lower -> code


# ── Helpers ───────────────────────────────────────────────────────────────────

def _gen_code() -> str:
    while True:
        code = ''.join(random.choices(string.ascii_uppercase, k=4))
        if code not in rooms:
            return code


async def _send(ws, msg: dict):
    try:
        await ws.send(json.dumps(msg, ensure_ascii=False))
    except Exception:
        pass


async def _broadcast(room_code: str, msg: dict, exclude=None):
    room = rooms.get(room_code)
    if not room:
        return
    for ws in room['players']:
        if ws is not exclude:
            await _send(ws, msg)


async def _broadcast_all(room_code: str, msg: dict):
    await _broadcast(room_code, msg)


def _player_list(room: dict) -> list:
    return [{'seat': s, 'name': n}
            for s, n in zip(room['player_ids'], room['names'])]


# ── Main handler ──────────────────────────────────────────────────────────────

async def handler(websocket):
    seat: int | None = None
    room_code: str | None = None

    try:
        async for raw in websocket:
            try:
                msg = json.loads(raw)
            except json.JSONDecodeError:
                continue

            mtype = msg.get('type', '')

            # ── Create room ──────────────────────────────────────────────
            if mtype == 'create_room':
                code       = _gen_code()
                pname      = msg.get('player_name', 'ホスト')
                room_name  = msg.get('room_name', '').strip() or f'{pname}のルーム'
                password   = msg.get('password', '').strip()
                max_p      = int(msg.get('max_players', 4))

                rooms[code] = {
                    'name':        room_name,
                    'password':    password,
                    'players':     [websocket],
                    'names':       [pname],
                    'player_ids':  [0],
                    'max_players': max_p,
                    'host_ws':     websocket,
                    'started':     False,
                }
                name_to_code[room_name.lower()] = code
                room_code = code
                seat = 0

                await _send(websocket, {
                    'type':         'room_created',
                    'room_code':    code,
                    'room_name':    room_name,
                    'has_password': bool(password),
                    'seat':         0,
                    'players':      _player_list(rooms[code]),
                })
                print(f'[{code}] "{room_name}" 作成 by {pname}  (最大{max_p}人)'
                      + ('  🔒' if password else ''))

            # ── Find room by name ────────────────────────────────────────
            elif mtype == 'find_room':
                search = msg.get('room_name', '').strip().lower()
                found_code = name_to_code.get(search)
                if found_code and found_code in rooms and not rooms[found_code]['started']:
                    r = rooms[found_code]
                    await _send(websocket, {
                        'type':         'room_found',
                        'room_code':    found_code,
                        'room_name':    r['name'],
                        'has_password': bool(r['password']),
                        'player_count': len(r['players']),
                        'max_players':  r['max_players'],
                    })
                else:
                    await _send(websocket, {
                        'type': 'error', 'message': 'ルームが見つかりません'})

            # ── List open rooms ──────────────────────────────────────────
            elif mtype == 'list_rooms':
                open_rooms = []
                for c, r in rooms.items():
                    if not r['started'] and len(r['players']) < r['max_players']:
                        open_rooms.append({
                            'room_code':    c,
                            'room_name':    r['name'],
                            'has_password': bool(r['password']),
                            'player_count': len(r['players']),
                            'max_players':  r['max_players'],
                        })
                await _send(websocket, {'type': 'room_list', 'rooms': open_rooms})

            # ── Join room ────────────────────────────────────────────────
            elif mtype == 'join_room':
                # Accept code OR room_name as identifier
                code = msg.get('room_code', '').upper().strip()
                if not code:
                    rname = msg.get('room_name', '').strip().lower()
                    code = name_to_code.get(rname, '')

                pname    = msg.get('player_name', 'ゲスト')
                password = msg.get('password', '').strip()

                if code not in rooms:
                    await _send(websocket, {'type': 'error', 'message': 'ルームが見つかりません'})
                    continue
                room = rooms[code]
                if room['started']:
                    await _send(websocket, {'type': 'error', 'message': 'ゲームはすでに開始されています'})
                    continue
                if len(room['players']) >= room['max_players']:
                    await _send(websocket, {'type': 'error', 'message': 'ルームが満員です'})
                    continue
                if room['password'] and room['password'] != password:
                    await _send(websocket, {'type': 'error', 'message': 'パスワードが違います'})
                    continue

                new_seat = len(room['players'])
                room['players'].append(websocket)
                room['names'].append(pname)
                room['player_ids'].append(new_seat)
                room_code = code
                seat = new_seat

                pl = _player_list(room)
                await _send(websocket, {
                    'type':        'room_joined',
                    'room_code':   code,
                    'room_name':   room['name'],
                    'seat':        new_seat,
                    'players':     pl,
                })
                await _broadcast(code, {
                    'type': 'player_joined', 'seat': new_seat,
                    'name': pname, 'players': pl,
                }, exclude=websocket)
                print(f'[{code}] "{room["name"]}"  {pname} (seat {new_seat}) 参加  '
                      f'({len(room["players"])}/{room["max_players"]}人)')

            # ── Start game ───────────────────────────────────────────────
            elif mtype == 'start_game':
                if room_code and room_code in rooms:
                    rooms[room_code]['started'] = True
                    await _broadcast_all(room_code, {
                        'type': 'game_started', 'data': msg.get('data'),
                    })
                    print(f'[{room_code}] "{rooms[room_code]["name"]}" ゲーム開始')

            # ── State update (host → all) ────────────────────────────────
            elif mtype == 'state_update':
                if room_code and room_code in rooms:
                    await _broadcast(room_code, {
                        'type': 'state_update', 'data': msg.get('data'),
                    }, exclude=websocket)

            # ── Player action (client → host) ────────────────────────────
            elif mtype == 'player_action':
                if room_code and room_code in rooms:
                    host_ws = rooms[room_code]['host_ws']
                    await _send(host_ws, {
                        'type': 'player_action',
                        'seat': seat, 'data': msg.get('data'),
                    })

            # ── Chat ─────────────────────────────────────────────────────
            elif mtype == 'chat':
                if room_code:
                    nm = rooms.get(room_code, {}).get('names', ['?'])[seat or 0]
                    await _broadcast_all(room_code, {
                        'type': 'chat', 'seat': seat,
                        'name': nm, 'message': msg.get('message', ''),
                    })

    except websockets.exceptions.ConnectionClosed:
        pass
    except Exception as e:
        print(f'エラー (seat {seat}): {e}')
    finally:
        if room_code and room_code in rooms:
            room = rooms[room_code]
            if websocket in room['players']:
                idx = room['players'].index(websocket)
                room['players'].pop(idx)
                room['names'].pop(idx)
                room['player_ids'].pop(idx)
                print(f'[{room_code}] seat {seat} 切断  残り {len(room["players"])}人')
                if room['players']:
                    if room['host_ws'] is websocket:
                        room['host_ws'] = room['players'][0]
                        await _send(room['players'][0], {'type': 'you_are_host'})
                    await _broadcast_all(room_code, {'type': 'player_left', 'seat': seat})
                else:
                    rname = room['name'].lower()
                    if name_to_code.get(rname) == room_code:
                        del name_to_code[rname]
                    del rooms[room_code]
                    print(f'[{room_code}] ルーム削除')


# ── Entry point ───────────────────────────────────────────────────────────────

async def main():
    # Render sets the PORT environment variable; fall back to sys.argv or 8765
    port = int(os.environ.get('PORT') or (sys.argv[1] if len(sys.argv) > 1 else 8765))
    host = '0.0.0.0'
    print(f'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━')
    print(f'  大富豪 オンラインサーバー')
    print(f'  ws://{host}:{port}')
    print(f'  Ctrl+C で停止')
    print(f'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━')
    # Render uses a reverse-proxy that handles SSL — the server listens on plain ws://
    async with websockets.serve(handler, host, port):
        await asyncio.Future()

if __name__ == '__main__':
    asyncio.run(main())
