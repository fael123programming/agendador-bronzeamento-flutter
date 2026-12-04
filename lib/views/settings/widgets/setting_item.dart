import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class SettingItem extends StatelessWidget {
  final String title;
  final IconData? icon;
  final FaIconData? faIcon;
  final void Function() onTap;
  final bool showRightArrow;

  const SettingItem(
      {super.key,
      required this.title,
      this.icon,
      this.faIcon,
      required this.onTap,
      this.showRightArrow = true})
      : assert((icon != null) != (faIcon != null));

  final Color? tileColor = Colors.pink;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),
      child: ListTile(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: Colors.white),
        ),
        onTap: onTap,
        hoverColor: Colors.pink[100],
        tileColor: tileColor,
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
          ),
        ),
        leading: faIcon != null
            ? FaIcon(
                faIcon!,
                color: Colors.white,
              )
            : Icon(
                icon!,
                color: Colors.white,
              ),
        trailing: showRightArrow
            ? const Icon(
                Icons.arrow_right_rounded,
                color: Colors.white,
              )
            : null,
      ),
    );
  }
}
