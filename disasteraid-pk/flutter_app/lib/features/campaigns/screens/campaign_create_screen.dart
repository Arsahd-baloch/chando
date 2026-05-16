import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../models/campaign.dart';
import '../services/campaign_service.dart';

class CampaignCreateScreen extends StatefulWidget {
  const CampaignCreateScreen({super.key});
  @override
  State<CampaignCreateScreen> createState() => _CampaignCreateScreenState();
}

class _CampaignCreateScreenState extends State<CampaignCreateScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Shared fields ──────────────────────────────────────────────────────────
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _location = TextEditingController();
  String _category = 'FOOD';
  DateTime? _endDate;
  XFile? _pickedFile;
  Uint8List? _webImageBytes;
  bool _loading = false;
  final _picker = ImagePicker();

  // ── Campaign type toggle ───────────────────────────────────────────────────
  String _campaignType = 'money'; // 'money' | 'goods'

  // ── Money-only fields ──────────────────────────────────────────────────────
  final _target = TextEditingController();

  // ── Goods-only fields ──────────────────────────────────────────────────────
  String _condition = 'used_ok'; // 'new_only' | 'used_ok'
  final List<_GoodsItem> _goodsItems = [];

  // ── Category options ───────────────────────────────────────────────────────
  final List<Map<String, dynamic>> _categories = [
    {'key': 'FOOD', 'label': 'Food', 'icon': Icons.restaurant},
    {'key': 'MEDICAL', 'label': 'Medical', 'icon': Icons.medical_services},
    {'key': 'SHELTER', 'label': 'Shelter', 'icon': Icons.home},
    {'key': 'EDUCATION', 'label': 'Education', 'icon': Icons.school},
    {'key': 'CLOTHING', 'label': 'Clothing', 'icon': Icons.checkroom},
    {'key': 'OTHER', 'label': 'Other', 'icon': Icons.category},
  ];

  final List<Map<String, dynamic>> _itemCategories = [
    {'key': 'food', 'label': 'Food', 'icon': Icons.restaurant},
    {'key': 'medicine', 'label': 'Medicine', 'icon': Icons.medical_services},
    {'key': 'clothes', 'label': 'Clothes', 'icon': Icons.checkroom},
    {'key': 'other', 'label': 'Other', 'icon': Icons.category},
  ];

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _target.dispose();
    _location.dispose();
    super.dispose();
  }

  // ── Image picking ──────────────────────────────────────────────────────────
  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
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

  // ── Date picker ────────────────────────────────────────────────────────────
  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) setState(() => _endDate = date);
  }

  // ── Add goods item dialog ──────────────────────────────────────────────────
  void _showAddItemDialog({_GoodsItem? editing, int? editIndex}) {
    final nameCtrl = TextEditingController(text: editing?.itemName ?? '');
    final qtyCtrl =
        TextEditingController(text: editing?.quantityNeeded.toString() ?? '');
    String selectedCat = editing?.category ?? 'food';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(editing == null ? 'Add Item' : 'Edit Item'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Item Name *',
                  hintText: 'e.g. Blankets, Rice bags',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedCat,
                decoration: const InputDecoration(
                  labelText: 'Category *',
                  border: OutlineInputBorder(),
                ),
                items: _itemCategories
                    .map((e) => DropdownMenuItem<String>(
                          value: e['key'] as String,
                          child: Row(children: [
                            Icon(e['icon'] as IconData, size: 18),
                            const SizedBox(width: 8),
                            Text(e['label'] as String),
                          ]),
                        ))
                    .toList(),
                onChanged: (v) => setS(() => selectedCat = v!),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Quantity Needed *',
                  hintText: 'e.g. 100',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (name.isEmpty || qty < 1) return;
                setState(() {
                  if (editing == null) {
                    _goodsItems.add(_GoodsItem(
                      itemName: name,
                      category: selectedCat,
                      quantityNeeded: qty,
                    ));
                  } else {
                    _goodsItems[editIndex!] = _GoodsItem(
                      itemName: name,
                      category: selectedCat,
                      quantityNeeded: qty,
                    );
                  }
                });
                Navigator.pop(ctx);
              },
              child: Text(editing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate == null) {
      _showError('Please select campaign end date');
      return;
    }

    if (_campaignType == 'goods' && _goodsItems.isEmpty) {
      _showError('Add at least one item for a goods campaign');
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

      final Map<String, dynamic> fields = {
        'campaign_type': _campaignType,
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category,
        'location': _location.text.trim(),
        'address': _location.text.trim(),
        'end_date': _endDate!.toIso8601String(),
        if (imageFile != null) 'image': imageFile,
      };

      if (_campaignType == 'money') {
        fields['target_amount'] = _target.text.trim();
      } else {
        fields['condition'] = _condition;
        // Send items as JSON string (multipart form requirement)
        fields['items'] = jsonEncode(
          _goodsItems.map((e) => e.toJson()).toList(),
        );
      }

      final formData = FormData.fromMap(fields);
      await CampaignService().createCampaign(formData);

      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Campaign created successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } on DioException catch (e) {
      final apiErr = e.error as ApiException?;
      if (mounted) _showError(apiErr?.message ?? 'Failed to create campaign');
    } catch (e) {
      if (mounted) _showError('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Image area widget ──────────────────────────────────────────────────────
  Widget _buildImageArea(ColorScheme cs, TextTheme tt) {
    if (kIsWeb && _webImageBytes != null) {
      return Stack(fit: StackFit.expand, children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(_webImageBytes!, fit: BoxFit.cover)),
        _clearBtn(),
      ]);
    }
    if (!kIsWeb && _pickedFile != null) {
      return Stack(fit: StackFit.expand, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<Uint8List>(
            future: _pickedFile!.readAsBytes(),
            builder: (context, snap) => snap.hasData
                ? Image.memory(snap.data!, fit: BoxFit.cover)
                : const Center(child: CircularProgressIndicator()),
          ),
        ),
        _clearBtn(),
      ]);
    }
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.add_photo_alternate_outlined,
          size: 48, color: cs.onSurfaceVariant),
      const SizedBox(height: 12),
      Text('Add Campaign Image',
          style: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 4),
      Text('Tap to upload (optional)',
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
    ]);
  }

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
                child: Icon(Icons.close, color: Colors.white, size: 20)),
          ),
        ),
      );

  // ── BUILD ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
          title: const Text('Create Campaign'), scrolledUnderElevation: 0),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              // ── Campaign Type Toggle ───────────────────────────────────────
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  _typeTab('money', Icons.attach_money, 'Money', cs),
                  _typeTab('goods', Icons.inventory_2_outlined, 'Goods', cs),
                ]),
              ),
              const SizedBox(height: 8),
              Text(
                _campaignType == 'money'
                    ? 'Collect monetary donations for your cause'
                    : 'Collect physical items like food, clothes, medicine',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              // ── Image ──────────────────────────────────────────────────────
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

              // ── Shared: Title ──────────────────────────────────────────────
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Campaign Title *',
                  hintText: 'e.g. Flood Relief for Sindh',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v!.trim().length < 5 ? 'Minimum 5 characters' : null,
              ),
              const SizedBox(height: 16),

              // ── Shared: Description ────────────────────────────────────────
              TextFormField(
                controller: _desc,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  hintText: 'Describe the cause and how donations will be used',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 4,
                maxLength: 500,
                validator: (v) =>
                    v!.trim().length < 20 ? 'Minimum 20 characters' : null,
              ),
              const SizedBox(height: 16),

              // ── Shared: Category ───────────────────────────────────────────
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

              // ── MONEY: Target Amount ───────────────────────────────────────
              if (_campaignType == 'money') ...[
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
                    if (amount == null || amount < 1000) {
                      return 'Minimum PKR 1,000';
                    }
                    if (amount > 100000000) return 'Maximum PKR 100M';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],

              // ── GOODS: Items list ──────────────────────────────────────────
              if (_campaignType == 'goods') ...[
                // Condition selector
                Text('Item Condition *', style: tt.labelLarge),
                const SizedBox(height: 8),
                Row(children: [
                  _conditionChip('used_ok', 'Used OK', Icons.recycling),
                  const SizedBox(width: 8),
                  _conditionChip(
                      'new_only', 'New Only', Icons.new_releases_outlined),
                ]),
                const SizedBox(height: 20),

                // Items header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Items Needed *', style: tt.labelLarge),
                    FilledButton.tonal(
                      onPressed: _showAddItemDialog,
                      child:
                          const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add, size: 16),
                        SizedBox(width: 4),
                        Text('Add Item'),
                      ]),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (_goodsItems.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(children: [
                      Icon(Icons.inventory_2_outlined,
                          color: cs.onSurfaceVariant),
                      const SizedBox(width: 12),
                      Text('No items added yet',
                          style: tt.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant)),
                    ]),
                  )
                else
                  Column(
                    children: _goodsItems.asMap().entries.map((entry) {
                      final i = entry.key;
                      final item = entry.value;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cs.primaryContainer,
                            child: Icon(_itemCategoryIcon(item.category),
                                color: cs.primary, size: 20),
                          ),
                          title: Text(item.itemName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              '${item.category.toUpperCase()} • Qty: ${item.quantityNeeded}'),
                          trailing:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => _showAddItemDialog(
                                  editing: item, editIndex: i),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  size: 20, color: cs.error),
                              onPressed: () =>
                                  setState(() => _goodsItems.removeAt(i)),
                            ),
                          ]),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 16),
              ],

              // ── Shared: Location ───────────────────────────────────────────
              TextFormField(
                controller: _location,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: _campaignType == 'goods'
                      ? 'Pickup / Drop-off Location *'
                      : 'Campaign Location *',
                  hintText: 'e.g. Karachi, Sindh',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: const OutlineInputBorder(),
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Location is required' : null,
              ),
              const SizedBox(height: 24),

              // ── Shared: End Date ───────────────────────────────────────────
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

              // ── Submit ─────────────────────────────────────────────────────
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
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Create Campaign',
                        style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helper widgets ─────────────────────────────────────────────────────────
  Widget _typeTab(String type, IconData icon, String label, ColorScheme cs) {
    final selected = _campaignType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _campaignType = type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? cs.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon,
                size: 18, color: selected ? cs.onPrimary : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                )),
          ]),
        ),
      ),
    );
  }

  Widget _conditionChip(String value, String label, IconData icon) {
    final selected = _condition == value;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _condition = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? cs.primary : cs.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon,
                size: 16, color: selected ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                )),
          ]),
        ),
      ),
    );
  }

  IconData _itemCategoryIcon(String cat) {
    switch (cat) {
      case 'food':
        return Icons.restaurant;
      case 'medicine':
        return Icons.medical_services;
      case 'clothes':
        return Icons.checkroom;
      default:
        return Icons.category;
    }
  }
}

// ── Local goods item state model ───────────────────────────────────────────────
class _GoodsItem {
  final String itemName;
  final String category;
  final int quantityNeeded;

  _GoodsItem({
    required this.itemName,
    required this.category,
    required this.quantityNeeded,
  });

  Map<String, dynamic> toJson() => {
        'item_name': itemName,
        'category': category,
        'quantity_needed': quantityNeeded,
      };
}
