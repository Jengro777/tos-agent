import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PromptDocumentView extends StatelessWidget {
  const PromptDocumentView({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('prompt-page-preview'),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFEFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray100),
      ),
      child: SelectionArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 36),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1060),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _buildBlocks(text),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBlocks(String source) {
    final lines = source.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];
    var index = 0;

    while (index < lines.length) {
      final line = lines[index];
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        index++;
        continue;
      }

      if (RegExp(r'^-{3,}$').hasMatch(trimmed)) {
        blocks.add(const _DocumentDivider());
        index++;
        continue;
      }

      final heading = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(trimmed);
      if (heading != null) {
        blocks.add(
          _DocumentHeading(
            level: heading.group(1)!.length,
            text: heading.group(2)!,
          ),
        );
        index++;
        continue;
      }

      if (trimmed.startsWith('```')) {
        final code = <String>[];
        index++;
        while (index < lines.length && !lines[index].trim().startsWith('```')) {
          code.add(lines[index]);
          index++;
        }
        if (index < lines.length) index++;
        blocks.add(_CodeBlock(code: code.join('\n')));
        continue;
      }

      if (trimmed.startsWith('{')) {
        final code = <String>[];
        var depth = 0;
        do {
          final current = lines[index];
          code.add(current);
          depth += '{'.allMatches(current).length;
          depth -= '}'.allMatches(current).length;
          index++;
        } while (index < lines.length && depth > 0);
        blocks.add(_CodeBlock(code: code.join('\n')));
        continue;
      }

      if (trimmed.startsWith('* ')) {
        final items = <String>[];
        while (index < lines.length && lines[index].trim().startsWith('* ')) {
          items.add(lines[index].trim().substring(2));
          index++;
        }
        blocks.add(_BulletList(items: items));
        continue;
      }

      final numbered = RegExp(r'^(\d+)\.\s+(.+)$').firstMatch(trimmed);
      if (numbered != null) {
        final items = <String>[];
        var number = int.parse(numbered.group(1)!);
        while (index < lines.length) {
          final match = RegExp(
            r'^(\d+)\.\s+(.+)$',
          ).firstMatch(lines[index].trim());
          if (match == null || int.parse(match.group(1)!) != number) break;
          items.add(match.group(2)!);
          number++;
          index++;
        }
        blocks.add(_NumberedList(items: items, start: number - items.length));
        continue;
      }

      final paragraph = <String>[];
      while (index < lines.length) {
        final candidate = lines[index].trim();
        if (candidate.isEmpty ||
            candidate == '---' ||
            RegExp(r'^#{1,3}\s+').hasMatch(candidate) ||
            candidate.startsWith('* ') ||
            RegExp(r'^\d+\.\s+').hasMatch(candidate) ||
            candidate.startsWith('{') ||
            candidate.startsWith('```')) {
          break;
        }
        paragraph.add(candidate);
        index++;
      }
      if (paragraph.isNotEmpty) {
        blocks.add(_DocumentParagraph(text: paragraph.join('\n')));
      }
    }

    return blocks;
  }
}

class _DocumentHeading extends StatelessWidget {
  const _DocumentHeading({required this.level, required this.text});

  final int level;
  final String text;

  @override
  Widget build(BuildContext context) {
    final fontSize = switch (level) {
      1 => 20.0,
      2 => 17.0,
      _ => 15.0,
    };
    return Padding(
      padding: EdgeInsets.only(
        top: level == 1 ? 8 : 20,
        bottom: level == 1 ? 14 : 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3,
            height: fontSize + 5,
            decoration: BoxDecoration(
              color: level == 1 ? AppColors.purple600 : AppColors.purple,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: fontSize,
                height: 1.35,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentParagraph extends StatelessWidget {
  const _DocumentParagraph({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Text.rich(
        TextSpan(
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.78,
            letterSpacing: 0.05,
          ),
          children: _inlineSpans(text),
        ),
      ),
    );
  }
}

class _BulletList extends StatelessWidget {
  const _BulletList({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.only(top: 10),
                    decoration: const BoxDecoration(
                      color: AppColors.purple,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.7,
                        ),
                        children: _inlineSpans(item),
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
}

class _NumberedList extends StatelessWidget {
  const _NumberedList({required this.items, required this.start});

  final List<String> items;
  final int start;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.purple50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${start + index}',
                      style: const TextStyle(
                        color: AppColors.purple700,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text.rich(
                        TextSpan(
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                            height: 1.65,
                          ),
                          children: _inlineSpans(items[index]),
                        ),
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
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.gray200),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SelectableText(
          code,
          style: const TextStyle(
            color: AppColors.gray700,
            fontFamily: 'monospace',
            fontFamilyFallback: AppTheme.fontFallback,
            fontSize: 12,
            height: 1.55,
          ),
        ),
      ),
    );
  }
}

class _DocumentDivider extends StatelessWidget {
  const _DocumentDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Divider(height: 1, color: AppColors.gray100),
    );
  }
}

List<InlineSpan> _inlineSpans(String text) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
  var offset = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > offset) {
      spans.add(TextSpan(text: text.substring(offset, match.start)));
    }
    final token = match.group(0)!;
    if (token.startsWith('**')) {
      spans.add(
        TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(
            color: AppColors.textStrong,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    } else {
      spans.add(
        TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(
            color: AppColors.purple700,
            fontFamily: 'monospace',
            fontFamilyFallback: AppTheme.fontFallback,
            backgroundColor: AppColors.purple50,
          ),
        ),
      );
    }
    offset = match.end;
  }
  if (offset < text.length) {
    spans.add(TextSpan(text: text.substring(offset)));
  }
  return spans;
}
