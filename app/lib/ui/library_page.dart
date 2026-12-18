import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/gallery_repository.dart';
import '../models/gallery_entry.dart';
import '../services/gallery_pack_importer.dart';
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
  final _searchController = TextEditingController();
  late Future<List<GalleryEntry>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = widget.repository.listEntries();
  }

  Future<void> _reload({String? query}) async {
    setState(
      () => _entries = widget.repository.listEntries(
        query: query ?? _searchController.text,
      ),
    );
    await _entries;
  }

  Future<void> _edit(GalleryEntry entry) async {
    final nameEnController = TextEditingController(text: entry.nameEn);
    final nameArController = TextEditingController(text: entry.nameAr);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(widget.languageCode == 'ar' ? 'تعديل الاسم' : 'Edit names'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameEnController,
              decoration: const InputDecoration(labelText: 'English name'),
            ),
            TextField(
              controller: nameArController,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'الاسم بالعربية'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(widget.languageCode == 'ar' ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(widget.languageCode == 'ar' ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.repository.updateEntry(
        GalleryEntry(
          id: entry.id,
          nameEn: nameEnController.text.trim(),
          nameAr: nameArController.text.trim(),
          kind: entry.kind,
          photos: entry.photos,
          createdAt: entry.createdAt,
          consentAt: entry.consentAt,
        ),
      );
      if (mounted) await _reload();
    }
    nameEnController.dispose();
    nameArController.dispose();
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

  Future<void> _importGalleryPack() async {
    final isArabic = widget.languageCode == 'ar';
    final consent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isArabic ? 'استيراد معرض خاص' : 'Import private gallery'),
        content: Text(
          isArabic
              ? 'قد يحتوي الملف على صور ومتجهات تعرّف حساسة. تابع فقط إذا كان لديك إذن صريح. ستبقى البيانات على هذا الجهاز.'
              : 'This ZIP may contain sensitive photos and identity embeddings. Continue only with explicit permission. Data stays on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isArabic ? 'لدي إذن' : 'I have permission'),
          ),
        ],
      ),
    );
    if (!mounted || consent != true) return;
    try {
      final selectedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (selectedFiles.isEmpty) return;
      final selectedFile = selectedFiles.single;
      final fileLength = await selectedFile.length();
      if (fileLength == null ||
          fileLength <= 0 ||
          fileLength > GalleryPackImporter.maxZipBytes) {
        throw StateError('Gallery ZIP is empty or exceeds the 128 MiB limit.');
      }
      final count = await GalleryPackImporter.importInto(
        await selectedFile.readAsBytes(),
        widget.repository,
        consentConfirmed: true,
      );
      if (!mounted) return;
      await _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم استيراد $count. يلزم نموذج تضمين متوافق للتعرّف.'
                : 'Imported $count. Recognition needs a compatible embedder.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'فشل استيراد المعرض: $error'
                : 'Gallery import failed: $error',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.languageCode);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _importGalleryPack,
              icon: const Icon(Icons.folder_open_outlined),
              label: Text(
                widget.languageCode == 'ar'
                    ? 'استيراد معرض خاص'
                    : 'Import consented gallery ZIP',
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchController,
            onChanged: (query) => _reload(query: query),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: widget.languageCode == 'ar' ? 'بحث' : 'Search library',
              suffixIcon: IconButton(
                tooltip: widget.languageCode == 'ar'
                    ? 'مسح البحث'
                    : 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  _reload(query: '');
                },
                icon: const Icon(Icons.clear),
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<GalleryEntry>>(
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
              if (entries.isEmpty) {
                return Center(child: Text(strings.emptyLibrary));
              }
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Card(
                      child: ListTile(
                        leading: entry.photos.isEmpty
                            ? const Icon(Icons.image_not_supported_outlined)
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  entry.photos.first,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                  semanticLabel: entry.nameFor(
                                    widget.languageCode,
                                  ),
                                ),
                              ),
                        title: Text(entry.nameFor(widget.languageCode)),
                        subtitle: Text(
                          '${entry.kind.name} · ${entry.photos.length} photos · ${entry.createdAt.toLocal()}',
                        ),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: widget.languageCode == 'ar'
                                  ? 'تعديل'
                                  : 'Edit',
                              onPressed: () => _edit(entry),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: strings.delete,
                              onPressed: () => _delete(entry),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
