import 'package:flutter/material.dart';

import '../models/checkin_target.dart';

class TargetCard extends StatelessWidget {
  final CheckinTarget target;
  final int order;
  final bool done;
  final VoidCallback onTap;
  final bool isNext;

  const TargetCard({
    super.key,
    required this.target,
    required this.order,
    required this.done,
    required this.isNext,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cardColor = done
        ? colorScheme.secondaryContainer.withOpacity(0.5)
        : isNext
            ? colorScheme.primaryContainer
            : colorScheme.surface;

    return Card(
      color: cardColor,
      elevation: isNext && !done ? 2 : 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: done
                  ? colorScheme.primary
                  : colorScheme.onSurface.withOpacity(0.08),
              foregroundColor: done ? colorScheme.onPrimary : colorScheme.onSurface,
              child: done
                  ? const Icon(Icons.check, size: 20)
                  : Text('$order', style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target.label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      decoration: done ? TextDecoration.lineThrough : null,
                      color: done
                          ? colorScheme.onSurface.withOpacity(0.55)
                          : colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    target.isApp
                        ? '跳转 App · ${target.value.isEmpty ? "未设置包名" : target.value}'
                        : '打开网页 · ${target.value.isEmpty ? "未设置网址" : target.value}',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurface.withOpacity(0.6),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (done)
              Text('已完成', style: TextStyle(color: colorScheme.primary, fontSize: 13))
            else
              FilledButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.arrow_forward, size: 16),
                label: const Text('去打卡'),
              ),
          ],
        ),
      ),
    );
  }
}
