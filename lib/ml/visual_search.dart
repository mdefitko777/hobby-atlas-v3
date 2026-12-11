// 생김새로 찾기 (E-18) — 사진 속 물건과 생김새가 비슷한 상품을 기기 안에서 고른다. 사진은 밖으로 나가지 않는다.
// 모델: SigLIP2 ViT-B/32-256 그림 부분 (Google, Apache-2.0) · int8 가중치 LiteRT 파일 (약 95 MB). 안내 파일의 default 가
// 다른 모델(B/16 등)로 옮기면 묻고 받는다 (lib/ml/visual_manifest.dart).
// 표: 상품 공식 그림마다 벡터 하나 (약 10 MB, Gunpula 가 매일 같은 모델로 만들고 바뀐 줄이 있을 때만 올린다)
// 둘 다 처음 쓸 때 한 번 내려받는다 (설치 파일에는 실행기 tflite_flutter 만 들어 있다).
// 안드로이드: 기기 안 LiteRT / 웹(미리보기) · 테스트: 지원 안 함 → 화면이 이 칸을 숨긴다
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../widgets/feedback.dart' show errorText;
import '../logic/photo_crop.dart';
import 'visual_engine_io.dart' if (dart.library.js_interop) 'visual_engine_web.dart' as impl;
import 'visual_index.dart';

export 'visual_index.dart' show VisualHit;

/// Gunpula release `imgsim` 의 옛 안내 파일 (schema 1: 모델 하나 · 표 하나) — 새 안내가 아직 없을 때
const visualManifestUrl = 'https://github.com/mdefitko777/Gunpula/releases/download/imgsim/imgsim.json';

/// 새 안내 파일 (schema 2: 모델 여럿 · default · 모델마다 표)
const visualManifestV2Url = 'https://github.com/mdefitko777/Gunpula/releases/download/imgsim/imgsim-v2.json';

/// 사진 → 비슷한 상품 (테스트가 기기 모델 대신 넣는다)
typedef VisualSearchFn = Future<List<VisualHit>> Function(Uint8List photo, CropBox? crop, Map<String, String> alias);

enum VisualState {
  /// 이 기기에서는 못 함 (웹 · 테스트)
  unsupported,

  /// 아직 안 받음 (또는 새 모델이 나옴)
  absent,
  downloading,
  ready,

  /// 받다가 실패 — [VisualSearch.error]
  failed,
}

class VisualSearch extends ChangeNotifier {
  VisualSearch._();

  static final instance = VisualSearch._();

  VisualState _state = impl.visualSupported ? VisualState.absent : VisualState.unsupported;
  VisualState get state => _state;

  /// 내려받는 중 0–1
  double progress = 0;
  String error = '';

  /// 받을 크기 (안내 파일을 읽었으면, 바이트)
  int? downloadBytes;

  /// 새 모델을 권할 때 그 크기 (받아 둔 모델은 그대로 쓴다)
  int? upgradeBytes;
  bool _checked = false;

  @visibleForTesting
  VisualSearchFn? debugSearch;

  void _set(VisualState s) {
    _state = s;
    notifyListeners();
  }

  /// 받아 둔 파일이 있나 확인 · 며칠에 한 번 안내 파일 보기 (새 표는 조용히 받고, 새 모델은 권하기만)
  Future<void> check() async {
    if (_state == VisualState.unsupported || _checked) return;
    _checked = true;
    try {
      if (await impl.installed() != null) {
        upgradeBytes = await impl.offerBytes();
        _set(VisualState.ready);
        unawaited(
          impl.refresh().then((b) {
            upgradeBytes = b;
            notifyListeners();
          }, onError: (Object _) {}),
        );
      } else {
        downloadBytes = await impl.pendingBytes();
        notifyListeners();
      }
    } on Object {
      // 확인 실패 = 안 받은 것으로
    }
  }

  /// 모델 · 표 내려받기 (사용자가 "받기"를 눌렀을 때)
  Future<void> install() async {
    if (_state == VisualState.downloading || _state == VisualState.unsupported) return;
    progress = 0;
    error = '';
    _set(VisualState.downloading);
    try {
      await impl.install((p) {
        progress = p;
        notifyListeners();
      });
      upgradeBytes = null;
      _set(VisualState.ready);
    } on Object catch (e) {
      error = errorText(e);
      _set(VisualState.failed);
    }
  }

  /// 받은 모델 · 표 지우기 (약 100 MB 비우기)
  Future<void> remove() async {
    if (_state == VisualState.unsupported) return;
    await impl.remove();
    _checked = false;
    upgradeBytes = null;
    _set(VisualState.absent);
  }

  /// 사진(JPEG · PNG 바이트) → 표의 모든 상품 (비슷한 순서). [crop] = 고른 틀, [alias] = 옛 kit_id → 지금 id.
  /// 표가 받아 둔 모델의 것이 아니면 (모델만 바뀌고 표가 옛것) 안 받은 것으로 돌려 다시 받게 한다
  Future<List<VisualHit>> search(Uint8List photo, {CropBox? crop, Map<String, String> alias = const {}}) async {
    if (debugSearch case final f?) return f(photo, crop, alias);
    if (_state != VisualState.ready) return const [];
    final r = await impl.search(photo, crop: crop, alias: alias);
    if (r.model != impl.installedId()) {
      _checked = false;
      _set(VisualState.absent);
      return const [];
    }
    return r.hits;
  }

  /// 사진 → 길이 1 벡터 (받아 둔 모델). 모델이 없으면 null
  Future<Float32List?> embed(Uint8List photo, {CropBox? crop}) async {
    if (debugEmbed case final f?) return f(photo, crop);
    if (_state != VisualState.ready) return null;
    return impl.embed(photo, crop: crop);
  }

  /// 테스트가 모델 대신 넣는다 (넣으면 배틀 추천의 사진 버튼도 보인다)
  Future<Float32List?> Function(Uint8List photo, CropBox? crop)? debugEmbed;

  /// 받아 둔 모델 이름 (덧붙이 파일이 같은 모델 것인지)
  String? get modelId => impl.installedId();

  Future<Uint8List?> readExtra(String name) => impl.readExtra(name);
  Future<void> writeExtra(String name, Uint8List bytes) => impl.writeExtra(name, bytes);

  @visibleForTesting
  void debugSet(VisualState s) => _set(s);
}
