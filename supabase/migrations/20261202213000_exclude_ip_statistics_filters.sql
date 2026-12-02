DROP FUNCTION IF EXISTS public.filtered_website_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT);
DROP FUNCTION IF EXISTS public.filtered_app_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.filtered_website_statistics(
  p_from TIMESTAMPTZ, p_to TIMESTAMPTZ, p_page INTEGER,
  p_name TEXT, p_email TEXT, p_phone TEXT, p_location TEXT, p_exclude_ip TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE sql STABLE
SET search_path = public, pg_temp
AS $$
  WITH filtered AS MATERIALIZED (
    SELECT id, created_at, event_type, page_path, ip_address, country, region, city,
      contact_name, contact_email, contact_phone
    FROM public.website_visit_events
    WHERE created_at >= p_from AND created_at < p_to
      AND strpos(lower(contact_name), lower(p_name)) > 0
      AND strpos(lower(contact_email), lower(p_email)) > 0
      AND strpos(lower(contact_phone), lower(p_phone)) > 0
      AND strpos(lower(concat_ws(', ', NULLIF(city, ''), NULLIF(region, ''), NULLIF(country, ''))), lower(p_location)) > 0
      AND (COALESCE(p_exclude_ip, '') = '' OR ip_address::TEXT IS DISTINCT FROM p_exclude_ip)
  ),
  page_rows AS (
    SELECT * FROM filtered ORDER BY created_at DESC, id DESC
    LIMIT 100 OFFSET p_page * 100
  )
  SELECT jsonb_build_object(
    'events', COALESCE((SELECT jsonb_agg(to_jsonb(page_rows) ORDER BY created_at DESC, id DESC) FROM page_rows), '[]'::jsonb),
    'total', (SELECT count(*) FROM filtered),
    'visits', (SELECT count(*) FROM filtered WHERE event_type = 'visit'),
    'membership_visits', (SELECT count(*) FROM filtered WHERE event_type = 'visit' AND page_path = '/membership.html')
  );
$$;

REVOKE ALL ON FUNCTION public.filtered_website_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.filtered_website_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION public.filtered_app_statistics(
  p_from TIMESTAMPTZ, p_to TIMESTAMPTZ, p_page INTEGER, p_type TEXT,
  p_name TEXT, p_email TEXT, p_phone TEXT, p_location TEXT, p_exclude_ip TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE sql STABLE
SET search_path = public, pg_temp
AS $$
  WITH enriched AS (
    SELECT e.id, e.created_at, e.ip_address, e.country, e.region, e.city, e.email,
      COALESCE(NULLIF(p.phone, ''), e.phone) AS phone,
      concat_ws(' ', NULLIF(p.first_name, ''), NULLIF(p.last_name, '')) AS name
    FROM public.app_auth_events e
    LEFT JOIN public.matrimony_profiles p ON p.user_id = e.user_id
    WHERE e.event_type = p_type AND e.created_at >= p_from AND e.created_at < p_to
  ),
  filtered AS MATERIALIZED (
    SELECT * FROM enriched
    WHERE strpos(lower(name), lower(p_name)) > 0
      AND strpos(lower(email), lower(p_email)) > 0
      AND strpos(lower(phone), lower(p_phone)) > 0
      AND strpos(lower(concat_ws(', ', NULLIF(city, ''), NULLIF(region, ''), NULLIF(country, ''))), lower(p_location)) > 0
      AND (COALESCE(p_exclude_ip, '') = '' OR ip_address::TEXT IS DISTINCT FROM p_exclude_ip)
  ),
  page_rows AS (
    SELECT * FROM filtered ORDER BY created_at DESC, id DESC
    LIMIT 100 OFFSET p_page * 100
  )
  SELECT jsonb_build_object(
    'events', COALESCE((SELECT jsonb_agg(to_jsonb(page_rows) ORDER BY created_at DESC, id DESC) FROM page_rows), '[]'::jsonb),
    'total', (SELECT count(*) FROM filtered)
  );
$$;

REVOKE ALL ON FUNCTION public.filtered_app_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.filtered_app_statistics(TIMESTAMPTZ, TIMESTAMPTZ, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
