-- =====================================================================
-- FULL DATABASE BOOTSTRAP — Golden Automotive Solutions
-- Paste this entire file into the Supabase SQL Editor of a NEW project
-- to recreate the complete schema (types, tables, functions, RLS,
-- storage bucket, sequences). Safe to re-run (uses IF NOT EXISTS).
-- =====================================================================

-- ---------- EXTENSIONS ----------
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------- ENUM TYPES ----------
DO $$ BEGIN
  CREATE TYPE public.app_role AS ENUM ('admin','reception','mechanic','storekeeper','super_admin','gateman');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.movement_type AS ENUM ('restock','sale','transfer_out','transfer_in','adjustment');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ---------- SEQUENCES ----------
CREATE SEQUENCE IF NOT EXISTS public.job_no_seq START 1;

-- =====================================================================
-- TABLES
-- =====================================================================

CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid PRIMARY KEY,
  display_name text,
  email text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  role public.app_role NOT NULL,
  UNIQUE (user_id, role)
);

CREATE TABLE IF NOT EXISTS public.app_settings (
  key text PRIMARY KEY,
  value text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.clients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  phone_primary text, phone_alt text, email text, address text,
  contact_method text, occupation text, source text, source_detail text,
  referred_by text, marketing_consent boolean NOT NULL DEFAULT false,
  value_rating text, notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.vehicles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  plate text NOT NULL,
  client_id uuid,
  make text, model text, year integer, color text,
  vin text, engine_no text, fuel_type text, transmission text,
  mileage integer, notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_no text NOT NULL DEFAULT ('JOB-' || lpad(nextval('job_no_seq')::text, 4, '0')),
  plate text NOT NULL,
  vehicle_id uuid, client_id uuid,
  customer_name text, customer_phone text, vehicle_label text,
  complaint text, mechanic text, service_type text, paint_color_code text,
  estimate numeric NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'diagnosis',
  previous_job_id uuid,
  customer_feedback text, feedback_rating integer,
  gate_pass_issued boolean NOT NULL DEFAULT false,
  started_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz, paid_at timestamptz, closed_at timestamptz,
  notes text, created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  kind text NOT NULL,
  address text,
  is_supplier boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.parts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sku text NOT NULL,
  name text NOT NULL,
  category text,
  unit_price numeric NOT NULL DEFAULT 0,
  unit_cost numeric NOT NULL DEFAULT 0,
  min_stock integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.part_stock (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  part_id uuid NOT NULL,
  location_id uuid NOT NULL,
  qty integer NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (part_id, location_id)
);

CREATE TABLE IF NOT EXISTS public.stock_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  part_id uuid NOT NULL,
  location_id uuid NOT NULL,
  type public.movement_type NOT NULL,
  qty integer NOT NULL,
  unit_price numeric, sell_price numeric, buy_price numeric,
  reference text, note text, job_id uuid,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.stock_daily (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  part_id uuid NOT NULL,
  location_id uuid NOT NULL,
  day date NOT NULL DEFAULT CURRENT_DATE,
  opening integer NOT NULL DEFAULT 0,
  additional integer NOT NULL DEFAULT 0,
  sales integer NOT NULL DEFAULT 0,
  UNIQUE (part_id, location_id, day)
);

CREATE TABLE IF NOT EXISTS public.suppliers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  kind text NOT NULL DEFAULT 'external',
  phone text, email text, location text, purpose text, notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.supplier_ledger (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  supplier_id uuid NOT NULL,
  type text NOT NULL,
  amount numeric NOT NULL DEFAULT 0,
  date date NOT NULL DEFAULT CURRENT_DATE,
  reference text, note text, job_id uuid, created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.mechanics (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  phone text,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.tools (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  name text NOT NULL,
  category text,
  condition text NOT NULL DEFAULT 'good',
  photo_url text, notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.tool_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tool_id uuid NOT NULL,
  mechanic_id uuid NOT NULL,
  job_id uuid, created_by uuid, note text,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  returned_at timestamptz
);

CREATE TABLE IF NOT EXISTS public.tool_checkins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tool_id uuid NOT NULL,
  mechanic_id uuid,
  period text NOT NULL,
  status text NOT NULL DEFAULT 'present',
  checked_by uuid, checked_at timestamptz NOT NULL DEFAULT now(),
  photo_url text, notes text
);

CREATE TABLE IF NOT EXISTS public.part_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid, requested_by uuid, mechanic_name text,
  item_name text NOT NULL, qty integer NOT NULL DEFAULT 1,
  kind text NOT NULL DEFAULT 'part',
  status text NOT NULL DEFAULT 'pending',
  approved_by uuid, approved_at timestamptz,
  return_note text, returned_at timestamptz, notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.gate_pass_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid, plate text,
  reason text NOT NULL, reason_detail text, destination text,
  expected_return timestamptz,
  status text NOT NULL DEFAULT 'pending',
  requested_by uuid, approved_by uuid, approved_at timestamptz,
  released_by uuid, released_at timestamptz, returned_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.gate_passes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL,
  pass_no text NOT NULL DEFAULT ('GP-' || to_char(now(),'YYMMDD') || '-' || substr(gen_random_uuid()::text,1,4)),
  issued_by uuid, issued_at timestamptz NOT NULL DEFAULT now(),
  message text, notes text
);

CREATE TABLE IF NOT EXISTS public.inspections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_ref text NOT NULL,
  job_id uuid, vehicle_id uuid, client_id uuid,
  plate text, vehicle text,
  status text NOT NULL DEFAULT 'in_progress',
  manual_done boolean NOT NULL DEFAULT false,
  obd_done boolean NOT NULL DEFAULT false,
  fuel_level text, valuables_declared text,
  accessories text[], mileage_in integer,
  customer_complaint text, technician_diagnosis text,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.inspection_findings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL,
  system text NOT NULL, part text NOT NULL, subpart text,
  status text NOT NULL DEFAULT 'ok',
  severity text, photo_url text, note text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.obd_scans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inspection_id uuid NOT NULL,
  source text NOT NULL DEFAULT 'simulated',
  scanned_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.obd_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scan_id uuid NOT NULL,
  code text NOT NULL, meaning text NOT NULL,
  severity text NOT NULL DEFAULT 'medium',
  system text
);

