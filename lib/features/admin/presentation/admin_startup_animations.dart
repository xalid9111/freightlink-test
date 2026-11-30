import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/brand/startup_animations.dart';
import '../../../core/brand/startup_animations_stub.dart'
    if (dart.library.js_interop) '../../../core/brand/startup_animations_web.dart';
import '../../../core/brand/startup_video_format.dart';
import 'admin_widgets.dart' show runAdmin;

class AdminStartupAnimations extends StatefulWidget {
  const AdminStartupAnimations({super.key, required this.chief});

  final bool chief;

  @override
  State<AdminStartupAnimations> createState() => _AdminStartupAnimationsState();
}

class _AdminStartupAnimationsState extends State<AdminStartupAnimations> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) unawaited(StartupAnimations.load());
  }

  Future<void> _change(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await runAdmin(context, action, success: success);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload(String slot) async {
    setState(() => _busy = true);
    try {
      final selected = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp4'],
        withReadStream: true,
      );
      if (selected == null || !mounted) return;
      final file = selected.files.single;
      await runAdmin(context, () async {
        if (file.size > startupVideoMaxBytes || file.readStream == null) {
          throw const FormatException('MP4 faylı maksimum 250 KiB olmalıdır.');
        }
        final data = BytesBuilder(copy: false);
        await for (final chunk in file.readStream!) {
          if (data.length + chunk.length > startupVideoMaxBytes) {
            throw const FormatException(
                'MP4 faylı maksimum 250 KiB olmalıdır.');
          }
          data.add(chunk);
        }
        await StartupAnimations.upload(slot, data.takeBytes());
      }, success: 'Animasiya yadda saxlanıldı');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video faylı açıla bilmədi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(String title, String source) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: startupVideoPreview(source),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Bağla')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editable = widget.chief && !_busy;
    return ValueListenableBuilder(
      valueListenable: StartupAnimations.values,
      builder: (context, values, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Açılış animasiyaları',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('MP4 / H.264 · 3–4 saniyə · maksimum 250 KiB.'),
          if (describeStartupStatus(lastStartupVideoStatus()) case final status?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(status, style: Theme.of(context).textTheme.bodySmall),
            ),
          const Text('Dəyişiklik hər cihazda növbəti açılışdan görünür.'),
          for (final device in StartupAnimations.devices)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(device == 'computer'
                          ? 'Kompüterlər'
                          : 'Telefonlar və planşetlər'),
                      subtitle: Text(StartupAnimations.enabled(device)
                          ? 'Aktiv'
                          : 'Deaktiv'),
                      value: StartupAnimations.enabled(device),
                      onChanged: editable
                          ? (value) => _change(
                              () => StartupAnimations.save(
                                  '${device}_enabled', '$value'),
                              'Açılış ayarı yadda saxlanıldı')
                          : null,
                    ),
                    for (final theme in StartupAnimations.themes)
                      _animation('${device}_$theme', theme,
                          values['${device}_$theme'], editable),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _animation(String slot, String theme, String? value, bool editable) {
    final title = theme == 'day' ? 'Gündüz animasiyası' : 'Gecə animasiyası';
    final source = StartupAnimations.source(slot, value);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          Text(value == null
              ? 'Standart animasiya'
              : value.isEmpty
                  ? 'Silinib · statik loqo'
                  : 'Yüklənmiş animasiya'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: editable ? () => _upload(slot) : null,
                child:
                    Text(value == null || value.isEmpty ? 'Yüklə' : 'Dəyişdir'),
              ),
              OutlinedButton(
                onPressed:
                    source == null ? null : () => _preview(title, source),
                child: const Text('Önizlə'),
              ),
              TextButton(
                onPressed: editable && value != ''
                    ? () => _change(() => StartupAnimations.save(slot, ''),
                        'Animasiya silindi')
                    : null,
                child: const Text('Sil'),
              ),
              TextButton(
                onPressed: editable && value != null
                    ? () => _change(() => StartupAnimations.save(slot, null),
                        'Standart animasiya qaytarıldı')
                    : null,
                child: const Text('Standarta qaytar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
