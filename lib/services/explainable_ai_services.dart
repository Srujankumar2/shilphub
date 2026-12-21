import 'dart:math' as math;

import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';

/// Explainable, transparent **rule-based** ranking for ShilpHub's two approved
/// AI features. Explicitly NOT a trained machine-learning model.
///
/// Privacy invariants:
/// - Never reads private `warehouse_address`, `yard_address`, email, or phone.
/// - Distance uses rounded public approximate coordinates via Haversine formula.
/// - Zero fabricated ratings, random scores, or hardcoded recommendations.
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
  static String _norm(String s) => s.trim().toLowerCase();

  /// Computes normalized wage alignment score out of [maxPts] when both values
  /// are positive and use the same billing unit. Returns neutral half-credit
  /// when data is missing or units cannot be compared directly.
  static ({double points, String reason}) _wageAlignment({
    required double jobSalary,
    required String jobUnit,
    required double expectedWage,
    required String wageUnit,
    double maxPts = 15.0,
  }) {
    final jUnit = _norm(jobUnit);
    final wUnit = _norm(wageUnit);

    if (jobSalary <= 0 || expectedWage <= 0 || jUnit.isEmpty || wUnit.isEmpty) {
      final neutral = maxPts * 0.5;
      return (
        points: neutral,
        reason: 'Wage preference incomplete (+${neutral.round()})',
      );
    }

    if (jUnit != wUnit) {
      final neutral = maxPts * 0.5;
      return (
        points: neutral,
        reason:
            'Wage units differ ($jUnit vs $wUnit) — neutral (+${neutral.round()})',
      );
    }

    if (jobSalary >= expectedWage) {
      return (
        points: maxPts,
        reason:
            'Meets wage expectation (₹${jobSalary.round()}/$jUnit ≥ ₹${expectedWage.round()}/$wUnit) (+${maxPts.round()})',
      );
    }

    final ratio = (jobSalary / expectedWage).clamp(0.0, 1.0);
    final pts = maxPts * ratio;
    return (
      points: pts,
      reason:
          'Below expected wage (₹${jobSalary.round()} vs ₹${expectedWage.round()}/$wUnit) (+${pts.round()})',
    );
  }

  static int _compareNullableDoubleAsc(double? a, double? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  /// Feature 1A: AI Worker–Job Matching — rank workers for a given job.
  ///
  /// Normalized weights (total = 100):
  /// - Skills overlap: 40 pts (neutral 20 pts when job specifies no skills)
  /// - Availability: 15 pts
  /// - Experience: 15 pts (`min(15, experienceYears * 2.0)`)
  /// - Location proximity (approximate straight-line): 15 pts
  /// - Wage preference alignment: 15 pts (neutral 8 pts if missing/mismatched)
  static List<RankedMatch<WorkerProfileModel>> rankWorkersForJob({
    required JobModel job,
    required List<WorkerProfileModel> workers,
  }) {
    if (workers.isEmpty) return const [];

    final reqSkills = job.requiredSkills
        .map(_norm)
        .where((s) => s.isNotEmpty)
        .toSet();

    final ranked = workers.map((w) {
      final reasons = <String>[];
      double total = 0;

      // 1. Skills overlap (40 pts)
      final wSkills = w.skills.map(_norm).where((s) => s.isNotEmpty).toSet();
      final overlap = reqSkills.intersection(wSkills);
      final skillScore = reqSkills.isEmpty
          ? 20.0
          : (overlap.length / reqSkills.length) * 40.0;
      total += skillScore;
      if (reqSkills.isEmpty) {
        reasons.add('Job specifies no required skills — neutral (+20)');
      } else if (overlap.isEmpty) {
        reasons.add('No exact skill overlap (0/40)');
      } else {
        reasons.add(
          '${overlap.length}/${reqSkills.length} matching skill(s) (+${skillScore.round()})',
        );
      }

      // 2. Availability (15 pts)
      if (w.isAvailable) {
        total += 15.0;
        reasons.add('Available now (+15)');
      } else {
        reasons.add('Currently occupied (+0)');
      }

      // 3. Experience (15 pts)
      final years = w.experienceYears < 0 ? 0 : w.experienceYears;
      final expScore = math.min(15.0, years * 2.0);
      total += expScore;
      reasons.add('$years yr(s) experience (+${expScore.round()})');

      // 4. Location proximity (15 pts)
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
        } else {
          reasons.add('Location coordinates unavailable (+0)');
        }
      } else if (_norm(job.location).isNotEmpty &&
          _norm(w.location).isNotEmpty &&
          (_norm(w.location).contains(_norm(job.location)) ||
              _norm(job.location).contains(_norm(w.location)))) {
        total += 10.0;
        reasons.add('Same area text match (+10)');
      } else {
        reasons.add('Location not provided (+0)');
      }

      // 5. Wage preference alignment (15 pts)
      final wage = _wageAlignment(
        jobSalary: job.salary,
        jobUnit: job.salaryUnit,
        expectedWage: w.expectedWage,
        wageUnit: w.wageUnit,
        maxPts: 15.0,
      );
      total += wage.points;
      reasons.add(wage.reason);

      return RankedMatch<WorkerProfileModel>(
        item: w,
        score: total.round().clamp(0, 100),
        reasons: reasons,
        distanceKm: distKm,
      );
    }).toList();

    ranked.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      final distCmp = _compareNullableDoubleAsc(a.distanceKm, b.distanceKm);
      if (distCmp != 0) return distCmp;
      return b.item.experienceYears.compareTo(a.item.experienceYears);
    });
    return ranked;
  }

  /// Feature 1B: AI Worker–Job Matching — rank open jobs for a given worker.
  ///
  /// Uses the same normalized 100-point rubric as [rankWorkersForJob] so
  /// contractor-side and worker-side recommendations are consistent.
  static List<RankedMatch<JobModel>> rankJobsForWorker({
    required WorkerProfileModel worker,
    required List<JobModel> jobs,
  }) {
    if (jobs.isEmpty) return const [];

    final wSkills = worker.skills.map(_norm).where((s) => s.isNotEmpty).toSet();

    final ranked = jobs.map((j) {
      final reasons = <String>[];
      double total = 0;

      // 1. Skills overlap (40 pts)
      final reqSkills = j.requiredSkills
          .map(_norm)
          .where((s) => s.isNotEmpty)
          .toSet();
      final overlap = reqSkills.intersection(wSkills);
      final skillScore = reqSkills.isEmpty
          ? 20.0
          : (overlap.length / reqSkills.length) * 40.0;
      total += skillScore;
      if (reqSkills.isEmpty) {
        reasons.add('No specific skills required — neutral (+20)');
      } else if (overlap.isEmpty) {
        reasons.add('No exact skill overlap (0/40)');
      } else {
        reasons.add(
          '${overlap.length}/${reqSkills.length} matching skill(s) (+${skillScore.round()})',
        );
      }

      // 2. Worker availability readiness (15 pts)
      if (worker.isAvailable) {
        total += 15.0;
        reasons.add('Worker marked available (+15)');
      } else {
        reasons.add('Worker currently occupied (+0)');
      }

      // 3. Worker experience baseline (15 pts)
      final years = worker.experienceYears < 0 ? 0 : worker.experienceYears;
      final expScore = math.min(15.0, years * 2.0);
      total += expScore;
      reasons.add('$years yr(s) experience (+${expScore.round()})');

      // 4. Location proximity (15 pts)
      double? distKm;
      if (j.latitude != null &&
          j.longitude != null &&
          worker.latitude != null &&
          worker.longitude != null) {
        distKm = GeoUtils.haversineDistanceKm(
          lat1: worker.latitude,
          lng1: worker.longitude,
          lat2: j.latitude,
          lng2: j.longitude,
        );
        if (distKm != null) {
          final proxScore = math.max(0.0, 15.0 * (1.0 - (distKm / 100.0)));
          total += proxScore;
          reasons.add(
            '~${distKm.toStringAsFixed(1)} km straight-line (+${proxScore.round()})',
          );
        } else {
          reasons.add('Location coordinates unavailable (+0)');
        }
      } else if (_norm(j.location).isNotEmpty &&
          _norm(worker.location).isNotEmpty &&
          (_norm(j.location).contains(_norm(worker.location)) ||
              _norm(worker.location).contains(_norm(j.location)))) {
        total += 10.0;
        reasons.add('Same area text match (+10)');
      } else {
        reasons.add('Location not provided (+0)');
      }

      // 5. Wage preference alignment (15 pts)
      final wage = _wageAlignment(
        jobSalary: j.salary,
        jobUnit: j.salaryUnit,
        expectedWage: worker.expectedWage,
        wageUnit: worker.wageUnit,
        maxPts: 15.0,
      );
      total += wage.points;
      reasons.add(wage.reason);

      return RankedMatch<JobModel>(
        item: j,
        score: total.round().clamp(0, 100),
        reasons: reasons,
        distanceKm: distKm,
      );
    }).toList();

    ranked.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      final distCmp = _compareNullableDoubleAsc(a.distanceKm, b.distanceKm);
      if (distCmp != 0) return distCmp;
      return b.item.salary.compareTo(a.item.salary);
    });
    return ranked;
  }

  /// Feature 2A: AI Material & Supplier Recommendation (rule-based score).
  ///
  /// Normalized weights (total = 100):
  /// - Stock availability vs required quantity: 35 pts
  /// - Price competitiveness within candidate set: 30 pts
  /// - Location proximity (approximate straight-line): 25 pts
  /// - Verified supplier bonus: 10 pts
  ///
  /// Optional [preferredCategory] and [queryName] narrow the candidate set
  /// before relative price normalization so comparisons stay meaningful.
  static List<RankedMatch<MaterialModel>> recommendMaterials({
    required List<MaterialModel> materials,
    int? minQuantity,
    SavedAddressModel? siteLocation,
    String? preferredCategory,
    String? queryName,
  }) {
    if (materials.isEmpty) return const [];

    final catNorm = preferredCategory != null ? _norm(preferredCategory) : '';
    final nameNorm = queryName != null ? _norm(queryName) : '';

    var candidates = materials;
    if (catNorm.isNotEmpty) {
      final catMatches = candidates
          .where((m) => _norm(m.category) == catNorm)
          .toList();
      if (catMatches.isNotEmpty) candidates = catMatches;
    }
    if (nameNorm.isNotEmpty) {
      final nameMatches = candidates
          .where((m) => _norm(m.name).contains(nameNorm))
          .toList();
      if (nameMatches.isNotEmpty) candidates = nameMatches;
    }

    final prices = candidates.map((m) => m.price).toList();
    final minPrice = prices.reduce(math.min);
    final maxPrice = prices.reduce(math.max);
    final priceRange = maxPrice - minPrice;
    final required = (minQuantity == null || minQuantity <= 0) ? 1 : minQuantity;

    final ranked = candidates.map((m) {
      final reasons = <String>[];
      double total = 0;

      // 1. Stock availability vs required quantity (35 pts)
      if (m.quantity >= required) {
        total += 35.0;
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

      // 2. Price competitiveness within candidate set (30 pts)
      final priceScore = priceRange <= 0
          ? 20.0
          : 30.0 * (1.0 - ((m.price - minPrice) / priceRange));
      total += priceScore;
      reasons.add(
        priceRange <= 0
            ? 'Single price tier — neutral (+20)'
            : 'Price competitiveness (+${priceScore.round()})',
      );

      // 3. Location proximity (25 pts)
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
      } else {
        reasons.add('Distance unavailable (+0)');
      }

      // 4. Verified supplier bonus (10 pts; real profile flag only)
      if (m.supplierVerified) {
        total += 10.0;
        reasons.add('Verified supplier (+10)');
      } else {
        reasons.add('Unverified supplier (+0)');
      }

      return RankedMatch<MaterialModel>(
        item: m,
        score: total.round().clamp(0, 100),
        reasons: reasons,
        distanceKm: distKm,
      );
    }).toList();

    ranked.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      final distCmp = _compareNullableDoubleAsc(a.distanceKm, b.distanceKm);
      if (distCmp != 0) return distCmp;
      return a.item.price.compareTo(b.item.price);
    });
    return ranked;
  }

  /// Feature 2B: Suggest alternative in-stock materials/suppliers in the same
  /// category as [target], excluding the target listing itself and preferring
  /// distinct suppliers. Uses only live/provided catalog records.
  static List<RankedMatch<MaterialModel>> suggestMaterialAlternatives({
    required MaterialModel target,
    required List<MaterialModel> catalog,
    int? minQuantity,
    SavedAddressModel? siteLocation,
    int limit = 5,
  }) {
    if (catalog.isEmpty || limit <= 0) return const [];
    final targetCat = _norm(target.category);

    final sameCat = catalog
        .where(
          (m) =>
              m.id != target.id &&
              m.quantity > 0 &&
              _norm(m.category) == targetCat,
        )
        .toList();
    if (sameCat.isEmpty) return const [];

    // Prefer different suppliers first, then same-supplier alternatives.
    final ranked = recommendMaterials(
      materials: sameCat,
      minQuantity: minQuantity,
      siteLocation: siteLocation,
    );

    final otherSupplier = ranked
        .where((r) => r.item.supplierId != target.supplierId)
        .toList();
    final sameSupplier = ranked
        .where((r) => r.item.supplierId == target.supplierId)
        .toList();

    return [...otherSupplier, ...sameSupplier].take(limit).toList();
  }
}
