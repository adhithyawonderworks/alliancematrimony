CREATE OR REPLACE FUNCTION public.get_manual_referral_monthly_revenue(
  p_name TEXT, p_phone TEXT, p_district TEXT, p_revenue_code TEXT, p_month DATE
)
RETURNS JSONB LANGUAGE sql SECURITY DEFINER SET search_path = public, extensions
AS $$
  WITH matching AS (
    SELECT id, name FROM public.manual_referrers
    WHERE (btrim(p_name) = '' OR lower(btrim(name)) = lower(btrim(p_name)))
      AND regexp_replace(phone, '[^0-9]', '', 'g') = regexp_replace(p_phone, '[^0-9]', '', 'g')
      AND (btrim(p_district) = '' OR lower(btrim(district)) = lower(btrim(p_district)))
      AND revenue_code_hash = CASE
        WHEN upper(btrim(p_revenue_code)) ~ '^REVN[A-Z0-9]{4}$'
          THEN public.manual_referral_revenue_digest(upper(btrim(p_revenue_code)))
        ELSE extensions.digest(upper(btrim(p_revenue_code)), 'sha256')
      END
  ), earnings AS (
    SELECT count(*) AS paid_referrals
    FROM public.manual_referral_signups s
    JOIN matching r ON r.id = s.referrer_id
    WHERE s.rewarded_at >= (p_month::timestamp AT TIME ZONE 'Asia/Kolkata')
      AND s.rewarded_at < ((p_month + INTERVAL '1 month')::timestamp AT TIME ZONE 'Asia/Kolkata')
  )
  SELECT CASE WHEN EXISTS (SELECT 1 FROM matching)
    THEN jsonb_build_object(
      'name', (SELECT name FROM matching LIMIT 1),
      'paid_referrals', paid_referrals,
      'amount_inr', paid_referrals * 200
    )
    ELSE NULL END
  FROM earnings;
$$;
