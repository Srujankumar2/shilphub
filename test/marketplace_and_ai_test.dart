import 'package:flutter_test/flutter_test.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/services/explainable_ai_services.dart';

void main() {
  test('MaterialModel maps safe columns and keeps warehouse private', () {
    final m = MaterialModel.fromSupabase(
      const {
        'id': 'm-1',
        'supplier_id': 's-1',
        'name': 'OPC 53 Cement',
        'category': 'Cement & Concrete',
        'price': 410,
        'unit': 'bag',
        'quantity': 200,
        'location': 'Pune',
        'approx_latitude': 18.53,
        'approx_longitude': 73.84,
      },
      publicProfile: const {
        'full_name': 'Shree Traders',
        'company_name': 'Shree Building Supply',
        'is_verified': true,
      },
      distanceKm: 4.2,
    );

    expect(m.supplierName, 'Shree Building Supply');
    expect(m.supplierVerified, isTrue);
    expect(m.supplierPhone, isEmpty);
    expect(m.distanceKm, 4.2);
    expect(m.toInsertPayload()['quantity'], 200);
    expect(m.toUpdatePayload().containsKey('supplier_id'), isFalse);
  });

  test('EquipmentModel maps rental_price and price_unit safely', () {
    final e = EquipmentModel.fromSupabase(
      const {
        'id': 'e-1',
        'owner_id': 'o-1',
        'name': 'Excavator 20T',
        'category': 'Excavators',
        'rental_price': 10000,
        'price_unit': 'daily',
        'is_available': true,
        'location': 'Pune',
      },
      publicProfile: const {'full_name': 'Apex Fleet', 'is_verified': true},
    );

    expect(e.ownerName, 'Apex Fleet');
    expect(e.priceUnit, PriceUnit.daily);
    expect(e.toInsertPayload()['rental_price'], 10000);
    expect(e.toInsertPayload()['price_unit'], 'daily');
  });

  test(
    'Explainable Worker-Job Matching ranks best match first with reasons',
    () {
      final job = JobModel(
        id: 'j1',
        contractorId: 'c1',
        contractorName: 'Builder',
        title: 'RCC Slab',
        description: 'Need masons',
        requiredSkills: const ['Masonry'],
        salary: 1000,
        salaryUnit: 'day',
        location: 'Pune',
        workersRequired: 2,
        startDate: DateTime(2027, 1, 10),
        duration: '2 weeks',
        status: JobStatus.open,
        createdAt: DateTime(2026, 12, 20),
        latitude: 18.52,
        longitude: 73.85,
      );

      const strongWorker = WorkerProfileModel(
        id: 'w1',
        profileId: 'p1',
        fullName: 'Strong Mason',
        skills: ['Masonry'],
        experienceYears: 8,
        expectedWage: 950,
        wageUnit: 'day',
        location: 'Pune',
        isAvailable: true,
        phoneNumber: '',
        latitude: 18.53,
        longitude: 73.86,
      );
      const weakWorker = WorkerProfileModel(
        id: 'w2',
        profileId: 'p2',
        fullName: 'Busy Painter',
        skills: ['Painting'],
        experienceYears: 1,
        expectedWage: 700,
        wageUnit: 'day',
        location: 'Mumbai',
        isAvailable: false,
        phoneNumber: '',
        latitude: 19.07,
        longitude: 72.87,
      );

      final ranked = ExplainableRecommendationEngine.rankWorkersForJob(
        job: job,
        workers: const [weakWorker, strongWorker],
      );

      expect(ranked.first.item.id, 'w1');
      expect(ranked.first.score, greaterThan(ranked.last.score));
      expect(ranked.first.reasons, isNotEmpty);
    },
  );

  test(
    'Explainable Material Recommendation prioritizes stock, price, distance',
    () {
      const site = SavedAddressModel(
        id: 'a1',
        userId: 'u1',
        label: 'Site',
        addressType: AddressType.constructionSite,
        formattedAddress: 'Baner, Pune',
        city: 'Pune',
        latitude: 18.56,
        longitude: 73.79,
      );

      const best = MaterialModel(
        id: 'm-best',
        supplierId: 's1',
        supplierName: 'Near Verified',
        supplierVerified: true,
        supplierPhone: '',
        name: 'Cement',
        category: 'Cement & Concrete',
        description: '',
        price: 390,
        unit: 'bag',
        quantity: 100,
        location: 'Pune',
        latitude: 18.55,
        longitude: 73.80,
      );
      const worst = MaterialModel(
        id: 'm-worst',
        supplierId: 's2',
        supplierName: 'Far Expensive',
        supplierPhone: '',
        name: 'Cement',
        category: 'Cement & Concrete',
        description: '',
        price: 520,
        unit: 'bag',
        quantity: 0,
        location: 'Mumbai',
        latitude: 19.07,
        longitude: 72.87,
      );

      final ranked = ExplainableRecommendationEngine.recommendMaterials(
        materials: const [worst, best],
        minQuantity: 20,
        siteLocation: site,
      );

      expect(ranked.first.item.id, 'm-best');
      expect(ranked.first.score, greaterThan(ranked.last.score));
    },
  );
}
