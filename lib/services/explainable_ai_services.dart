import 'dart:math' as math;

import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';

/// Explainable, transparent **rule-based** ranking for ShilpHub's two approved
/// AI features. Explicitly NOT a trained machine-learning model.
class RankedMatch<T> {
  const RankedMatch({
    required this.item,
    required this.score,
    required this.reasons,
    this.distanceKm,
  });

  final T item;

  /// Normalized score from 0 to 100.
  final int score;

  /// Human-readable factor breakdown explaining why this item ranked here.
  final List<String> reasons;

  /// Straight-line approximate distance in km when valid coordinates exist.
  final double? distanceKm;
}

abstract final class ExplainableRecommendationEngine {
  /// Feature 1: AI Worker–Job Matching (rule-based weighted score).
  ///
  /// Weights:
  /// - Skills overlap: 45 pts
  /// - Availability: 20 pts
  /// - Experience: 20 pts
  /// - Location proximity (approximate straight-line): 15 pts
  static List<RankedMatch<WorkerProfileModel>> rankWorkersForJob({
    required JobModel job,
    required List<WorkerProfileModel> workers,
  }) {
    final reqSkills = job.requiredSkills
        .map((s) => s.trim().toLowerCase())
        .toSet();

    final ranked = workers.map((w) {
      final reasons = <String>[];
      double total = 0;

      final wSkills = w.skills.map((s) => s.trim().toLowerCase()).toSet();
      final overlap = reqSkills.intersection(wSkills);
      final skillScore = reqSkills.isEmpty
          ? 22.0
          : (overlap.length / reqSkills.length) * 45.0;
      total += skillScore;
      reasons.add(
        overlap.isEmpty
            ? 'No exact skill overlap (0/45)'
            : '${overlap.length}/${reqSkills.length} matching skill(s) (+${skillScore.round()})',
      );

      if (w.isAvailable) {
        total += 20;
        reasons.add('Available now (+20)');
      } else {
        reasons.add('Currently occupied (+0)');
      }

      final expScore = math.min(20.0, w.experienceYears * 2.5);
      total += expScore;
      reasons.add('${w.experienceYears} yrs experience (+${expScore.round()})');

      double? distKm;
      if (job.latitude != null &&
          job.longitude != null &&
          w.latitude != null &&
          w.longitude != null) {
        distKm = GeoUtils.haversineDistanceKm(
          lat1: job.latitude,
          lng1: job.longitude,
          lat2: w.latitude,
          lng2: w.longitude,
        );
        if (distKm != null) {
          final proxScore = math.max(0.0, 15.0 * (1.0 - (distKm / 100.0)));
          total += proxScore;
          reasons.add(
            '~${distKm.toStringAsFixed(1)} km straight-line (+${proxScore.round()})',
          );
        }
      } else if (job.location.isNotEmpty &&
          w.location.toLowerCase().contains(job.location.toLowerCase())) {
        total += 10;
        reasons.add('Same area text match (+10)');
      }

      return RankedMatch<WorkerProfileModel>(
        item: w,
        score: total.round().clamp(0, 100),
        reasons: reasons,
        distanceKm: distKm,
      );
    }).toList();

    ranked.sort((a, b) => b.score.compareTo(a.score));
    return ranked;
  }

  /// Feature 2: AI Material & Supplier Recommendation (rule-based score).
  ///
  /// Weights:
  /// - Stock availability vs required quantity: 35 pts
  /// - Price competitiveness within filtered set: 30 pts
  /// - Location proximity (approximate straight-line): 25 pts
  /// - Verified supplier bonus: 10 pts
  static List<RankedMatch<MaterialModel>> recommendMaterials({
    required List<MaterialModel> materials,
    int? minQuantity,
    SavedAddressModel? siteLocation,
  }) {
    if (materials.isEmpty) return const [];
    final prices = materials.map((m) => m.price).toList();
    final minPrice = prices.reduce(math.min);
    final maxPrice = prices.reduce(math.max);
    final priceRange = maxPrice - minPrice;

    final ranked = materials.map((m) {
      final reasons = <String>[];
      double total = 0;

      final required = minQuantity ?? 1;
      if (m.quantity >= required) {
        total += 35;
        reasons.add('In stock (${m.quantity} ${m.unit}) (+35)');
      } else if (m.quantity > 0) {
        final partial = 35.0 * (m.quantity / required);
        total += partial;
        reasons.add(
          'Partial stock (${m.quantity}/$required ${m.unit}) (+${partial.round()})',
        );
      } else {
        reasons.add('Out of stock (+0)');
      }

      final priceScore = priceRange <= 0
          ? 20.0
          : 30.0 * (1.0 - ((m.price - minPrice) / priceRange));
      total += priceScore;
      reasons.add('Price competitiveness (+${priceScore.round()})');

      double? distKm = m.distanceKm;
      if (distKm == null &&
          siteLocation != null &&
          siteLocation.hasValidCoordinates &&
          m.latitude != null &&
          m.longitude != null) {
        distKm = GeoUtils.haversineDistanceKm(
          lat1: siteLocation.latitude,
          lng1: siteLocation.longitude,
          lat2: m.latitude,
          lng2: m.longitude,
        );
      }
      if (distKm != null) {
        final proxScore = math.max(0.0, 25.0 * (1.0 - (distKm / 100.0)));
        total += proxScore;
        reasons.add(
          '~${distKm.toStringAsFixed(1)} km straight-line (+${proxScore.round()})',
        );
      }

      if (m.supplierVerified) {
        total += 10;
        reasons.add('Verified supplier (+10)');
      }

      return RankedMatch<MaterialModel>(
        item: m,
        score: total.round().clamp(0, 100),
        reasons: reasons,
        distanceKm: distKm,
      );
    }).toList();

    ranked.sort((a, b) => b.score.compareTo(a.score));
    return ranked;
  }
}
