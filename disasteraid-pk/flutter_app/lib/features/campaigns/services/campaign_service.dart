import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../../core/utils/safe_data_handler.dart';
import '../models/campaign.dart';

class CampaignService {
  final _api = ApiClient();

  // ─── Campaigns ──────────────────────────────────────────────────────────────

  Future<List<Campaign>> getAllCampaigns(
      {String? category, String? campaignType}) async {
    try {
      final res = await _api.dio.get('/campaigns', queryParameters: {
        if (category != null) 'category': category,
        if (campaignType != null) 'campaign_type': campaignType,
      });
      final rows = SafeDataHandler.extractList(res.data);
      return rows
          .map((e) => Campaign.fromJson(SafeDataHandler.extractMap(e)))
          .toList();
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to load campaigns');
    }
  }

  Future<List<Campaign>> getMyCampaigns() async {
    try {
      final res = await _api.dio.get('/campaigns/my');
      final rows = SafeDataHandler.extractList(res.data);
      return rows
          .map((e) => Campaign.fromJson(SafeDataHandler.extractMap(e)))
          .toList();
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to load your campaigns');
    }
  }

  Future<Campaign> createCampaign(FormData formData) async {
    try {
      final res = await _api.dio.post('/campaigns', data: formData);
      return Campaign.fromJson(SafeDataHandler.extractMap(res.data));
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to create campaign');
    }
  }

  Future<Campaign> getCampaign(int id) async {
    try {
      final res = await _api.dio.get('/campaigns/$id');
      return Campaign.fromJson(SafeDataHandler.extractMap(res.data));
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Campaign not found');
    }
  }

  Future<Campaign> updateCampaign(int id, FormData formData) async {
    try {
      final res = await _api.dio.put('/campaigns/$id', data: formData);
      return Campaign.fromJson(SafeDataHandler.extractMap(res.data));
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to update campaign');
    }
  }

  Future<void> updateStatus(int id, String status) async {
    try {
      await _api.dio.patch('/campaigns/$id/status', data: {'status': status});
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to update status');
    }
  }

  Future<void> deleteCampaign(int id) async {
    try {
      await _api.dio.delete('/campaigns/$id');
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to delete campaign');
    }
  }

  // ─── Goods Donations ────────────────────────────────────────────────────────

  /// Donor submits a goods donation for a campaign
  Future<CampaignGoodsDonation> submitGoodsDonation({
    required int campaignId,
    required FormData formData,
  }) async {
    try {
      final res = await _api.dio.post(
        '/campaigns/$campaignId/goods-donate',
        data: formData,
      );
      return CampaignGoodsDonation.fromJson(
          SafeDataHandler.extractMap(res.data));
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to submit goods donation');
    }
  }

  /// NGO fetches all goods donations for their campaign
  Future<List<CampaignGoodsDonation>> getGoodsDonations(int campaignId) async {
    try {
      final res = await _api.dio.get('/campaigns/$campaignId/goods-donations');
      final rows = SafeDataHandler.extractList(res.data);
      return rows
          .map((e) =>
              CampaignGoodsDonation.fromJson(SafeDataHandler.extractMap(e)))
          .toList();
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to load goods donations');
    }
  }

  /// NGO marks a goods donation as received or rejected
  Future<void> updateGoodsDonationStatus({
    required int campaignId,
    required int donationId,
    required String status, // 'received' | 'rejected'
  }) async {
    try {
      await _api.dio.patch(
        '/campaigns/$campaignId/goods-donations/$donationId',
        data: {'status': status},
      );
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to update donation status');
    }
  }

  /// Donor checks their own goods donations for a campaign
  Future<List<CampaignGoodsDonation>> getMyGoodsDonations(
      int campaignId) async {
    try {
      final res =
          await _api.dio.get('/campaigns/$campaignId/goods-donations/my');
      final rows = SafeDataHandler.extractList(res.data);
      return rows
          .map((e) =>
              CampaignGoodsDonation.fromJson(SafeDataHandler.extractMap(e)))
          .toList();
    } on DioException catch (e) {
      throw e.error is ApiException
          ? e.error as ApiException
          : ApiException('Failed to load your donations');
    }
  }
}
