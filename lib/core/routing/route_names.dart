/// Centralized route names and paths shared by Flutter Web and Android.
abstract final class RouteNames {
  static const String home = 'home';
  static const String marketplace = 'marketplace';
  static const String workers = 'workers';
  static const String workerDetails = 'worker-details';
  static const String jobs = 'jobs';
  static const String jobDetails = 'job-details';
  static const String postJob = 'post-job';
  static const String materials = 'materials';
  static const String materialDetails = 'material-details';
  static const String postMaterial = 'post-material';
  static const String suppliers = 'suppliers';
  static const String supplierDetails = 'supplier-details';
  static const String equipment = 'equipment';
  static const String equipmentDetails = 'equipment-details';
  static const String postEquipment = 'post-equipment';
  static const String rentals = 'rentals';
  static const String orders = 'orders';
  static const String chat = 'chat';
  static const String login = 'login';
  static const String register = 'register';
  static const String profile = 'profile';
  static const String howItWorks = 'how-it-works';
  static const String download = 'download';
  static const String admin = 'admin';
  static const String adminSection = 'admin-section';
  static const String adminAccessDenied = 'admin-access-denied';
}

abstract final class RoutePaths {
  static const String home = '/';
  static const String marketplace = '/marketplace';
  static const String workers = '/workers';
  static const String workerDetails = '/workers/:id';
  static const String jobs = '/jobs';
  static const String jobDetails = '/jobs/:id';
  static const String postJob = '/jobs/post';
  static const String materials = '/materials';
  static const String materialDetails = '/materials/:id';
  static const String postMaterial = '/materials/post';
  static const String suppliers = '/suppliers';
  static const String supplierDetails = '/suppliers/:id';
  static const String equipment = '/equipment';
  static const String equipmentDetails = '/equipment/:id';
  static const String postEquipment = '/equipment/post';
  static const String rentals = '/rentals';
  static const String orders = '/orders';
  static const String chat = '/chat';
  static const String login = '/login';
  static const String register = '/register';
  static const String profile = '/profile';
  static const String howItWorks = '/how-it-works';
  static const String download = '/download';
  static const String admin = '/admin';
  static const String adminSectionPattern = '/admin/:section';
  static const String adminAccessDenied = '/admin/access-denied';

  static String workerDetail(String id) => '/workers/$id';
  static String jobDetail(String id) => '/jobs/$id';
  static String materialDetail(String id) => '/materials/$id';
  static String supplierDetail(String id) => '/suppliers/$id';
  static String equipmentDetail(String id) => '/equipment/$id';
  static String adminSection(String slug) => '/admin/$slug';
}
