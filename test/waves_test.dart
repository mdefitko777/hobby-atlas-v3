import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/logic/waves.dart';

void main() {
  test('탄 키 · 칸 · 이름 · 그림', () {
    expect(waveKeyOf('MSE', 'MOBILE SUIT ENSEMBLE 29'), 'mse:29');
    expect(waveKeyOf('GSF', '機動戦士ガンダム ガシャポン戦士f 16'), 'gsf:16');
    expect(waveKeyOf('LEGO_MINIFIG', 'Series 30 Minifigures'), 'lego:Series 30 Minifigures');
    expect(waveKeyOf('HG', 'HGUC'), '');
    expect(waveTab('mse:1.5'), WaveTab.regular);
    expect(waveTab('mse:EX12'), WaveTab.ex);
    expect(waveTab('mse:fukuoka'), WaveTab.limited);
    expect(waveGroups('mse:EX12', 1), isFalse);
    expect(waveGroups('mse:fukuoka', 5), isTrue);
    expect(waveName('mse:01').number, '1');
    expect(waveName('mse:00').number, '0');
    expect(waveName('lego:Series 30 Minifigures').number, '30');
    expect(waveImage('mse:29'), 'https://gashapon.jp/ensemble/images/items/gasha29/item_slide_img_dp.png');
    expect(waveImage('gsf:09'), 'https://gashapon.jp/forte/images/items/09/img_dp.png');
    expect(waveImage('mse:EX12'), '');
    expect(groupWaves(['mse:2', 'mse:31', 'mse:1.5', ''], (s) => s).keys, ['mse:31', 'mse:2', 'mse:1.5']);
    final dated = [
      ('lego:Disney 100', '2023-05'),
      ('lego:Series 30 Minifigures', '2026-01'),
      ('lego:Series 29 Minifigures', '2025-09'),
    ];
    expect(groupWaves(dated, (r) => r.$1, dateOf: (r) => r.$2).keys.first, 'lego:Series 30 Minifigures');
    expect(hasWaves(['mse:1', 'mse:2', ''], (s) => s), isTrue);
    expect(hasWaves(['mse:1', 'mse:1'], (s) => s), isFalse);
  });
}
