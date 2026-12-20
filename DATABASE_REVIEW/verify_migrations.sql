-- ============================================================================
-- ShilpHub — Post-Migration Database Verification SQL (Read-Only Checks)
-- ============================================================================
-- Run AFTER applying migrations 001–007 to verify extensions, tables, RLS,
-- column-level grants, indexes, exclusion constraints, and PostGIS math.
-- ============================================================================

SELECT extname, extversion
FROM pg_extension
WHERE extname IN ('pgcrypto', 'postgis', 'btree_gist')
ORDER BY extname;

SELECT nspname FROM pg_namespace WHERE nspname IN ('public', 'private', 'extensions') ORDER BY nspname;

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- Expect ZERO rows where rowsecurity = false
SELECT schemaname, tablename, rowsecurity
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY rowsecurity ASC, tablename ASC;

-- Verify NO direct client write policies remain on orders, order_items, rentals, conversations
SELECT tablename, policyname, cmd
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('orders', 'order_items', 'rentals', 'conversations', 'conversation_members', 'user_roles')
ORDER BY tablename, policyname;

-- Verify exact private address/coord columns are NOT granted to anon on materials
SELECT column_name, privilege_type
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND table_name = 'materials'
  AND grantee = 'anon'
  AND column_name IN ('warehouse_address', 'latitude', 'longitude', 'geo_point');

-- Verify SECURITY DEFINER functions lock search_path
SELECT p.proname, p.prosecdef, p.proconfig
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prokind = 'f'
ORDER BY p.proname;

-- Verify GIST indexes (exact + approx) and rental exclusion constraint
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'public' AND indexdef ILIKE '%USING gist%'
ORDER BY tablename, indexname;

SELECT conname, pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conname = 'rentals_no_active_overlap';

-- Verify unique idempotency indexes & direct_key index
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('idx_orders_buyer_idempotency', 'idx_rentals_renter_idempotency', 'idx_conversations_direct_key');

-- Verify PostGIS ST_Distance (Pune -> Mumbai ~ 118–121 km)
SELECT round(
  (ST_Distance(
    ST_SetSRID(ST_MakePoint(73.8567, 18.5204), 4326)::geography,
    ST_SetSRID(ST_MakePoint(72.8777, 19.0760), 4326)::geography
  ) / 1000.0)::numeric,
  2
) AS pune_to_mumbai_km;
