ALTER TABLE public.manual_referrers ADD COLUMN revenue_code_hash BYTEA;

CREATE FUNCTION public.reset_manual_referral_revenue_code(p_referrer_id UUID)
RETURNS TEXT LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions
AS $$
DECLARE
  private_code TEXT := 'REV-' || upper(encode(extensions.gen_random_bytes(16), 'hex'));
BEGIN
  UPDATE public.manual_referrers
  SET revenue_code_hash = extensions.digest(private_code, 'sha256')
  WHERE id = p_referrer_id;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  RETURN private_code;
END;
$$;
REVOKE ALL ON FUNCTION public.reset_manual_referral_revenue_code(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reset_manual_referral_revenue_code(UUID) TO service_role;

CREATE FUNCTION public.create_manual_referrer_with_revenue_code(
  p_name TEXT, p_phone TEXT, p_district TEXT
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions
AS $$
DECLARE
  referrer JSONB;
  private_code TEXT;
BEGIN
  referrer := public.create_manual_referrer(p_name, p_phone, p_district);
  private_code := public.reset_manual_referral_revenue_code((referrer->>'id')::UUID);
  RETURN jsonb_build_object('referrer', referrer, 'revenue_code', private_code);
END;
$$;
REVOKE ALL ON FUNCTION public.create_manual_referrer_with_revenue_code(TEXT, TEXT, TEXT)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_manual_referrer_with_revenue_code(TEXT, TEXT, TEXT)
  TO service_role;

CREATE FUNCTION public.get_manual_referral_monthly_revenue(
  p_name TEXT, p_phone TEXT, p_district TEXT, p_revenue_code TEXT, p_month DATE
)
RETURNS JSONB LANGUAGE sql SECURITY DEFINER SET search_path = public, extensions
AS $$
  WITH matching AS (
    SELECT id FROM public.manual_referrers
    WHERE (btrim(p_name) = '' OR lower(btrim(name)) = lower(btrim(p_name)))
      AND regexp_replace(phone, '[^0-9]', '', 'g') = regexp_replace(p_phone, '[^0-9]', '', 'g')
      AND (btrim(p_district) = '' OR lower(btrim(district)) = lower(btrim(p_district)))
      AND revenue_code_hash = extensions.digest(upper(btrim(p_revenue_code)), 'sha256')
  ), earnings AS (
    SELECT count(*) AS paid_referrals
    FROM public.manual_referral_signups s
    JOIN matching r ON r.id = s.referrer_id
    WHERE s.rewarded_at >= (p_month::timestamp AT TIME ZONE 'Asia/Kolkata')
      AND s.rewarded_at < ((p_month + INTERVAL '1 month')::timestamp AT TIME ZONE 'Asia/Kolkata')
  )
  SELECT CASE WHEN EXISTS (SELECT 1 FROM matching)
    THEN jsonb_build_object('paid_referrals', paid_referrals, 'amount_inr', paid_referrals * 200)
    ELSE NULL END
  FROM earnings;
$$;
REVOKE ALL ON FUNCTION public.get_manual_referral_monthly_revenue(TEXT, TEXT, TEXT, TEXT, DATE)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_manual_referral_monthly_revenue(TEXT, TEXT, TEXT, TEXT, DATE)
  TO service_role;
