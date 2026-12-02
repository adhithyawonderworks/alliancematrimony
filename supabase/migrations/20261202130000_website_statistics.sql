CREATE TABLE public.website_statistics_admins (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE public.website_visit_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  event_type TEXT NOT NULL CHECK (event_type IN ('visit', 'membership_submission')),
  page_path TEXT NOT NULL CHECK (length(page_path) BETWEEN 1 AND 200),
  ip_address INET,
  country TEXT NOT NULL DEFAULT '',
  region TEXT NOT NULL DEFAULT '',
  city TEXT NOT NULL DEFAULT '',
  contact_name TEXT NOT NULL DEFAULT '',
  contact_email TEXT NOT NULL DEFAULT '',
  contact_phone TEXT NOT NULL DEFAULT ''
);

CREATE INDEX website_visit_events_created_at_idx ON public.website_visit_events (created_at DESC);
ALTER TABLE public.website_statistics_admins ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.website_visit_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.website_statistics_admins, public.website_visit_events FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.website_statistics_admins TO service_role;
GRANT SELECT, INSERT ON public.website_visit_events TO service_role;

SELECT cron.schedule(
  'purge-website-visit-events',
  '15 2 * * *',
  $job$DELETE FROM public.website_visit_events WHERE created_at < now() - interval '1 year'$job$
);
