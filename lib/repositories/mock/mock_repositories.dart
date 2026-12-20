import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/chat_models.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/mock/mock_data.dart';

/// Mock repositories for UI demonstration only (Phases 1–3).
///
/// Write operations intentionally throw [BackendNotConnectedException] so the
/// UI never fabricates a false backend success message before Supabase is live.
class MockWorkerRepository implements WorkerRepository {
  const MockWorkerRepository();

  @override
  Future<List<WorkerProfileModel>> getWorkers({
    String? query,
    String? skill,
    bool? availableOnly,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    return MockData.workers.where((w) {
      if (availableOnly == true && !w.isAvailable) return false;
      if (skill != null && skill.isNotEmpty && !w.skills.contains(skill)) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack = '${w.fullName} ${w.location} ${w.skills.join(' ')}'
            .toLowerCase();
        return haystack.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Future<WorkerProfileModel?> getWorkerById(String id) async {
    for (final w in MockData.workers) {
      if (w.id == id) return w;
    }
    return null;
  }

  @override
  Future<WorkerProfileModel?> getMyWorkerProfile(String profileId) async {
    for (final w in MockData.workers) {
      if (w.profileId == profileId) return w;
    }
    return null;
  }

  @override
  Future<WorkerProfileModel> createWorkerProfile(
    WorkerProfileModel worker,
  ) async {
    throw const BackendNotConnectedException();
  }

  @override
  Future<WorkerProfileModel> updateWorkerProfile(
    WorkerProfileModel worker,
  ) async {
    throw const BackendNotConnectedException();
  }
}

class MockJobRepository implements JobRepository {
  const MockJobRepository();

  @override
  Future<List<JobModel>> getJobs({
    String? query,
    String? skill,
    JobStatus? status,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    return MockData.jobs.where((j) {
      if (status != null && j.status != status) return false;
      if (skill != null &&
          skill.isNotEmpty &&
          !j.requiredSkills.contains(skill)) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${j.title} ${j.location} ${j.contractorName} ${j.requiredSkills.join(' ')}'
                .toLowerCase();
        return haystack.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Future<JobModel?> getJobById(String id) async {
    for (final j in MockData.jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  @override
  Future<List<JobModel>> getMyJobs(String contractorId) async {
    return MockData.jobs.where((j) => j.contractorId == contractorId).toList();
  }

  @override
  Future<JobModel> createJob(JobModel job) async {
    throw const BackendNotConnectedException();
  }

  @override
  Future<JobModel> updateJob(JobModel job) async {
    throw const BackendNotConnectedException();
  }

  @override
  Future<void> archiveJob(String jobId) async {
    throw const BackendNotConnectedException();
  }

  @override
  Future<List<JobApplicationModel>> getApplicationsForJob(String jobId) async {
    return MockData.applications.where((a) => a.jobId == jobId).toList();
  }

  @override
  Future<List<JobApplicationModel>> getMyApplications(
    String workerProfileId,
  ) async {
    return MockData.applications
        .where((a) => a.workerId == workerProfileId)
        .toList();
  }

  @override
  Future<JobApplicationModel> applyToJob({
    required String jobId,
    required String workerId,
    required String coverNote,
  }) async {
    throw const BackendNotConnectedException();
  }

  @override
  Future<void> updateApplicationStatus({
    required String applicationId,
    required ApplicationStatus status,
  }) async {
    throw const BackendNotConnectedException();
  }
}

class MockMaterialRepository implements MaterialRepository {
  const MockMaterialRepository();

  @override
  Future<List<MaterialModel>> getMaterials({
    String? query,
    String? category,
    String? supplierId,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    return MockData.materials.where((m) {
      if (supplierId != null &&
          supplierId.isNotEmpty &&
          m.supplierId != supplierId) {
        return false;
      }
      if (category != null && category.isNotEmpty && m.category != category) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${m.name} ${m.category} ${m.supplierName} ${m.location}'
                .toLowerCase();
        return haystack.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Future<MaterialModel?> getMaterialById(String id) async {
    for (final m in MockData.materials) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Future<void> createMaterial(MaterialModel material) async {
    throw const BackendNotConnectedException();
  }
}

class MockSupplierRepository implements SupplierRepository {
  const MockSupplierRepository();

  @override
  Future<List<ProfileModel>> getSuppliers({String? query}) async {
    final q = (query ?? '').trim().toLowerCase();
    return MockData.suppliers.where((s) {
      if (q.isEmpty) return true;
      final haystack = '${s.fullName} ${s.companyName ?? ''} ${s.location}'
          .toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  @override
  Future<ProfileModel?> getSupplierById(String id) async {
    for (final s in MockData.suppliers) {
      if (s.id == id) return s;
    }
    return null;
  }
}

class MockEquipmentRepository implements EquipmentRepository {
  const MockEquipmentRepository();

  @override
  Future<List<EquipmentModel>> getEquipment({
    String? query,
    String? category,
    bool? availableOnly,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    return MockData.equipment.where((e) {
      if (availableOnly == true && !e.isAvailable) return false;
      if (category != null && category.isNotEmpty && e.category != category) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack = '${e.name} ${e.category} ${e.ownerName} ${e.location}'
            .toLowerCase();
        return haystack.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Future<EquipmentModel?> getEquipmentById(String id) async {
    for (final e in MockData.equipment) {
      if (e.id == id) return e;
    }
    return null;
  }

  @override
  Future<void> createEquipment(EquipmentModel equipment) async {
    throw const BackendNotConnectedException();
  }
}

class MockRentalRepository implements RentalRepository {
  const MockRentalRepository();

  @override
  Future<List<RentalModel>> getRentals() async => MockData.rentals;
}

class MockOrderRepository implements OrderRepository {
  const MockOrderRepository();

  @override
  Future<List<OrderModel>> getOrders() async => MockData.orders;
}

class MockChatRepository implements ChatRepository {
  const MockChatRepository();

  @override
  Future<List<ConversationModel>> getConversations() async =>
      MockData.conversations;

  @override
  Future<List<MessageModel>> getMessages(String conversationId) async =>
      MockData.messagesByConversation[conversationId] ?? const [];
}
