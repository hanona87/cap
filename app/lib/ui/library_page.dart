import 'package:material_ui/material_ui.dart';

import '../data/gallery_repository.dart';
import '../models/gallery_entry.dart';
import 'app_strings.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    required this.repository,
    required this.languageCode,
    super.key,
  });

  final GalleryRepository repository;
  final String languageCode;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late Future<List<GalleryEntry>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = widget.repository.listEntries();
  }

  Future<void> _reload() async {
    setState(() => _entries = widget.repository.listEntries());
    await _entries;
  }

  Future<void> _delete(GalleryEntry entry) async {
    final strings = AppStrings(widget.languageCode);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.delete),
        content: Text(
          strings.isArabic
              ? 'سيُحذف الإدخال من قاعدة التطبيق. لا يضمن ذلك محوًا ماديًا آمنًا من ذاكرة الجهاز.'
              : 'This removes the entry from the app database; it cannot guarantee secure physical erasure from device storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.isArabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteEntry(entry.id);
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.languageCode);
    return FutureBuilder<List<GalleryEntry>>(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Gallery database error: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final entries = snapshot.data!;
        if (entries.isEmpty) return Center(child: Text(strings.emptyLibrary));
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Card(
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      entry.photo,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: Text(entry.name),
                  subtitle: Text(
                    '${entry.kind.name} · ${entry.createdAt.toLocal()}',
                  ),
                  trailing: IconButton(
                    tooltip: strings.delete,
                    onPressed: () => _delete(entry),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
