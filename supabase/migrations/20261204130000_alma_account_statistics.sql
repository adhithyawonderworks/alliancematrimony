CREATE FUNCTION public.alma_account_statistics()
RETURNS JSONB
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT jsonb_build_object(
    'total_accounts', (SELECT count(*) FROM auth.users),
    'male_accounts', count(*) FILTER (WHERE lower(trim(profile.gender)) = 'male'),
    'female_accounts', count(*) FILTER (WHERE lower(trim(profile.gender)) = 'female'),
    'male_divorced', count(*) FILTER (
      WHERE lower(trim(profile.gender)) = 'male'
        AND lower(trim(profile.marital_status)) = 'divorced'
    ),
    'female_divorced', count(*) FILTER (
      WHERE lower(trim(profile.gender)) = 'female'
        AND lower(trim(profile.marital_status)) = 'divorced'
    ),
    'logins_today', (
      SELECT count(DISTINCT event.user_id)
      FROM public.app_auth_events event
      WHERE event.event_type = 'login'
        AND event.created_at >= (date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata')
        AND event.created_at < ((date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') + interval '1 day') AT TIME ZONE 'Asia/Kolkata')
    ),
    'paid_accounts', (
      SELECT count(DISTINCT purchase.user_id)
      FROM public.premium_purchases purchase
      WHERE purchase.purchase_type IN ('full_access', 'play_5_years')
        AND purchase.is_active = true
        AND (purchase.valid_until IS NULL OR purchase.valid_until > now())
    ),
    'female_free_accounts', count(*) FILTER (
      WHERE lower(trim(profile.gender)) = 'female'
        AND profile.unlimited_free_account = true
    )
  )
  FROM public.matrimony_profiles profile;
$$;

REVOKE ALL ON FUNCTION public.alma_account_statistics() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.alma_account_statistics() TO service_role;
