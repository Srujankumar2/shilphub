"""Authoritative ShilpHub inventory recovered from actual codebase & migrations.

Zero invented services (no FastAPI, no biometrics, no AI chatbot, no Projects module).
"""

from __future__ import annotations

PUBLIC_TABLES: list[dict[str, str]] = [
    {"name": "profiles", "schema": "public", "module": "Auth & Profiles", "rls": "Yes", "notes": "User profile & account_status"},
    {"name": "user_roles", "schema": "public", "module": "Auth & Roles", "rls": "Yes", "notes": "4 public roles + restricted super_admin"},
    {"name": "worker_profiles", "schema": "public", "module": "Workers", "rls": "Yes", "notes": "Skills, trade, experience, availability"},
    {"name": "jobs", "schema": "public", "module": "Jobs", "rls": "Yes", "notes": "Contractor job postings"},
    {"name": "job_applications", "schema": "public", "module": "Jobs", "rls": "Yes", "notes": "Worker applications to jobs"},
    {"name": "materials", "schema": "public", "module": "Materials", "rls": "Yes", "notes": "Supplier material listings + image_url"},
    {"name": "equipment", "schema": "public", "module": "Equipment", "rls": "Yes", "notes": "Owner equipment listings + image_url"},
    {"name": "orders", "schema": "public", "module": "Orders", "rls": "Yes", "notes": "Material orders with location snapshot"},
    {"name": "order_items", "schema": "public", "module": "Orders", "rls": "Yes", "notes": "Line items for material orders"},
    {"name": "rentals", "schema": "public", "module": "Rentals", "rls": "Yes", "notes": "Equipment rentals with overlap protection"},
    {"name": "conversations", "schema": "public", "module": "Chat", "rls": "Yes", "notes": "Direct user-to-user conversations"},
    {"name": "conversation_members", "schema": "public", "module": "Chat", "rls": "Yes", "notes": "Membership & read markers"},
    {"name": "messages", "schema": "public", "module": "Chat", "rls": "Yes", "notes": "Private messages scoped to members"},
    {"name": "saved_addresses", "schema": "public", "module": "Location", "rls": "Yes", "notes": "Private user saved addresses"},
    {"name": "reports", "schema": "public", "module": "Admin", "rls": "Yes", "notes": "Moderation/abuse reports"},
    {"name": "audit_logs", "schema": "public", "module": "Admin", "rls": "Yes", "notes": "Append-only admin audit trail"},
    {"name": "route_rate_limits", "schema": "private", "module": "Routing", "rls": "Private schema", "notes": "Fixed-window rate limit counter (Migration 009)"},
]

RPC_ENDPOINTS: list[dict[str, str]] = [
    {"name": "has_role", "module": "Auth & Roles", "access": "Internal/Helper"},
    {"name": "is_super_admin", "module": "Auth & Roles", "access": "Internal/Helper"},
    {"name": "is_active_account", "module": "Auth & Roles", "access": "Internal/Helper"},
    {"name": "is_conversation_member", "module": "Chat", "access": "Internal/Helper"},
    {"name": "find_nearby_workers", "module": "Workers", "access": "Public/Auth"},
    {"name": "find_nearby_jobs", "module": "Jobs", "access": "Public/Auth"},
    {"name": "find_nearby_materials", "module": "Materials", "access": "Public/Auth"},
    {"name": "find_nearby_equipment", "module": "Equipment", "access": "Public/Auth"},
    {"name": "get_marketplace_profiles", "module": "Suppliers", "access": "Public/Auth (safe columns)"},
    {"name": "get_listing_exact_address", "module": "Location", "access": "Auth (authorized parties)"},
    {"name": "place_material_order", "module": "Orders", "access": "Active Contractor"},
    {"name": "update_order_status", "module": "Orders", "access": "Supplier/Contractor/Admin"},
    {"name": "request_equipment_rental", "module": "Rentals", "access": "Active Contractor"},
    {"name": "update_rental_status", "module": "Rentals", "access": "Owner/Contractor/Admin (Migration 010)"},
    {"name": "get_or_create_direct_conversation", "module": "Chat", "access": "Active User"},
    {"name": "mark_conversation_read", "module": "Chat", "access": "Conversation Member"},
    {"name": "admin_assign_role", "module": "Admin", "access": "Super Admin only"},
    {"name": "admin_revoke_role", "module": "Admin", "access": "Super Admin only (last-admin guard)"},
    {"name": "admin_set_account_status", "module": "Admin", "access": "Super Admin only"},
    {"name": "admin_set_verification", "module": "Admin", "access": "Super Admin only"},
    {"name": "log_admin_event", "module": "Admin", "access": "Super Admin only"},
    {"name": "consume_route_rate_limit", "module": "Routing", "access": "Edge Function / Auth (Migration 009)"},
]

