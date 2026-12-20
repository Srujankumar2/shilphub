import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/models/chat_models.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/models/worker_profile_model.dart';

/// Shared repository interfaces separating UI from data access.
///
/// Both mock repositories (offline tests/UI previews) and live Supabase
/// repositories satisfy these exact contracts across Web and Android.
abstract interface class WorkerRepository {
  Future<List<WorkerProfileModel>> getWorkers({
    String? query,
    String? skill,
    bool? availableOnly,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  });

  Future<WorkerProfileModel?> getWorkerById(String id);

  Future<WorkerProfileModel?> getMyWorkerProfile(String profileId);

  Future<WorkerProfileModel> createWorkerProfile(WorkerProfileModel worker);

  Future<WorkerProfileModel> updateWorkerProfile(WorkerProfileModel worker);
}

abstract interface class JobRepository {
  Future<List<JobModel>> getJobs({
    String? query,
    String? skill,
    JobStatus? status,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  });

  Future<JobModel?> getJobById(String id);

  Future<List<JobModel>> getMyJobs(String contractorId);

  Future<JobModel> createJob(JobModel job);

  Future<JobModel> updateJob(JobModel job);

  Future<void> archiveJob(String jobId);

  Future<List<JobApplicationModel>> getApplicationsForJob(String jobId);

  Future<List<JobApplicationModel>> getMyApplications(String workerProfileId);

  Future<JobApplicationModel> applyToJob({
    required String jobId,
    required String workerId,
    required String coverNote,
  });

  Future<void> updateApplicationStatus({
    required String applicationId,
    required ApplicationStatus status,
  });
}

abstract interface class MaterialRepository {
  Future<List<MaterialModel>> getMaterials({
    String? query,
    String? category,
    String? supplierId,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  });

  Future<MaterialModel?> getMaterialById(String id);
  Future<void> createMaterial(MaterialModel material);
}

abstract interface class SupplierRepository {
  Future<List<ProfileModel>> getSuppliers({String? query});
  Future<ProfileModel?> getSupplierById(String id);
}

abstract interface class EquipmentRepository {
  Future<List<EquipmentModel>> getEquipment({
    String? query,
    String? category,
    bool? availableOnly,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  });

  Future<EquipmentModel?> getEquipmentById(String id);
  Future<void> createEquipment(EquipmentModel equipment);
}

abstract interface class RentalRepository {
  Future<List<RentalModel>> getRentals();
}

abstract interface class OrderRepository {
  Future<List<OrderModel>> getOrders();
}

abstract interface class ChatRepository {
  Future<List<ConversationModel>> getConversations();
  Future<List<MessageModel>> getMessages(String conversationId);
}