CREATE TABLE IF NOT EXISTS public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_no text, invoice_book_no text,
  doc_type text NOT NULL DEFAULT 'invoice',
  job_id uuid, vehicle_id uuid, client_id uuid,
  plate text, customer_phone text,
  service_type text, parts_source text,
  time_in timestamptz, time_out timestamptz,
  date date NOT NULL DEFAULT CURRENT_DATE,
  amount numeric NOT NULL DEFAULT 0,
  discount numeric NOT NULL DEFAULT 0,
  discount_by text,
  amount_paid numeric NOT NULL DEFAULT 0,
  technicians text,
  status text NOT NULL DEFAULT 'draft',
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.invoice_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id uuid NOT NULL,
  kind text NOT NULL DEFAULT 'part',
  description text NOT NULL,
  qty numeric NOT NULL DEFAULT 1,
  unit_price numeric NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.petty_cash_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  date date NOT NULL DEFAULT CURRENT_DATE,
  type text NOT NULL DEFAULT 'payment',
  payee text, details text,
  amount numeric NOT NULL DEFAULT 0,
  transaction_cost numeric NOT NULL DEFAULT 0,
  job_id uuid, created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- =====================================================================
-- FUNCTIONS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$fn$;

CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role)
$fn$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  INSERT INTO public.profiles (id, display_name, email)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'display_name', NEW.email), NEW.email);
  INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'reception');
  RETURN NEW;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.link_previous_job()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  IF NEW.previous_job_id IS NULL AND NEW.plate IS NOT NULL THEN
    SELECT id INTO NEW.previous_job_id FROM public.jobs
      WHERE plate = NEW.plate AND id <> NEW.id
      ORDER BY created_at DESC LIMIT 1;
  END IF;
  RETURN NEW;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.suppress_super_admin_audit()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  IF auth.uid() IS NOT NULL AND public.has_role(auth.uid(), 'super_admin') THEN
    BEGIN NEW.created_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
    BEGIN NEW.requested_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
    BEGIN NEW.approved_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
    BEGIN NEW.issued_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
    BEGIN NEW.released_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
    BEGIN NEW.checked_by := NULL; EXCEPTION WHEN undefined_column THEN NULL; END;
  END IF;
  RETURN NEW;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.apply_stock_movement()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  delta integer; current_qty integer;
  add_col integer := 0; sale_col integer := 0;
