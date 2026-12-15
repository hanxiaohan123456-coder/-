import 'package:flutter/material.dart';

import 'pronunciation_text.dart';
import 'tts.dart';

/// 统一的“可发音英文文本”：正文长按可读，前导喇叭一眼可见；
/// 不截获父级 onTap，因此列表进入详情、练习题选择等原操作保持不变。
class PronounceableText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final bool selectable;
  final bool dense;
  final bool uk;

  const PronounceableText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.selectable = false,
    this.dense = false,
    this.uk = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!PronunciationText.containsEnglish(text)) {
      if (selectable) {
        return SelectableText(
          text,
          style: style,
          maxLines: maxLines,
          textAlign: textAlign,
        );
      }
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
      );
    }
    final span = TextSpan(children: [
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: SpeakIconButton(
          text: text,
          dense: dense,
          uk: uk,
          color: style?.color ?? Theme.of(context).colorScheme.primary,
        ),
      ),
      const WidgetSpan(child: SizedBox(width: 5)),
      TextSpan(text: text, style: style),
    ]);
    if (selectable) {
      return SelectableText.rich(
        span,
        textAlign: textAlign ?? TextAlign.start,
        style: style,
        maxLines: maxLines,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () => Speaker.speak(text, uk: uk),
      child: Text.rich(
        span,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

class SpeakIconButton extends StatelessWidget {
  final String text;
  final bool dense;
  final bool uk;
  final Color? color;

  const SpeakIconButton({
    super.key,
    required this.text,
    this.dense = false,
    this.uk = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final size = dense ? 28.0 : 34.0;
    final iconSize = dense ? 16.0 : 19.0;
    return Semantics(
      button: true,
      label: '朗读英文',
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(size / 2),
            onTap: () => Speaker.speak(text, uk: uk),
            child: Icon(
              Icons.volume_up_rounded,
              size: iconSize,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
