import 'package:material_ui/material_ui.dart';

/// All 17 approved Super Admin panel sections.
enum AdminSection {
  overview(
    'overview',
    'Overview',
    Icons.dashboard_outlined,
    'Platform readiness, module status, and live-data connection summary. No fake production statistics are shown.',
  ),
  users(
    'users',
    'Users',
    Icons.people_outline_rounded,
    'Manage accounts across the five internal roles. Live directory loads once Supabase Auth & profiles RLS are connected.',
  ),
  profileInspection(
    'profile-inspection',
    'Profile Inspection',
    Icons.badge_outlined,
    'Read-only inspection of non-sensitive profile metadata. Passwords, auth tokens, and unrestricted impersonation are strictly prohibited.',
  ),
  verification(
    'verification',
    'Verification',
    Icons.verified_user_outlined,
    'Review identity and business verification requests for contractors, workers, suppliers, and equipment owners.',
  ),
  suspensions(
    'suspensions',
    'Suspensions',
    Icons.block_outlined,
    'Suspend or reactivate non-compliant accounts with mandatory audit log entries enforced server-side.',
  ),
  roles(
    'roles',
    'Role Management',
    Icons.admin_panel_settings_outlined,
    'Authorized management of the user_roles table. Ordinary users cannot self-assign super_admin privileges.',
  ),
  workers(
    'workers',
    'Workers',
    Icons.engineering_outlined,
    'Moderate worker_profiles listings, skills, availability flags, and verification status.',
  ),
  jobs(
    'jobs',
    'Jobs',
    Icons.work_outline_rounded,
    'Review posted construction jobs, statuses, and policy compliance.',
  ),
  materials(
    'materials',
    'Materials',
    Icons.inventory_2_outlined,
    'Oversee material catalog entries, pricing consistency, and stock quantity (quantity column).',
  ),
  suppliers(
    'suppliers',
    'Suppliers',
    Icons.store_mall_directory_outlined,
    'Review supplier accounts, business details, and active material catalogs.',
  ),
  equipment(
    'equipment',
    'Equipment',
    Icons.precision_manufacturing_outlined,
    'Oversee equipment listings, rental_price, price_unit (hourly/daily/weekly), and availability.',
  ),
  orders(
    'orders',
    'Orders',
    Icons.receipt_long_outlined,
    'Monitor material order lifecycle states and delivery disputes without exposing private credentials.',
  ),
  rentals(
    'rentals',
    'Rentals',
    Icons.event_available_outlined,
    'Monitor equipment rental approvals, booking conflicts, and completion status.',
  ),
  reports(
    'reports',
    'Reported Content',
    Icons.flag_outlined,
    'Moderate user-submitted content and account reports stored in the planned reports table.',
  ),
  aiSettings(
    'ai-settings',
    'AI Settings',
    Icons.auto_graph_outlined,
    'Configure parameters for exactly two approved AI features: AI Worker–Job Matching and AI Material & Supplier Recommendation (including location/distance weighting).',
  ),
  auditLogs(
    'audit-logs',
    'Audit Logs',
    Icons.history_rounded,
    'Immutable log of sensitive administrative actions recorded in the planned audit_logs table. No passwords or tokens are logged.',
  ),
  settings(
    'settings',
    'Admin Settings',
    Icons.settings_outlined,
    'Platform policies, security guardrails, and backend environment status.',
  );

  const AdminSection(this.slug, this.title, this.icon, this.description);

  final String slug;
  final String title;
  final IconData icon;
  final String description;

  static AdminSection fromSlug(String? slug) {
    if (slug == null || slug.isEmpty) return AdminSection.overview;
    return AdminSection.values.firstWhere(
      (s) => s.slug == slug,
      orElse: () => AdminSection.overview,
    );
  }
}
