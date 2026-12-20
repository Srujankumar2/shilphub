-- ============================================================================
-- ShilpHub Phase 4 — Migration 001: Extensions & Shared Trigger Helpers
-- ============================================================================
-- One unified PostgreSQL database for Flutter Web, Flutter Android, and
-- Super Admin. Review carefully before applying to Supabase cloud.
-- ============================================================================

-- UUID generation
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Geospatial point storage, GIST spatial indexes, and ST_DWithin / ST_Distance
CREATE EXTENSION IF NOT EXISTS postgis;

-- Enables GiST exclusion constraints combining equality (=) and range overlap (&&)
-- to guarantee zero double-booked equipment rentals at the database layer.
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ----------------------------------------------------------------------------
-- Shared trigger: keep updated_at current on every row modification
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- Shared trigger: synchronize geography(Point, 4326) from latitude/longitude
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sync_geo_point()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.latitude IS NOT NULL AND NEW.longitude IS NOT NULL THEN
    NEW.geo_point := ST_SetSRID(
      ST_MakePoint(NEW.longitude, NEW.latitude),
      4326
    )::geography;
  ELSE
    NEW.geo_point := NULL;
  END IF;
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- Shared trigger: keep order/rental origin & destination snapshots immutable
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prevent_location_snapshot_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.origin_address IS DISTINCT FROM OLD.origin_address
     OR NEW.origin_latitude IS DISTINCT FROM OLD.origin_latitude
     OR NEW.origin_longitude IS DISTINCT FROM OLD.origin_longitude
     OR NEW.destination_address IS DISTINCT FROM OLD.destination_address
     OR NEW.destination_latitude IS DISTINCT FROM OLD.destination_latitude
     OR NEW.destination_longitude IS DISTINCT FROM OLD.destination_longitude
     OR NEW.fulfillment_method IS DISTINCT FROM OLD.fulfillment_method THEN
    RAISE EXCEPTION 'Order/rental location snapshots are immutable after creation.';
  END IF;
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- Shared trigger: enforce append-only audit_logs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prevent_audit_log_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  RAISE EXCEPTION 'audit_logs is append-only and cannot be modified or deleted.';
END;
$$;
