/// Brand identity, marketing copy, and global UI constants for ShilpHub.
abstract final class AppConstants {
  static const String appName = 'ShilpHub';
  static const String formerName = 'BuildConnect';
  static const String tagline = 'Connecting Construction. Building Together.';
  static const String description =
      'AI-powered construction marketplace connecting contractors, workers, '
      'material suppliers, and equipment owners on one shared platform.';
  static const String versionLabel = 'UI Phase · Demo Data';

  /// Responsive layout container max width for desktop web.
  static const double maxContentWidth = 1280;
  static const double maxFormWidth = 720;

  /// Standardized construction categories shared across search, filters, and forms.
  static const List<String> materialCategories = [
    'Cement & Concrete',
    'Steel & Rebar',
    'Bricks & Blocks',
    'Sand & Aggregates',
    'Plumbing & Pipes',
    'Electrical & Wiring',
    'Paints & Finishes',
    'Tiles & Flooring',
    'Timber & Plywood',
  ];

  static const List<String> equipmentCategories = [
    'Excavators',
    'Cranes & Lifting',
    'Concrete Mixers',
    'Loaders & Backhoes',
    'Compactors & Rollers',
    'Scaffolding & Shuttering',
    'Generators & Power',
    'Surveying Tools',
  ];

  static const List<String> workerSkills = [
    'Mason',
    'Carpenter',
    'Electrician',
    'Plumber',
    'Welder',
    'Bar Bender',
    'Painter',
    'Tile Layer',
    'Heavy Equipment Operator',
    'Site Supervisor',
  ];

  static const List<String> materialUnits = [
    'bag',
    'ton',
    'kg',
    'cubic meter',
    'sq ft',
    'piece',
    'bundle',
    'liter',
  ];
}
