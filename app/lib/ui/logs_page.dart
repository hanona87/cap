import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/gallery_repository.dart';
import '../models/gallery_entry.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({
    required this.repository,
    required this.languageCode,
    super.key,
  });

  final GalleryRepository repository;
  final String languageCode;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  String? _eventType;
  late Future<List<EventLogRecord>> _events;
  late Future<List<TestRunRecord>> _runs;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _events = widget.repository.listEvents(eventType: _eventType);
    _runs = widget.repository.listTestRuns();
  }

  Future<void> _export() async {
    final events = await _events;
    final runs = await _runs;
    final csv = StringBuffer(
      'record_type,timestamp,event,source,label,score,correct,total,accuracy\n',
    );
    for (final event in events) {
      csv.writeln(
        'event,${event.timestamp.toUtc().toIso8601String()},'
        '${_escape(event.eventType)},${_escape(event.source)},'
        '${_escape(event.label ?? '')},${event.score ?? ''},,,',
      );
    }
    for (final run in runs) {
      csv.writeln(
        'test_run,${run.completedAt.toUtc().toIso8601String()},'
        'accuracy,,,,${run.correct},${run.total},'
        '${(run.accuracy * 100).toStringAsFixed(1)}%',
      );
    }
    await SharePlus.instance.share(
      ShareParams(
        subject: 'VisionAssist privacy-safe test report',
        text: csv.toString(),
      ),
    );
  }

  String _escape(String value) => '"${value.replaceAll('"', '""')}"';

  @override
  Widget build(BuildContext context) {
    final arabic = widget.languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(
        title: Text(arabic ? 'السجلات' : 'Logs'),
        actions: [
          IconButton(
            tooltip: arabic ? 'تصدير' : 'Export privacy-safe report',
            onPressed: _export,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String?>(
              initialValue: _eventType,
              decoration: InputDecoration(
                labelText: arabic ? 'تصفية الأحداث' : 'Filter events',
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(arabic ? 'كل الأحداث' : 'All events'),
                ),
                for (final type in const [
                  'obstacle',
                  'detection',
                  'device',
                  'test_run',
                ])
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: (value) => setState(() {
                _eventType = value;
                _reload();
              }),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<EventLogRecord>>(
              future: _events,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Log read failed: ${snapshot.error}'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final events = snapshot.data!;
                if (events.isEmpty) {
                  return Center(
                    child: Text(
                      arabic ? 'لا توجد أحداث محفوظة.' : 'No events recorded.',
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final event = events[index];
                    return ListTile(
                      leading: const Icon(Icons.event_note),
                      title: Text(event.eventType),
                      subtitle: Text(
                        '${event.timestamp.toLocal()} · ${event.source}'
                        '${event.label == null ? '' : ' · ${event.label}'}',
                      ),
                      trailing: event.score == null
                          ? null
                          : Text(event.score!.toStringAsFixed(2)),
                    );
                  },
                );
              },
            ),
          ),
          FutureBuilder<List<TestRunRecord>>(
            future: _runs,
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const SizedBox.shrink();
              }
              final run = snapshot.data!.first;
              return ListTile(
                leading: const Icon(Icons.assessment_outlined),
                title: Text(arabic ? 'آخر اختبار' : 'Latest test run'),
                subtitle: Text(
                  '${run.correct}/${run.total} · ${(run.accuracy * 100).toStringAsFixed(1)}%',
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              arabic
                  ? 'لا تتضمن السجلات صورًا أو قصاصات وجوه أو تضمينات أو أسماء أفراد.'
                  : 'Logs exclude images, face crops, embeddings and enrolled names.',
            ),
          ),
        ],
      ),
    );
  }
}
