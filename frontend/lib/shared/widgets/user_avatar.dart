import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/models/user_model.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 24});

  final UserModel user;
  final double radius;

  String get _initials {
    final name = user.displayName.trim();
    final parts = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.elementAt(1).characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = user.avatarUrl?.trim();

    if (avatarUrl == null || avatarUrl.isEmpty) {
      return CircleAvatar(radius: radius, child: Text(_initials));
    }

    final isRemote =
        avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://');

    return ClipOval(
      child: isRemote
          ? Image.network(
              avatarUrl,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  CircleAvatar(radius: radius, child: Text(_initials)),
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return CircleAvatar(radius: radius, child: Text(_initials));
              },
            )
          : Image.file(
              File(avatarUrl),
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  CircleAvatar(radius: radius, child: Text(_initials)),
            ),
    );
  }
}
