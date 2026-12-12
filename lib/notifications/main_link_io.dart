// 앱이 (화면 뒤에라도) 살아 있으면 뒤 작업은 로그인 토큰을 건드리지 않고 앱에게 확인을 맡긴다.
// 왜: Supabase 의 refresh token 은 한 번 쓰면 바뀐다. 앱과 뒤 작업이 저마다 새로 받으면 앱이 들고 있던 것이 낡아 로그인이 풀릴 수 있다.
import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

const _name = 'hobbyatlas.main';

/// 앱 화면 쪽: 뒤 작업이 부르면 [onPing] 을 하고 끝났다고 알린다
void listenForBackground(Future<void> Function() onPing) {
  final port = ReceivePort('hobbyatlas main');
  IsolateNameServer.removePortNameMapping(_name); // 앱 화면을 다시 만든 경우 — 옛 이름은 죽은 포트
  IsolateNameServer.registerPortWithName(port.sendPort, _name);
  port.listen((m) async {
    if (m is! SendPort) return;
    m.send('here');
    try {
      await onPing();
    } finally {
      m.send('done');
    }
  });
}

/// 뒤 작업 쪽: 앱이 살아 있어 맡겼으면 true. 답이 없으면(앱이 꺼짐 · 죽은 포트) false
Future<bool> askMainIsolate() async {
  final main = IsolateNameServer.lookupPortByName(_name);
  if (main == null) return false;
  final reply = ReceivePort();
  final events = StreamIterator(reply);
  try {
    main.send(reply.sendPort);
    if (!await events.moveNext().timeout(const Duration(seconds: 4), onTimeout: () => false)) return false;
    // 끝날 때까지 기다린다 — 먼저 끝내면 안드로이드가 프로세스를 얼려 확인이 중간에 멈춘다
    await events.moveNext().timeout(const Duration(seconds: 60), onTimeout: () => false);
    return true;
  } finally {
    reply.close();
  }
}
