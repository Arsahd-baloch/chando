import '../../../core/utils/app_formatters.dart';

// ─── Goods Item model ─────────────────────────────────────────────────────────
class CampaignGoodsItem {
  final int id;
  final int campaignId;
  final String itemName;
  final String category; // food | medicine | clothes | other
  final int quantityNeeded;

  CampaignGoodsItem({
    required this.id,
    required this.campaignId,
    required this.itemName,
    required this.category,
    required this.quantityNeeded,
  });

  factory CampaignGoodsItem.fromJson(Map<String, dynamic> json) {
    return CampaignGoodsItem(
      id: _intValue(json['id']),
      campaignId: _intValue(json['campaign_id']),
      itemName: json['item_name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'other',
      quantityNeeded: _intValue(json['quantity_needed']),
    );
  }

  Map<String, dynamic> toJson() => {
        'item_name': itemName,
        'category': category,
        'quantity_needed': quantityNeeded,
      };
}

// ─── Main Campaign model ──────────────────────────────────────────────────────
class Campaign {
  final int id;
  final int ngoId;
  final String title;
  final String description;
  final String category;
  final String campaignType; // 'money' | 'goods'
  final String? condition; // 'new_only' | 'used_ok' — goods only
  final int targetAmount;
  final int raisedAmount;
  final String? imageUrl;
  final String? location;
  final String status;
  final String? orgName;
  final DateTime createdAt;
  final DateTime? endDate;
  final int donorCount;
  final List<CampaignGoodsItem> goodsItems; // goods campaigns only

  // Platform bank details — money campaigns only
  final String? platformBankName;
  final String? platformAccountTitle;
  final String? platformAccountNumber;
  final String? platformIban;

  Campaign({
    required this.id,
    required this.ngoId,
    required this.title,
    required this.description,
    required this.category,
    this.campaignType = 'money',
    this.condition,
    required this.targetAmount,
    required this.raisedAmount,
    this.imageUrl,
    this.location,
    required this.status,
    this.orgName,
    required this.createdAt,
    this.endDate,
    this.donorCount = 0,
    this.goodsItems = const [],
    this.platformBankName,
    this.platformAccountTitle,
    this.platformAccountNumber,
    this.platformIban,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) {
    // Parse goods items if present
    List<CampaignGoodsItem> goodsItems = [];
    if (json['goods_items'] != null && json['goods_items'] is List) {
      goodsItems = (json['goods_items'] as List)
          .map((e) => CampaignGoodsItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    return Campaign(
      id: _intValue(json['id']),
      ngoId: _intValue(json['ngo_id']),
      title: json['title']?.toString() ?? 'Untitled campaign',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'OTHER',
      campaignType: json['campaign_type']?.toString() ?? 'money',
      condition: _nullableString(json['condition']),
      targetAmount: AppFormatters.pkrInt(json['target_amount']),
      raisedAmount: AppFormatters.pkrInt(json['raised_amount']),
      imageUrl: _nullableString(json['image_url']),
      location: _nullableString(json['location']),
      status: json['status']?.toString() ?? 'ACTIVE',
      orgName: _nullableString(json['org_name']),
      createdAt: AppFormatters.parseDate(json['created_at']),
      endDate: AppFormatters.tryParseDate(json['end_date']),
      donorCount: _intValue(json['donor_count']),
      goodsItems: goodsItems,
      platformBankName: _nullableString(json['platform_bank_name']),
      platformAccountTitle: _nullableString(json['platform_account_title']),
      platformAccountNumber: _nullableString(json['platform_account_number']),
      platformIban: _nullableString(json['platform_iban']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ngo_id': ngoId,
        'title': title,
        'description': description,
        'category': category,
        'campaign_type': campaignType,
        'condition': condition,
        'target_amount': targetAmount,
        'raised_amount': raisedAmount,
        'image_url': imageUrl,
        'location': location,
        'status': status,
        'org_name': orgName,
        'created_at': createdAt.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'donor_count': donorCount,
        'goods_items': goodsItems.map((e) => e.toJson()).toList(),
        'platform_bank_name': platformBankName,
        'platform_account_title': platformAccountTitle,
        'platform_account_number': platformAccountNumber,
        'platform_iban': platformIban,
      };

  bool get isGoods => campaignType == 'goods';
  bool get isMoney => campaignType == 'money';

  double get progress =>
      targetAmount > 0 ? (raisedAmount / targetAmount).clamp(0.0, 1.0) : 0.0;

  int get percentRaised => (progress * 100).toInt();

  bool get isOpenForDonations =>
      status == 'ACTIVE' &&
      (endDate == null || endDate!.isAfter(DateTime.now()));

  int? get daysLeft {
    if (endDate == null) return null;
    final diff = endDate!.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }
}

// ─── Goods Donation model (donor's response to a goods campaign) ──────────────
class CampaignGoodsDonation {
  final int id;
  final int campaignId;
  final int donorId;
  final String itemName;
  final String? description;
  final int quantity;
  final String? imageUrl;
  final String location;
  final double? latitude;
  final double? longitude;
  final DateTime? expiresAt;
  final String status; // pending | received | rejected
  final DateTime createdAt;

  // Populated when NGO fetches donations
  final String? donorName;
  final String? donorEmail;
  final String? donorPhone;

  CampaignGoodsDonation({
    required this.id,
    required this.campaignId,
    required this.donorId,
    required this.itemName,
    this.description,
    required this.quantity,
    this.imageUrl,
    required this.location,
    this.latitude,
    this.longitude,
    this.expiresAt,
    required this.status,
    required this.createdAt,
    this.donorName,
    this.donorEmail,
    this.donorPhone,
  });

  factory CampaignGoodsDonation.fromJson(Map<String, dynamic> json) {
    return CampaignGoodsDonation(
      id: _intValue(json['id']),
      campaignId: _intValue(json['campaign_id']),
      donorId: _intValue(json['donor_id']),
      itemName: json['item_name']?.toString() ?? '',
      description: _nullableString(json['description']),
      quantity: _intValue(json['quantity']),
      imageUrl: _nullableString(json['image_url']),
      location: json['location']?.toString() ?? '',
      latitude: _doubleValue(json['latitude']),
      longitude: _doubleValue(json['longitude']),
      expiresAt: AppFormatters.tryParseDate(json['expires_at']),
      status: json['status']?.toString() ?? 'pending',
      createdAt: AppFormatters.parseDate(json['created_at']),
      donorName: _nullableString(json['donor_name']),
      donorEmail: _nullableString(json['donor_email']),
      donorPhone: _nullableString(json['donor_phone']),
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────
int _intValue(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString()) ?? 0;
}

double? _doubleValue(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}