BEGIN
  IF NEW.type IN ('restock','transfer_in') THEN delta := NEW.qty;
  ELSIF NEW.type IN ('sale','transfer_out') THEN delta := -NEW.qty;
  ELSE delta := NEW.qty; END IF;

  SELECT qty INTO current_qty FROM public.part_stock
    WHERE part_id = NEW.part_id AND location_id = NEW.location_id;
  IF current_qty IS NULL THEN current_qty := 0; END IF;

  INSERT INTO public.part_stock (part_id, location_id, qty)
  VALUES (NEW.part_id, NEW.location_id, current_qty + delta)
  ON CONFLICT (part_id, location_id)
  DO UPDATE SET qty = public.part_stock.qty + delta, updated_at = now();

  IF NEW.type IN ('restock','transfer_in') THEN add_col := NEW.qty;
  ELSIF NEW.type IN ('sale','transfer_out') THEN sale_col := NEW.qty;
  END IF;

  INSERT INTO public.stock_daily (part_id, location_id, day, opening, additional, sales)
  VALUES (NEW.part_id, NEW.location_id, CURRENT_DATE, current_qty, add_col, sale_col)
  ON CONFLICT (part_id, location_id, day)
  DO UPDATE SET additional = public.stock_daily.additional + add_col,
                sales = public.stock_daily.sales + sale_col;
  RETURN NEW;
END;
$fn$;

-- =====================================================================
-- TRIGGERS
-- =====================================================================

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

DROP TRIGGER IF EXISTS trg_jobs_link_prev ON public.jobs;
CREATE TRIGGER trg_jobs_link_prev
  BEFORE INSERT ON public.jobs
  FOR EACH ROW EXECUTE FUNCTION public.link_previous_job();

DROP TRIGGER IF EXISTS trg_stock_movements_apply ON public.stock_movements;
CREATE TRIGGER trg_stock_movements_apply
  AFTER INSERT ON public.stock_movements
  FOR EACH ROW EXECUTE FUNCTION public.apply_stock_movement();

-- updated_at triggers
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT unnest(ARRAY[
    'clients','vehicles','jobs','part_stock','suppliers','tools',
    'part_requests','gate_pass_requests','inspections','invoices'
  ]) LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_updated_at ON public.%1$s;', t);
    EXECUTE format('CREATE TRIGGER trg_%1$s_updated_at BEFORE UPDATE ON public.%1$s
      FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();', t);
  END LOOP;
END $$;

-- super_admin audit suppression on writable tables
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT unnest(ARRAY[
    'jobs','part_requests','gate_pass_requests','gate_passes',
    'tool_checkins','stock_movements','supplier_ledger','petty_cash_entries'
  ]) LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_suppress_super ON public.%1$s;', t);
    EXECUTE format('CREATE TRIGGER trg_%1$s_suppress_super BEFORE INSERT OR UPDATE ON public.%1$s
      FOR EACH ROW EXECUTE FUNCTION public.suppress_super_admin_audit();', t);
  END LOOP;
END $$;

-- =====================================================================
-- ROW LEVEL SECURITY
-- =====================================================================

ALTER TABLE public.profiles            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clients             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.jobs                ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.locations           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.parts               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.part_stock          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_movements     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_daily         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.suppliers           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.supplier_ledger     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mechanics           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tools               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tool_assignments    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tool_checkins       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.part_requests       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gate_pass_requests  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gate_passes         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspections         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspection_findings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.obd_scans           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.obd_codes           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoice_items       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.petty_cash_entries  ENABLE ROW LEVEL SECURITY;

-- profiles
DROP POLICY IF EXISTS "own profile read"   ON public.profiles;
DROP POLICY IF EXISTS "own profile update" ON public.profiles;
CREATE POLICY "own profile read"   ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "own profile update" ON public.profiles FOR UPDATE USING (auth.uid() = id);

-- user_roles
DROP POLICY IF EXISTS "own roles read"    ON public.user_roles;
DROP POLICY IF EXISTS "admins manage roles" ON public.user_roles;
CREATE POLICY "own roles read"      ON public.user_roles FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "admins manage roles" ON public.user_roles FOR ALL
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'super_admin'))
  WITH CHECK (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'super_admin'));

