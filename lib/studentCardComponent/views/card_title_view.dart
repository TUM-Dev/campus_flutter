import 'package:material_ui/material_ui.dart';

/// TUM logo and name of a digital ID card.
class CardTitleView extends StatelessWidget {
  const CardTitleView({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          flex: 1, // 1/3 of the width
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 10.0),
              child: Image.asset(
                isDark
                    ? 'assets/images/logos/tum-logo-white.png'
                    : 'assets/images/logos/tum-logo-blue.png',
                fit: BoxFit.contain,
                height: 25,
              ),
            ),
          ),
        ),
        Expanded(
          flex: 2, // 2/3 of the width
          child: Center(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.apply(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
        ),
      ],
    );
  }
}
