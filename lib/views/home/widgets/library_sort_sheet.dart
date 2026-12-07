import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../models/library_sort_option.dart';
import '../../../theme/qidu_theme.dart';

Future<LibrarySortOption?> showLibrarySortSheet(
  BuildContext context,
  LibrarySortOption current,
) {
  return showModalBottomSheet<LibrarySortOption>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: const BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Urutkan Lagu",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            ...LibrarySortOption.values.map((option) {
              final isSelected = option == current;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(
                  option.label,
                  style: TextStyle(
                    color: isSelected ? QiduTheme.accentColor : Colors.white,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                trailing: isSelected
                    ? const Icon(CupertinoIcons.checkmark_alt, color: QiduTheme.accentColor)
                    : null,
                onTap: () => Navigator.pop(ctx, option),
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}
