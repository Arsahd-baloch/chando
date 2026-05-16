import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../models/campaign.dart';
import '../services/campaign_service.dart';

class CampaignEditScreen extends StatefulWidget {
  final Campaign campaign;
  const CampaignEditScreen({super.key, required this.campaign});

  @override
  State<CampaignEditScreen> createState() => _CampaignEditScreenState();
}

class _CampaignEditScreenState extends State<CampaignEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _target;
  late final TextEditingController _location;
  late String _category;
  late DateTime? _endDate;

  XFile? _pickedFile;
  Uint8List? _webImageBytes;
  bool _loading = false;

  final List<Map<String, dynamic>> _categories = [
    {'key': 'FOOD', 'label': 'Food', 'icon': Icons.restaurant},
    {'key': 'MEDICAL', 'label': 'Medical', 'icon': Icons.medical_services},
    {'key': 'SHELTER', 'label': 'Shelter', 'icon': Icons.home},
    {'key': 'EDUCATION', 'label': 'Education', 'icon': Icons.school},
    {'key': 'CLOTHING', 'label': 'Clothing', 'icon': Icons.checkroom},
    {'key': 'OTHER', 'label': 'Other', 'icon': Icons.category},
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.campaign;
    _title = TextEditingController(text: c.title);
    _desc = TextEditingController(text: c.description);
    _target = TextEditingController(text: c.targetAmount.toString());
    _location = TextEditingController(text: c.location ?? '');
    _category = c.category;
    _endDate = c.endDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _target.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1920,
      );
      if (picked == null || !mounted) return;
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _pickedFile = picked;
          _webImageBytes = bytes;
        });
      } else {
        setState(() {
          _pickedFile = picked;
          _webImageBytes = null;
        });
      }
    } catch (e) {
      if (mounted) _showError('Could not pick image: $e');
    }
  }

  void _clearImage() => setState(() {
        _pickedFile = null;
        _webImageBytes = null;
      });

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _endDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) setState(() => _endDate = date);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate == null) {
      _showError('Please select an end date');
      return;
    }

    setState(() => _loading = true);
    try {
      MultipartFile? imageFile;
      if (_pickedFile != null) {
        if (kIsWeb) {
          final bytes = _webImageBytes ?? await _pickedFile!.readAsBytes();
          imageFile =
              MultipartFile.fromBytes(bytes, filename: _pickedFile!.name);
        } else {
          imageFile = await MultipartFile.fromFile(
            _pickedFile!.path,
            filename: _pickedFile!.path.split('/').last,
          );
        }
      }

      final formData = FormData.fromMap({
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category,
        'target_amount': _target.text.trim(),
        'location': _location.text.trim(),
        'address': _location.text.trim(),
        'end_date': _endDate!.toIso8601String(),
        // Keep existing image if no new one picked
        if (imageFile != null)
          'image': imageFile
        else if (widget.campaign.imageUrl != null)
          'image_url': widget.campaign.imageUrl,
      });

      await CampaignService().updateCampaign(widget.campaign.id, formData);

      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Campaign updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // true = refresh list
      }
    } on DioException catch (e) {
      final apiErr = e.error as ApiException?;
      if (mounted) _showError(apiErr?.message ?? 'Failed to update campaign');
    } catch (e) {
      if (mounted) _showError('Something went wrong');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _buildImageArea(ColorScheme cs, TextTheme tt) {
    // New image picked on web
    if (kIsWeb && _webImageBytes != null) {
      return Stack(fit: StackFit.expand, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(_webImageBytes!, fit: BoxFit.cover),
        ),
        _clearBtn(),
      ]);
    }

    // New image picked on mobile
    if (!kIsWeb && _pickedFile != null) {
      return Stack(fit: StackFit.expand, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<Uint8List>(
            future: _pickedFile!.readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, fit: BoxFit.cover)
                : const Center(child: CircularProgressIndicator()),
          ),
        ),
        _clearBtn(),
      ]);
    }

    // Existing image from campaign
    if (widget.campaign.imageUrl != null) {
      return Stack(fit: StackFit.expand, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            widget.campaign.imageUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _emptyImageState(cs, tt),
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: Material(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _pickImage,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.edit, color: Colors.white, size: 20),
              ),
            ),
          ),
        ),
      ]);
    }

    return _emptyImageState(cs, tt);
  }

  Widget _emptyImageState(ColorScheme cs, TextTheme tt) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined,
              size: 48, color: cs.onSurfaceVariant),
          const SizedBox(height: 12),
          Text('Add Campaign Image',
              style: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text('Tap to upload (optional)',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ],
      );

  Widget _clearBtn() => Positioned(
        top: 8,
        right: 8,
        child: Material(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _clearImage,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.close, color: Colors.white, size: 20),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Campaign'),
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              // Image
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: _buildImageArea(cs, tt),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Campaign Title *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v!.trim().length < 5 ? 'Minimum 5 characters' : null,
              ),
              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _desc,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 4,
                maxLength: 500,
                validator: (v) =>
                    v!.trim().length < 20 ? 'Minimum 20 characters' : null,
              ),
              const SizedBox(height: 16),

              // Category
              DropdownButtonFormField<String>(
                value: _category,
                items: _categories
                    .map((e) => DropdownMenuItem<String>(
                          value: e['key'] as String,
                          child: Row(children: [
                            Icon(e['icon'] as IconData, size: 20),
                            const SizedBox(width: 12),
                            Text(e['label'] as String),
                          ]),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _category = v!),
                decoration: const InputDecoration(
                  labelText: 'Category *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // Target Amount
              TextFormField(
                controller: _target,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Target Amount *',
                  prefixText: 'PKR ',
                  helperText: 'Minimum PKR 1,000',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v!.isEmpty) return 'Required';
                  final amount = double.tryParse(v);
                  if (amount == null || amount < 1000)
                    return 'Minimum PKR 1,000';
                  if (amount > 100000000) return 'Maximum PKR 100M';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Location
              TextFormField(
                controller: _location,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Campaign Location *',
                  hintText: 'e.g. Karachi, Sindh',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Location is required' : null,
              ),
              const SizedBox(height: 24),

              // End Date
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  _endDate == null
                      ? 'Select End Date *'
                      : 'Ends: ${_endDate!.day}/${_endDate!.month}/${_endDate!.year}',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              const SizedBox(height: 32),

              // Save button
              FilledButton(
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Changes',
                        style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
