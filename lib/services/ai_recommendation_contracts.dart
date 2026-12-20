import 'package:shilphub/models/saved_address_model.dart';

/// Shared proximity-aware contracts for **exactly two** approved AI features.
///
/// Implementation runs server-side (Phase 10) via Supabase Edge Functions so
/// private API keys never ship in Flutter Web or Android clients.
/// There is NO AI Assistant or chatbot contract.

class WorkerJobMatchRequest {
  const WorkerJobMatchRequest({
    this.jobId,
    this.workerId,
    this.referenceLocation,
    this.maxDistanceKm,
  });

  final String? jobId;
  final String? workerId;
  final GeoPoint? referenceLocation;
  final double? maxDistanceKm;
}

class WorkerJobMatchResult {
  const WorkerJobMatchResult({
    required this.entityId,
    required this.score,
    this.distanceKm,
    this.isRoadDistance = false,
  });

  final String entityId;
  final double score;
  final double? distanceKm;
  final bool isRoadDistance;
}

abstract interface class WorkerJobMatchingService {
  bool get isLive;

  Future<List<WorkerJobMatchResult>> rankMatches(WorkerJobMatchRequest request);
}

class MaterialSupplierRecommendationRequest {
  const MaterialSupplierRecommendationRequest({
    required this.category,
    this.minQuantity,
    this.siteLocation,
    this.maxDistanceKm,
  });

  final String category;
  final int? minQuantity;
  final GeoPoint? siteLocation;
  final double? maxDistanceKm;
}

class MaterialSupplierRecommendationResult {
  const MaterialSupplierRecommendationResult({
    required this.materialId,
    required this.supplierId,
    required this.score,
    this.distanceKm,
    this.isRoadDistance = false,
  });

  final String materialId;
  final String supplierId;
  final double score;
  final double? distanceKm;
  final bool isRoadDistance;
}

abstract interface class MaterialSupplierRecommendationService {
  bool get isLive;

  Future<List<MaterialSupplierRecommendationResult>> recommend(
    MaterialSupplierRecommendationRequest request,
  );
}