-- app_settings (super_admin only)
DROP POLICY IF EXISTS "super_admin read app_settings"   ON public.app_settings;
DROP POLICY IF EXISTS "super_admin insert app_settings" ON public.app_settings;
DROP POLICY IF EXISTS "super_admin update app_settings" ON public.app_settings;
DROP POLICY IF EXISTS "super_admin delete app_settings" ON public.app_settings;
CREATE POLICY "super_admin read app_settings"   ON public.app_settings FOR SELECT TO authenticated USING (public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "super_admin insert app_settings" ON public.app_settings FOR INSERT TO authenticated WITH CHECK (public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "super_admin update app_settings" ON public.app_settings FOR UPDATE TO authenticated USING (public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "super_admin delete app_settings" ON public.app_settings FOR DELETE TO authenticated USING (public.has_role(auth.uid(),'super_admin'));

-- generic auth read/write tables
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT unnest(ARRAY[
    'clients','vehicles','suppliers','supplier_ledger',
    'inspections','inspection_findings','invoices','invoice_items'
  ]) LOOP
    EXECUTE format('DROP POLICY IF EXISTS "auth read %1$s"  ON public.%1$s;', t);
    EXECUTE format('DROP POLICY IF EXISTS "auth write %1$s" ON public.%1$s;', t);
    EXECUTE format('CREATE POLICY "auth read %1$s"  ON public.%1$s FOR SELECT TO authenticated USING (true);', t);
    EXECUTE format('CREATE POLICY "auth write %1$s" ON public.%1$s FOR ALL    TO authenticated USING (true) WITH CHECK (true);', t);
  END LOOP;
END $$;

-- inspections has separate insert/update policies in original; the ALL above covers it.

-- jobs
DROP POLICY IF EXISTS "auth read jobs"   ON public.jobs;
DROP POLICY IF EXISTS "auth insert jobs" ON public.jobs;
DROP POLICY IF EXISTS "auth update jobs" ON public.jobs;
DROP POLICY IF EXISTS "admin delete jobs" ON public.jobs;
CREATE POLICY "auth read jobs"   ON public.jobs FOR SELECT TO authenticated USING (true);
CREATE POLICY "auth insert jobs" ON public.jobs FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'reception')
           OR public.has_role(auth.uid(),'mechanic') OR public.has_role(auth.uid(),'storekeeper')
           OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "auth update jobs" ON public.jobs FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'reception')
      OR public.has_role(auth.uid(),'mechanic') OR public.has_role(auth.uid(),'storekeeper')
      OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "admin delete jobs" ON public.jobs FOR DELETE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'super_admin'));

-- locations / parts / part_stock / stock_daily / mechanics / tools / tool_assignments / tool_checkins
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT unnest(ARRAY[
    'locations','parts','part_stock','stock_daily','mechanics',
    'tools','tool_assignments','tool_checkins'
  ]) LOOP
    EXECUTE format('DROP POLICY IF EXISTS "auth read %1$s" ON public.%1$s;', t);
    EXECUTE format('DROP POLICY IF EXISTS "admin/store manage %1$s" ON public.%1$s;', t);
    EXECUTE format('CREATE POLICY "auth read %1$s" ON public.%1$s FOR SELECT TO authenticated USING (true);', t);
    EXECUTE format('CREATE POLICY "admin/store manage %1$s" ON public.%1$s FOR ALL TO authenticated
      USING (public.has_role(auth.uid(),''admin'') OR public.has_role(auth.uid(),''storekeeper'') OR public.has_role(auth.uid(),''super_admin''))
      WITH CHECK (public.has_role(auth.uid(),''admin'') OR public.has_role(auth.uid(),''storekeeper'') OR public.has_role(auth.uid(),''super_admin''));', t);
  END LOOP;
END $$;

-- stock_movements
DROP POLICY IF EXISTS "auth read movements" ON public.stock_movements;
DROP POLICY IF EXISTS "admin/store insert movements" ON public.stock_movements;
CREATE POLICY "auth read movements" ON public.stock_movements FOR SELECT TO authenticated USING (true);
CREATE POLICY "admin/store insert movements" ON public.stock_movements FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'storekeeper') OR public.has_role(auth.uid(),'super_admin'));

