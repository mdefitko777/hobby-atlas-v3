// 화면 넘김 한 벌 — 휴대폰 설정의 「애니메이션 제거」(MediaQuery.disableAnimations)가 켜져 있으면 넘김 없이 바로 바꾼다.
// 어지럼을 느끼는 사람이 이 설정을 켠다. 2026-12-08 전에는 앱 어디에서도 이 설정을 보지 않았다.
//   GpSlideRoute        오른쪽에서 밀려 들어오는 쌓기 (CupertinoPageRoute 자리)
//   ReduceMotionTransitions  MaterialPageRoute 들이 쓰는 테마의 넘김 (theme.dart pageTransitionsTheme)
//   fadeDuration        오른쪽 칸 바꾸기(detail_pane.dart) 처럼 직접 만든 넘김의 길이
import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';

/// 애니메이션 제거가 켜져 있나 (MediaQuery 가 없으면 꺼진 것으로)
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// 오른쪽에서 밀려 들어오는 쌓기. 애니메이션 제거면 넘김 없이 바로 보인다
class GpSlideRoute<T> extends CupertinoPageRoute<T> {
  GpSlideRoute({required super.builder, super.fullscreenDialog});

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => reduceMotion(context) ? child : super.buildTransitions(context, animation, secondaryAnimation, child);
}

/// 테마 기본 넘김을 그대로 쓰고, 애니메이션 제거일 때만 넘김을 뺀다
class ReduceMotionTransitions extends PageTransitionsBuilder {
  const ReduceMotionTransitions();

  static const _base = PageTransitionsTheme();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => reduceMotion(context) ? child : _base.buildTransitions(route, context, animation, secondaryAnimation, child);
}

/// 직접 만든 넘김의 길이 — 애니메이션 제거면 0
Duration fadeDuration(BuildContext context, Duration normal) => reduceMotion(context) ? Duration.zero : normal;
