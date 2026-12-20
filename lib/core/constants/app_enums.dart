/// Centralized domain enums mapped consistently between Flutter models,
/// registration forms, and future Supabase PostgreSQL `snake_case` columns.
///
/// Only the first four roles appear during public registration.
/// `super_admin` accounts must be provisioned through a trusted admin process.
enum UserRole {
  contractor('contractor', 'Contractor', isPublic: true),
  worker('worker', 'Worker', isPublic: true),
  supplier('supplier', 'Supplier', isPublic: true),
  equipmentOwner('equipment_owner', 'Equipment Owner', isPublic: true),
  superAdmin('super_admin', 'Super Admin', isPublic: false);

  const UserRole(this.dbValue, this.label, {required this.isPublic});

  final String dbValue;
  final String label;
  final bool isPublic;

  /// Roles permitted during self-service public registration.
  static const List<UserRole> publicRoles = [
    contractor,
    worker,
    supplier,
    equipmentOwner,
  ];

  bool get isAdmin => this == UserRole.superAdmin;

  static UserRole fromDb(String value) {
    return UserRole.values.firstWhere(
      (role) => role.dbValue == value,
      orElse: () => UserRole.contractor,
    );
  }
}

enum AccountStatus {
  active('active', 'Active'),
  pendingVerification('pending_verification', 'Pending Verification'),
  suspended('suspended', 'Suspended');

  const AccountStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AccountStatus fromDb(String? value) {
    return AccountStatus.values.firstWhere(
      (status) => status.dbValue == value,
      orElse: () => AccountStatus.active,
    );
  }
}

enum ReportStatus {
  open('open', 'Open'),
  reviewing('reviewing', 'Under Review'),
  resolved('resolved', 'Resolved'),
  dismissed('dismissed', 'Dismissed');

  const ReportStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

enum AddressType {
  delivery('delivery', 'Delivery Address'),
  constructionSite('construction_site', 'Construction Site');

  const AddressType(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

enum PriceUnit {
  hourly('hourly', 'per hour', 'hr'),
  daily('daily', 'per day', 'day'),
  weekly('weekly', 'per week', 'wk');

  const PriceUnit(this.dbValue, this.label, this.shortLabel);

  final String dbValue;
  final String label;
  final String shortLabel;

  static PriceUnit fromDb(String value) {
    return PriceUnit.values.firstWhere(
      (unit) => unit.dbValue == value,
      orElse: () => PriceUnit.daily,
    );
  }
}

enum JobStatus {
  open('open', 'Open'),
  inProgress('in_progress', 'In Progress'),
  closed('closed', 'Closed');

  const JobStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static JobStatus fromDb(String value) {
    return JobStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => JobStatus.open,
    );
  }
}

enum ApplicationStatus {
  pending('pending', 'Pending'),
  shortlisted('shortlisted', 'Shortlisted'),
  accepted('accepted', 'Accepted'),
  rejected('rejected', 'Rejected');

  const ApplicationStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ApplicationStatus fromDb(String value) {
    return ApplicationStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => ApplicationStatus.pending,
    );
  }
}

enum RentalStatus {
  requested('requested', 'Requested'),
  approved('approved', 'Approved'),
  active('active', 'Active'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const RentalStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RentalStatus fromDb(String value) {
    return RentalStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => RentalStatus.requested,
    );
  }
}

enum OrderStatus {
  pending('pending', 'Pending'),
  confirmed('confirmed', 'Confirmed'),
  dispatched('dispatched', 'Dispatched'),
  delivered('delivered', 'Delivered'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static OrderStatus fromDb(String value) {
    return OrderStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => OrderStatus.pending,
    );
  }
}