-- part_requests
DROP POLICY IF EXISTS "auth read part_requests"      ON public.part_requests;
DROP POLICY IF EXISTS "mechanic insert part_requests" ON public.part_requests;
DROP POLICY IF EXISTS "reception update part_requests" ON public.part_requests;
CREATE POLICY "auth read part_requests" ON public.part_requests FOR SELECT TO authenticated USING (true);
CREATE POLICY "mechanic insert part_requests" ON public.part_requests FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'mechanic') OR public.has_role(auth.uid(),'admin')
           OR public.has_role(auth.uid(),'reception') OR public.has_role(auth.uid(),'storekeeper')
           OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "reception update part_requests" ON public.part_requests FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'reception')
      OR public.has_role(auth.uid(),'storekeeper') OR public.has_role(auth.uid(),'super_admin'));

-- gate_pass_requests
DROP POLICY IF EXISTS "auth read gpr" ON public.gate_pass_requests;
DROP POLICY IF EXISTS "auth insert gpr" ON public.gate_pass_requests;
DROP POLICY IF EXISTS "reception update gpr" ON public.gate_pass_requests;
CREATE POLICY "auth read gpr" ON public.gate_pass_requests FOR SELECT TO authenticated USING (true);
CREATE POLICY "auth insert gpr" ON public.gate_pass_requests FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'mechanic') OR public.has_role(auth.uid(),'admin')
           OR public.has_role(auth.uid(),'reception') OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "reception update gpr" ON public.gate_pass_requests FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'reception')
      OR public.has_role(auth.uid(),'gateman') OR public.has_role(auth.uid(),'super_admin'));

-- gate_passes
DROP POLICY IF EXISTS "auth read gate_passes" ON public.gate_passes;
DROP POLICY IF EXISTS "auth issue gate_passes" ON public.gate_passes;
CREATE POLICY "auth read gate_passes"  ON public.gate_passes FOR SELECT TO authenticated USING (true);
CREATE POLICY "auth issue gate_passes" ON public.gate_passes FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'reception') OR public.has_role(auth.uid(),'super_admin'));

-- obd_scans / obd_codes
DROP POLICY IF EXISTS "auth all obd_scans" ON public.obd_scans;
DROP POLICY IF EXISTS "auth all obd_codes" ON public.obd_codes;
CREATE POLICY "auth all obd_scans" ON public.obd_scans FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "auth all obd_codes" ON public.obd_codes FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- petty_cash_entries
DROP POLICY IF EXISTS "auth read petty"  ON public.petty_cash_entries;
DROP POLICY IF EXISTS "auth insert petty" ON public.petty_cash_entries;
DROP POLICY IF EXISTS "admin update petty" ON public.petty_cash_entries;
DROP POLICY IF EXISTS "admin delete petty" ON public.petty_cash_entries;
CREATE POLICY "auth read petty"   ON public.petty_cash_entries FOR SELECT TO authenticated USING (true);
CREATE POLICY "auth insert petty" ON public.petty_cash_entries FOR INSERT TO authenticated
  WITH CHECK (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'storekeeper') OR public.has_role(auth.uid(),'reception') OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "admin update petty" ON public.petty_cash_entries FOR UPDATE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'super_admin'));
CREATE POLICY "admin delete petty" ON public.petty_cash_entries FOR DELETE TO authenticated
  USING (public.has_role(auth.uid(),'admin') OR public.has_role(auth.uid(),'super_admin'));

-- =====================================================================
-- STORAGE BUCKETS
-- =====================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('inspection-photos','inspection-photos', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "inspection photos public read" ON storage.objects;
DROP POLICY IF EXISTS "inspection photos auth write" ON storage.objects;
CREATE POLICY "inspection photos public read" ON storage.objects FOR SELECT
  USING (bucket_id = 'inspection-photos');
CREATE POLICY "inspection photos auth write" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'inspection-photos');

-- =====================================================================
-- DONE — after running:
--   1) Sign up your super-admin user via the app.
--   2) INSERT INTO public.user_roles (user_id, role)
--      VALUES ('<that-user-uuid>', 'super_admin');
--   3) From the super-admin Users page, set the GEMINI_API_KEY via the UI
--      (it is stored in app_settings).
-- =====================================================================
