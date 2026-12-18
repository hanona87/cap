import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/gallery_repository.dart';
import '../models/gallery_entry.dart';
import 'app_strings.dart';

class EnrollmentPage extends StatefulWidget {
  const EnrollmentPage({
    required this.repository,
    required this.languageCode,
    super.key,
  });

  final GalleryRepository repository;
  final String languageCode;

  @override
  State<EnrollmentPage> createState() => _EnrollmentPageState();
}

class _EnrollmentPageState extends State<EnrollmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _picker = ImagePicker();
  GalleryKind _kind = GalleryKind.person;
  Uint8List? _photo;
  bool _consent = false;
  bool _saving = false;
  String? _status;

  Future<void> _choosePhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() {
          _photo = bytes;
          _status = null;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _status = 'Photo picker error: ${error.message}');
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_photo == null) {
      setState(() => _status = 'Choose a photo first.');
      return;
    }
    if (!_consent) {
      setState(() => _status = 'Consent is required before local enrollment.');
      return;
    }
    setState(() {
      _saving = true;
      _status = null;
    });
    final now = DateTime.now();
    final entry = GalleryEntry(
      id: now.microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      kind: _kind,
      photo: _photo!,
      createdAt: now,
      consentAt: now,
    );
    try {
      await widget.repository.saveEntry(entry);
      if (!mounted) return;
      setState(() {
        _status = 'Saved locally. Recognition matching is unavailable until its model is installed.';
        _photo = null;
        _consent = false;
        _nameController.clear();
      });
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _status = error.message.toString());
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.languageCode);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          strings.isArabic
              ? 'تُحفظ الصورة محليًا في قاعدة SQLite على هذا الجهاز.'
              : 'Photos are stored locally in this device’s SQLite database.',
        ),
        const SizedBox(height: 12),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<GalleryKind>(
                initialValue: _kind,
                decoration: InputDecoration(
                  labelText: strings.isArabic ? 'نوع الإدخال' : 'Entry type',
                ),
                items: [
                  DropdownMenuItem(
                    value: GalleryKind.person,
                    child: Text(strings.person),
                  ),
                  DropdownMenuItem(
                    value: GalleryKind.object,
                    child: Text(strings.object),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _kind = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: strings.name),
                validator: (value) => value == null || value.trim().isEmpty
                    ? (strings.isArabic ? 'الاسم مطلوب' : 'Name is required')
                    : null,
              ),
              const SizedBox(height: 12),
              if (_photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _photo!,
                    height: 220,
                    fit: BoxFit.contain,
                  ),
                )
              else
                const SizedBox(
                  height: 180,
                  child: Center(child: Icon(Icons.image_outlined, size: 56)),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _choosePhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(strings.pickPhoto),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _choosePhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(strings.takePhoto),
                  ),
                ],
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consent,
                onChanged: (value) => setState(() => _consent = value ?? false),
                title: Text(
                  strings.isArabic
                      ? 'أملك الإذن لتخزين الصورة واستخدامها محليًا.'
                      : 'I have permission to store and use this image locally.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(strings.save),
              ),
              if (_status != null) ...[
                const SizedBox(height: 8),
                Semantics(liveRegion: true, child: Text(_status!)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
