import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

void cacheStartupAnimations(String json) {}

String? lastStartupVideoStatus() => null;

Widget startupVideoPreview(String source) {
  final url = Uri.tryParse(source);
  return url?.hasScheme == true
      ? TextButtonPreview(url: url!)
      : const Text('Standart animasiyanın önizləməsi Web panelində açılır.');
}

class TextButtonPreview extends StatelessWidget {
  const TextButtonPreview({super.key, required this.url});

  final Uri url;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => launchUrl(url, mode: LaunchMode.externalApplication),
        child: const Text('Videonu brauzerdə aç'),
      );
}
