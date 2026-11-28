import 'package:flutter/material.dart';
import '../../../../core/widgets/category_picker.dart';
import '../../../../core/widgets/photo_picker_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/models/category_ref.dart';
import '../../domain/lost_found_item.dart';
import '../../providers/lost_found_providers.dart';

class EditReportDialog extends ConsumerStatefulWidget {
  final LostFoundItem item;

  const EditReportDialog({super.key, required this.item});

  @override
  ConsumerState<EditReportDialog> createState() => _EditReportDialogState();
}

class _EditReportDialogState extends ConsumerState<EditReportDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _descController;
  CategoryRef? _selectedCategory;
  bool _isSaving = false;

  /// The report as saved, which the form starts from and Save compares against. Lists may not
  /// carry every photo, so the full report is loaded before the form shows.
  late LostFoundItem _original = widget.item;
  bool _isLoading = true;

  /// The photo list being edited, starting from the report's saved photos.
  List<PickedPhoto> _photos = [];

  /// True once the full report (with every photo) has loaded. Until then the photos can't be
  /// edited: saving a partial list would delete the photos that weren't shown.
  bool _photosReady = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _locationController = TextEditingController();
    _descController = TextEditingController();
    _fill(widget.item);
    _loadFullReport();
  }

  void _fill(LostFoundItem item) {
    _original = item;
    _titleController.text = item.title ?? '';
    _locationController.text = item.location;
    _descController.text = item.description;
    _selectedCategory = item.category;
  }

  Future<void> _loadFullReport() async {
    try {
      final full = await ref
          .read(lostFoundRepositoryProvider)
          .getReportById(widget.item.id, type: widget.item.kind);
      if (full != null && mounted) {
        setState(() {
          _fill(full);
          _photos = _savedPhotos(full);
          _photosReady = !full.photos.any((p) => p.s3Key.isEmpty);
        });
      }
    } catch (_) {
      // Keep what we have: the text can still be edited; the photos stay locked.
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  static List<PickedPhoto> _savedPhotos(LostFoundItem item) {
    final sorted = [...item.photos]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return [for (final p in sorted) PickedPhoto.existing(p)];
  }

  /// Whether the photo list differs from the saved one (added, removed or reordered).
  bool get _photosChanged {
    if (!_photosReady) return false;
    if (_photos.any((p) => !p.isExisting)) return true;
    final saved = _savedPhotos(_original).map((p) => p.existingKey).toList();
    final now = _photos.map((p) => p.existingKey).toList();
    if (now.length != saved.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != saved[i]) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _refreshFeeds() {
    ref.invalidate(lostReportsProvider);
    ref.invalidate(foundReportsProvider);
    ref.read(lostReportsPaginationProvider.notifier).loadInitial();
    ref.read(foundReportsPaginationProvider.notifier).loadInitial();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    final description = _descController.text.trim();
    final location = _locationController.text.trim();
    final categoryId = _selectedCategory?.id;
    final textChanged = title != (_original.title ?? '').trim() ||
        description != _original.description.trim() ||
        location != _original.location.trim() ||
        (categoryId != null && categoryId != _original.category.id);
    final photosChanged = _photosChanged;
    if (!textChanged && !photosChanged) {
      Navigator.pop(context, false);
      return;
    }

    setState(() => _isSaving = true);
    final repo = ref.read(lostFoundRepositoryProvider);
    var textSaved = false;
    try {
      if (textChanged) {
        await repo.updateReport(
          widget.item.id,
          type: widget.item.kind,
          title: title,
          description: description,
          categoryId: categoryId,
          location: location,
        );
        textSaved = true;
      }
      if (photosChanged) {
        // New photos are uploaded first; the report then gets the whole list in its new order.
        final uploaded = await uploadPickedPhotos(
          ref,
          _photos,
          kind: widget.item.kind == PostType.lost ? 'lost_report_photo' : 'found_report_photo',
        );
        await repo.replacePhotos(widget.item.id, widget.item.kind, [for (final p in uploaded) p.s3Key]);
      }

      _refreshFeeds();

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report updated successfully!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (textSaved) {
        // The details were saved; only the photos failed. Refresh the feeds so they show the new
        // details, and keep the form open so the photos can be tried again.
        _refreshFeeds();
        _original = _original.copyWith(
          title: title,
          description: description,
          location: location,
          category: _selectedCategory,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(textSaved
                ? 'Details saved, but the photos could not be updated: $e'
                : 'Failed to update report: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(lostFoundCategoriesProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      title: Text(
        'Edit ${widget.item.kind == PostType.lost ? "Lost" : "Found"} Report',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: _isLoading
            ? const SizedBox(width: 480, height: 160, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                categoriesAsync.when(
                  data: (cats) {
                    final matchingCategory = cats.where((c) => c.id == _selectedCategory?.id);
                    final currentValue = matchingCategory.isNotEmpty
                        ? matchingCategory.first
                        : (cats.isNotEmpty ? cats.first : _selectedCategory);

                    return CategoryPicker(
                      categories: cats,
                      value: currentValue,
                      onChanged: (val) => setState(() => _selectedCategory = val),
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: LinearProgressIndicator(),
                  ),
                  error: (_, __) => CategoryPicker(
                    categories: [if (_selectedCategory != null) _selectedCategory!],
                    value: _selectedCategory,
                    onChanged: (val) => setState(() => _selectedCategory = val),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _titleController,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Black JBL earbuds',
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Please enter a title.' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _locationController,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Campus Location *',
                    hintText: 'e.g. Near Physics Canteen',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter location.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                PhotoPickerField(
                  photos: _photos,
                  enabled: _photosReady && !_isSaving,
                  label: _photosReady
                      ? null
                      : "Photos (couldn't load this report's photos, so they can't be changed right now)",
                  onChanged: (p) => setState(() => _photos = p),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descController,
                  maxLines: 4,
                  maxLength: 2000, // same limit as the API and the report form
                  decoration: const InputDecoration(
                    labelText: 'Detailed Description *',
                    hintText: 'Color, brand, identifying marks, where/when last seen...',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter description.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving || _isLoading ? null : _handleSave,
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Save Changes'),
        ),
      ],
    );
  }
}
