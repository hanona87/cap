import 'package:material_ui/material_ui.dart';

import '../data/gallery_repository.dart';
import '../models/app_settings.dart';
import '../services/device_bridge.dart';
import '../services/model_loader.dart';
import 'app_strings.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    required this.repository,
    required this.modelLoader,
    required this.deviceBridge,
    required this.settings,
    required this.onSettingsChanged,
    required this.onOpenLogs,
    super.key,
  });

  final GalleryRepository repository;
  final ModelLoader modelLoader;
  final DeviceBridge deviceBridge;
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;
  final VoidCallback onOpenLogs;

  Future<void> _confirmClear(
    BuildContext context, {
    required bool clearGallery,
  }) async {
    final arabic = settings.languageCode == 'ar';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(arabic ? 'تأكيد الحذف' : 'Confirm deletion'),
        content: Text(
          clearGallery
              ? (arabic
                    ? 'سيُحذف سجل المكتبة وصورها وتضميناتها المحلية.'
                    : 'This deletes enrolled identities, local photos and embeddings.')
              : (arabic
                    ? 'سيُحذف سجل الأحداث ونتائج الاختبار.'
                    : 'This deletes event logs and test reports.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(arabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(arabic ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (clearGallery) {
      await repository.clearGallery();
    } else {
      await repository.clearLogs();
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(arabic ? 'اكتمل الحذف المحلي' : 'Local data deleted'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(settings.languageCode);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          strings.accessibility,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        DropdownButtonFormField<String>(
          initialValue: settings.languageCode,
          decoration: InputDecoration(labelText: strings.language),
          items: const [
            DropdownMenuItem(value: 'en', child: Text('English')),
            DropdownMenuItem(value: 'ar', child: Text('العربية')),
          ],
          onChanged: (value) {
            if (value != null) {
              onSettingsChanged(settings.copyWith(languageCode: value));
            }
          },
        ),
        SwitchListTile(
          title: Text(strings.highContrast),
          value: settings.highContrast,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(highContrast: value)),
        ),
        _slider(
          context,
          label: strings.speechRate,
          value: settings.speechRate,
          min: 0.1,
          max: 1,
          divisions: 9,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(speechRate: value)),
          display: settings.speechRate.toStringAsFixed(1),
        ),
        _slider(
          context,
          label: strings.speechPitch,
          value: settings.speechPitch,
          min: 0.5,
          max: 2,
          divisions: 15,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(speechPitch: value)),
          display: settings.speechPitch.toStringAsFixed(1),
        ),
        const Divider(),
        Text(strings.aiSettings, style: Theme.of(context).textTheme.titleLarge),
        _slider(
          context,
          label: strings.detectionConfidence,
          value: settings.detectionConfidence,
          min: 0.1,
          max: 0.9,
          divisions: 16,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(detectionConfidence: value)),
          display: settings.detectionConfidence.toStringAsFixed(2),
        ),
        _slider(
          context,
          label: strings.nmsIou,
          value: settings.nmsIou,
          min: 0.1,
          max: 0.9,
          divisions: 16,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(nmsIou: value)),
          display: settings.nmsIou.toStringAsFixed(2),
        ),
        _slider(
          context,
          label: strings.personSimilarity,
          value: settings.personSimilarity.clamp(-1, 1),
          min: -1,
          max: 1,
          divisions: 40,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(personSimilarity: value)),
          display: settings.personSimilarity.toStringAsFixed(2),
        ),
        _slider(
          context,
          label: strings.objectSimilarity,
          value: settings.objectSimilarity.clamp(-1, 1),
          min: -1,
          max: 1,
          divisions: 40,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(objectSimilarity: value)),
          display: settings.objectSimilarity.toStringAsFixed(2),
        ),
        _slider(
          context,
          label: strings.warningDistance,
          value: settings.warningDistanceCm.toDouble(),
          min: settings.criticalDistanceCm.toDouble(),
          max: 300,
          divisions: 30,
          onChanged: (value) => onSettingsChanged(
            settings.copyWith(warningDistanceCm: value.round()),
          ),
          display: '${settings.warningDistanceCm} cm',
        ),
        _slider(
          context,
          label: strings.criticalDistance,
          value: settings.criticalDistanceCm.toDouble(),
          min: 0,
          max: settings.warningDistanceCm.toDouble(),
          divisions: settings.warningDistanceCm == 0
              ? 1
              : settings.warningDistanceCm,
          onChanged: (value) => onSettingsChanged(
            settings.copyWith(criticalDistanceCm: value.round()),
          ),
          display: '${settings.criticalDistanceCm} cm',
        ),
        _slider(
          context,
          label: strings.vibrationIntensity,
          value: settings.vibrationIntensity.toDouble(),
          min: 0,
          max: 100,
          divisions: 20,
          onChanged: (value) => onSettingsChanged(
            settings.copyWith(vibrationIntensity: value.round()),
          ),
          display: '${settings.vibrationIntensity}%',
        ),
        _slider(
          context,
          label: strings.speechDebounce,
          value: settings.speechDebounceMs.toDouble(),
          min: 1000,
          max: 6000,
          divisions: 10,
          onChanged: (value) => onSettingsChanged(
            settings.copyWith(speechDebounceMs: value.round()),
          ),
          display: '${(settings.speechDebounceMs / 1000).toStringAsFixed(1)} s',
        ),
        _slider(
          context,
          label: strings.frameInterval,
          value: settings.processEveryNthFrame.toDouble(),
          min: 1,
          max: 6,
          divisions: 5,
          onChanged: (value) => onSettingsChanged(
            settings.copyWith(processEveryNthFrame: value.round()),
          ),
          display: 'N=${settings.processEveryNthFrame}',
        ),
        SwitchListTile(
          title: Text(strings.clearPathSpeech),
          subtitle: Text(strings.experimentalOffByDefault),
          value: settings.clearPathSpeech,
          onChanged: (value) =>
              onSettingsChanged(settings.copyWith(clearPathSpeech: value)),
        ),
        const Divider(),
        Text(
          strings.deviceStatus,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        ListTile(
          leading: Icon(
            deviceBridge.connectionState == DeviceConnectionState.mock
                ? Icons.developer_board
                : Icons.bluetooth_disabled,
          ),
          title: Text(_connectionLabel(strings)),
          subtitle: Text(strings.bluetoothFirmwareLater),
        ),
        const Divider(),
        Text(strings.privacy, style: Theme.of(context).textTheme.titleLarge),
        ListTile(
          title: Text(strings.logs),
          trailing: const Icon(Icons.chevron_right),
          onTap: onOpenLogs,
        ),
        ListTile(
          title: Text(strings.clearGallery),
          onTap: () => _confirmClear(context, clearGallery: true),
        ),
        ListTile(
          title: Text(strings.clearLogs),
          onTap: () => _confirmClear(context, clearGallery: false),
        ),
        const Divider(),
        Text(strings.about, style: Theme.of(context).textTheme.titleLarge),
        FutureBuilder<String?>(
          future: modelLoader.modelVersion(),
          builder: (context, snapshot) => ListTile(
            title: Text(strings.modelVersion),
            subtitle: Text(snapshot.data ?? strings.modelNotInstalled),
          ),
        ),
        Text(
          strings.safetyNotice,
          semanticsLabel: '${strings.about}. ${strings.safetyNotice}',
        ),
      ],
    );
  }

  String _connectionLabel(AppStrings strings) =>
      switch (deviceBridge.connectionState) {
        DeviceConnectionState.mock => strings.mockConnected,
        DeviceConnectionState.connected => strings.deviceConnected,
        DeviceConnectionState.error => strings.deviceError,
        DeviceConnectionState.disconnected => strings.deviceDisconnected,
      };

  Widget _slider(
    BuildContext context, {
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    required String display,
  }) {
    var current = value;
    return StatefulBuilder(
      builder: (context, setState) => Semantics(
        label: label,
        value: display,
        child: ListTile(
          title: Text(label),
          subtitle: Slider(
            value: current.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            label: display,
            onChanged: (next) => setState(() => current = next),
            onChangeEnd: onChanged,
          ),
          trailing: Text(display),
        ),
      ),
    );
  }
}