EDGE_FUNCTIONS: list[dict[str, str]] = [
    {
        "name": "calculate-route",
        "path": "/functions/v1/calculate-route",
        "auth": "verify_jwt=true",
        "dependency": "OPENROUTESERVICE_API_KEY + consume_route_rate_limit()",
    }
]

STORAGE_BUCKETS: list[dict[str, str]] = [
    {"name": "material-images", "public_read": "Yes", "max_bytes": "5242880", "mimes": "image/jpeg,image/png,image/webp", "write_role": "Active supplier (own folder)"},
    {"name": "equipment-images", "public_read": "Yes", "max_bytes": "5242880", "mimes": "image/jpeg,image/png,image/webp", "write_role": "Active equipment_owner (own folder)"},
]

FLUTTER_ROUTES: list[str] = [
    "/", "/marketplace", "/workers", "/workers/:id", "/jobs", "/jobs/post", "/jobs/:id",
    "/materials", "/materials/post", "/materials/:id", "/suppliers", "/suppliers/:id",
    "/equipment", "/equipment/post", "/equipment/:id", "/rentals", "/orders", "/chat",
    "/profile", "/how-it-works", "/download", "/login", "/register",
    "/admin", "/admin/:section", "/admin/access-denied",
]

CORE_MODULES = ["Workers", "Jobs", "Materials", "Suppliers", "Equipment", "Rentals", "Orders", "Chat"]
USER_ROLES = ["contractor", "worker", "supplier", "equipment_owner", "super_admin"]
AI_FEATURES = ["AI Worker-Job Matching", "AI Material & Supplier Recommendation"]
REMOVED_FEATURES = [
    "Projects module", "ShilpHub AI Assistant / chatbot", "CCTV monitoring",
    "Computer vision safety detection", "AI construction delay prediction", "AI construction cost estimation",
]

REQUIREMENTS_MATRIX: list[dict[str, str]] = [
    {"req_id": "REQ-AUTH-01", "domain": "Backend/Web/Mobile", "module": "Auth", "description": "Password auth, JWT expiry, refresh token, logout session clearing"},
    {"req_id": "REQ-RBAC-01", "domain": "Backend/Security/Web", "module": "Roles", "description": "4 public roles + restricted super_admin; suspended account restriction"},
    {"req_id": "REQ-MOD-01", "domain": "Backend/Web/Mobile", "module": "Workers", "description": "Worker discovery, profile, nearby geo RPC"},
    {"req_id": "REQ-MOD-02", "domain": "Backend/Web/Mobile", "module": "Jobs", "description": "Job listing, posting, worker applications"},
    {"req_id": "REQ-MOD-03", "domain": "Backend/Web/Mobile", "module": "Materials", "description": "Material catalog, stock, pricing, image upload"},
    {"req_id": "REQ-MOD-04", "domain": "Backend/Web/Mobile", "module": "Suppliers", "description": "Supplier safe profile discovery & verification"},
    {"req_id": "REQ-MOD-05", "domain": "Backend/Web/Mobile", "module": "Equipment", "description": "Equipment catalog, availability, image upload"},
    {"req_id": "REQ-MOD-06", "domain": "Backend/Web/Mobile", "module": "Rentals", "description": "Equipment rental lifecycle & overlap concurrency protection"},
    {"req_id": "REQ-MOD-07", "domain": "Backend/Web/Mobile", "module": "Orders", "description": "Material order lifecycle & atomic stock deduction/restoration"},
    {"req_id": "REQ-MOD-08", "domain": "Backend/Web/Mobile", "module": "Chat", "description": "Direct user-to-user messaging privacy & deduplication"},
    {"req_id": "REQ-AI-01", "domain": "Backend/Web/Mobile", "module": "AI Matching", "description": "Explainable rule-based Worker-Job Matching"},
    {"req_id": "REQ-AI-02", "domain": "Backend/Web/Mobile", "module": "AI Materials", "description": "Explainable rule-based Material & Supplier Recommendation"},
    {"req_id": "REQ-SEC-01", "domain": "Security", "module": "RLS & Grants", "description": "Anonymous restrictions, private columns, IDOR & audit_logs protection"},
    {"req_id": "REQ-SEC-02", "domain": "Security", "module": "Storage", "description": "Bucket MIME/size limits, folder ownership, no public listing"},
    {"req_id": "REQ-DIST-01", "domain": "Web", "module": "Distribution", "description": "Official /download page, public APK checksums & permanent QR code"},
    {"req_id": "REQ-PERF-01", "domain": "Performance", "module": "Latency", "description": "Smoke-level k6 & HTTP latency/error-rate baselines on staging"},
    {"req_id": "REQ-ROUTE-01", "domain": "Backend/Security", "module": "Routing", "description": "Authenticated calculate-route Edge Function & rate limit"},
]
