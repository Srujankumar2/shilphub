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
        expectedWage: 1500,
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
      expect(ranked.first.score, inInclusiveRange(0, 100));
      expect(ranked.first.score, greaterThan(ranked.last.score));
      expect(
        ranked.first.reasons.any((r) => r.contains('Meets wage expectation')),
        isTrue,
      );
    },
  );

  test(
    'rankWorkersForJob handles missing coords, empty skills & wage mismatch',
    () {
      final job = JobModel(
        id: 'j-missing',
        contractorId: 'c1',
        contractorName: 'Builder',
        title: 'General Labor',
        description: '',
        requiredSkills: const [],
        salary: 800,
        salaryUnit: 'day',
        location: 'Pune',
        workersRequired: 1,
        startDate: DateTime(2027, 2, 1),
        duration: '1 week',
        status: JobStatus.open,
        createdAt: DateTime(2026, 12, 20),
      );
      const worker = WorkerProfileModel(
        id: 'w-missing',
        profileId: 'p3',
        fullName: 'No Coords Worker',
        skills: [],
        experienceYears: 0,
        expectedWage: 5000,
        wageUnit: 'week',
        location: 'Pune',
        isAvailable: true,
        phoneNumber: '',
      );

      final ranked = ExplainableRecommendationEngine.rankWorkersForJob(
        job: job,
        workers: const [worker],
      );

      expect(ranked.single.score, inInclusiveRange(0, 100));
      expect(ranked.single.distanceKm, isNull);
      expect(
        ranked.single.reasons.any((r) => r.contains('Same area text match')),
        isTrue,
      );
      expect(
        ranked.single.reasons.any((r) => r.contains('Wage units differ')),
        isTrue,
      );
    },
  );

  test('rankJobsForWorker ranks matching high-paying nearby job first', () {
    const worker = WorkerProfileModel(
      id: 'w1',
      profileId: 'p1',
      fullName: 'Electrician',
      skills: ['Electrical', 'Wiring'],
      experienceYears: 5,
      expectedWage: 1100,
      wageUnit: 'day',
      location: 'Pune',
      isAvailable: true,
      phoneNumber: '',
      latitude: 18.52,
      longitude: 73.85,
    );

    final matchJob = JobModel(
      id: 'j-best',
      contractorId: 'c1',
      contractorName: 'Builder A',
      title: 'Site Wiring',
      description: '',
      requiredSkills: const ['Electrical', 'Wiring'],
      salary: 1200,
      salaryUnit: 'day',
      location: 'Pune',
      workersRequired: 2,
      startDate: DateTime(2027, 2, 1),
      duration: '10 days',
      status: JobStatus.open,
      createdAt: DateTime(2026, 12, 20),
      latitude: 18.53,
      longitude: 73.85,
    );
    final poorJob = JobModel(
      id: 'j-poor',
      contractorId: 'c2',
      contractorName: 'Builder B',
      title: 'Painting',
      description: '',
      requiredSkills: const ['Painting'],
      salary: 700,
      salaryUnit: 'day',
      location: 'Mumbai',
      workersRequired: 1,
      startDate: DateTime(2027, 2, 1),
      duration: '5 days',
      status: JobStatus.open,
      createdAt: DateTime(2026, 12, 20),
      latitude: 19.07,
      longitude: 72.87,
    );

    final ranked = ExplainableRecommendationEngine.rankJobsForWorker(
      worker: worker,
      jobs: [poorJob, matchJob],
    );

    expect(ranked.first.item.id, 'j-best');
    expect(ranked.first.score, greaterThan(ranked.last.score));
    expect(ranked.first.reasons, isNotEmpty);
  });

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
      expect(
        ranked.first.reasons.any((r) => r.contains('Verified supplier')),
        isTrue,
      );
    },
  );

  test(
    'recommendMaterials handles empty list and suggests distinct-supplier alternatives',
    () {
      expect(
        ExplainableRecommendationEngine.recommendMaterials(materials: const []),
        isEmpty,
      );

      const target = MaterialModel(
        id: 'm-target',
        supplierId: 's1',
        supplierName: 'Supplier 1',
        supplierPhone: '',
        name: 'OPC 53 Cement',
        category: 'Cement & Concrete',
        description: '',
        price: 400,
        unit: 'bag',
        quantity: 0,
        location: 'Pune',
      );
      const sameSupAlt = MaterialModel(
        id: 'm-same',
        supplierId: 's1',
        supplierName: 'Supplier 1',
        supplierPhone: '',
        name: 'PPC Cement',
        category: 'Cement & Concrete',
        description: '',
        price: 380,
        unit: 'bag',
        quantity: 50,
        location: 'Pune',
      );
      const otherSupAlt = MaterialModel(
        id: 'm-other',
        supplierId: 's2',
        supplierName: 'Supplier 2',
        supplierVerified: true,
        supplierPhone: '',
        name: 'OPC 53 Cement',
        category: 'Cement & Concrete',
        description: '',
        price: 395,
        unit: 'bag',
        quantity: 80,
        location: 'Pune',
      );
      const wrongCat = MaterialModel(
        id: 'm-steel',
        supplierId: 's3',
        supplierName: 'Steel Co',
        supplierPhone: '',
        name: 'TMT Bar',
        category: 'Steel & Rebar',
        description: '',
        price: 60000,
        unit: 'ton',
        quantity: 10,
        location: 'Pune',
      );

      final alts = ExplainableRecommendationEngine.suggestMaterialAlternatives(
        target: target,
        catalog: const [target, sameSupAlt, otherSupAlt, wrongCat],
        minQuantity: 20,
      );

      expect(alts.map((a) => a.item.id).toList(), ['m-other', 'm-same']);
    },
  );
}
