DO $$
DECLARE
  member UUID := gen_random_uuid();
  marker TEXT := 'filter-' || member::text;
  start_at TIMESTAMPTZ := '2026-03-01 00:00:00+05:30';
  end_at TIMESTAMPTZ := '2026-03-02 00:00:00+05:30';
  result JSONB;
BEGIN
  IF has_function_privilege('authenticated', 'public.filtered_app_statistics(timestamptz,timestamptz,integer,text,text,text,text,text)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.filtered_website_statistics(timestamptz,timestamptz,integer,text,text,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'Statistics filter functions must not be public';
  END IF;

  INSERT INTO auth.users (id, email) VALUES (member, marker || '@example.test');
  INSERT INTO public.matrimony_profiles (user_id, first_name, last_name, phone)
    VALUES (member, marker, 'Member', '9876543210');
  INSERT INTO public.app_auth_events
    (user_id, session_id, event_type, created_at, email, phone, city, region, country, ip_address)
  SELECT member, gen_random_uuid(), 'login', start_at + interval '1 hour' + n * interval '1 second',
    marker || '@example.test', '1111111111', 'Kochi', 'Kerala', 'IN',
    ('203.0.113.' || ((n % 2) + 1))::inet
  FROM generate_series(1, 102) n;
  INSERT INTO public.app_auth_events
    (user_id, session_id, event_type, created_at, email, phone)
  VALUES (member, gen_random_uuid(), 'signup', start_at + interval '2 hours', marker || '@example.test', '1111111111');

  result := public.filtered_app_statistics(start_at, end_at, 1, 'login',
    upper(marker || ' Member'), 'EXAMPLE', '654', 'kochi, kerala');
  IF (result->>'total')::int <> 102 OR jsonb_array_length(result->'events') <> 2 THEN
    RAISE EXCEPTION 'App filter, count or pagination is incorrect';
  END IF;
  IF result->'events'->0->>'phone' <> '9876543210' OR result->'events'->0 ? 'user_id' THEN
    RAISE EXCEPTION 'App filter must use displayed phone without exposing user IDs';
  END IF;
  result := public.filtered_app_statistics(start_at, end_at, 0, 'signup', marker, '', '', '');
  IF (result->>'total')::int <> 1 THEN RAISE EXCEPTION 'App signup and login must remain separate'; END IF;
  result := public.filtered_app_statistics(start_at, end_at, 0, 'login', marker, '', '1111111111', '');
  IF (result->>'total')::int <> 0 THEN RAISE EXCEPTION 'App filtering must use the displayed profile phone'; END IF;
  result := public.filtered_app_statistics(start_at, end_at, 0, 'login', marker, '', '', '', '203.0.113.1');
  IF (result->>'total')::int <> 51 THEN RAISE EXCEPTION 'App IP exclusion must omit the entered address'; END IF;

  INSERT INTO public.website_visit_events
    (created_at, event_type, page_path, contact_name, contact_email, contact_phone, city, region, country, ip_address)
  SELECT start_at + interval '1 hour' + n * interval '1 second', 'membership_submission', '/membership.html',
    marker || ' Member', marker || '@example.test', '9876543210', 'Kochi', 'Kerala', 'IN',
    ('198.51.100.' || ((n % 2) + 1))::inet
  FROM generate_series(1, 102) n;
  INSERT INTO public.website_visit_events (created_at, event_type, page_path, city)
    VALUES (start_at + interval '2 hours', 'visit', '/membership.html', marker);

  result := public.filtered_website_statistics(start_at, end_at, 1, upper(marker), 'EXAMPLE', '654', 'kochi, kerala');
  IF (result->>'total')::int <> 102 OR jsonb_array_length(result->'events') <> 2
     OR (result->>'visits')::int <> 0 THEN
    RAISE EXCEPTION 'Website filter, count or pagination is incorrect';
  END IF;
  result := public.filtered_website_statistics(start_at, end_at, 0, '', '', '', marker);
  IF (result->>'membership_visits')::int <> 1 THEN RAISE EXCEPTION 'Membership visit count should respect filters'; END IF;
  result := public.filtered_website_statistics(start_at, end_at, 0, marker || '%', '', '', '');
  IF (result->>'total')::int <> 0 THEN RAISE EXCEPTION 'Filter wildcards must be treated as literal text'; END IF;
  result := public.filtered_website_statistics(start_at, end_at, 0, marker, '', '', '', '198.51.100.1');
  IF (result->>'total')::int <> 51 THEN RAISE EXCEPTION 'Website IP exclusion must omit the entered address'; END IF;
END;
$$;
