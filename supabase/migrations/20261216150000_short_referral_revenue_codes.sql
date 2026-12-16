CREATE TABLE public.manual_referral_revenue_pepper (
  id BOOLEAN PRIMARY KEY DEFAULT true CHECK (id),
  secret BYTEA NOT NULL
);
INSERT INTO public.manual_referral_revenue_pepper (secret)
VALUES (extensions.gen_random_bytes(32));
ALTER TABLE public.manual_referral_revenue_pepper ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.manual_referral_revenue_pepper FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE public.manual_referral_revenue_attempts (
  phone_key BYTEA PRIMARY KEY,
  failures INTEGER NOT NULL DEFAULT 0,
  window_ends_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX idx_manual_revenue_attempts_expiry
  ON public.manual_referral_revenue_attempts(window_ends_at);
ALTER TABLE public.manual_referral_revenue_attempts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.manual_referral_revenue_attempts FROM PUBLIC, anon, authenticated, service_role;

CREATE UNIQUE INDEX idx_manual_referrers_revenue_code_hash
  ON public.manual_referrers(revenue_code_hash) WHERE revenue_code_hash IS NOT NULL;

CREATE FUNCTION public.manual_referral_revenue_digest(p_value TEXT)
RETURNS BYTEA LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions
AS $$
  SELECT extensions.hmac(convert_to(p_value, 'UTF8'), secret, 'sha256')
  FROM public.manual_referral_revenue_pepper WHERE id = true;
$$;
REVOKE ALL ON FUNCTION public.manual_referral_revenue_digest(TEXT) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.reset_manual_referral_revenue_code(p_referrer_id UUID)
RETURNS TEXT LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions
AS $$
DECLARE
  alphabet CONSTANT TEXT := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  random_bytes BYTEA;
  suffix TEXT;
  private_code TEXT;
  previous_hash BYTEA;
  new_hash BYTEA;
  digit INTEGER;
  i INTEGER;
BEGIN
  SELECT revenue_code_hash INTO previous_hash
  FROM public.manual_referrers WHERE id = p_referrer_id FOR UPDATE;
  IF NOT FOUND THEN RETURN NULL; END IF;

  LOOP
    random_bytes := extensions.gen_random_bytes(8);
    suffix := '';
    FOR i IN 0..7 LOOP
      digit := get_byte(random_bytes, i);
      IF digit < 252 THEN
        suffix := suffix || substr(alphabet, (digit % 36) + 1, 1);
        EXIT WHEN length(suffix) = 4;
      END IF;
    END LOOP;
    CONTINUE WHEN length(suffix) <> 4;
    private_code := 'REVN' || suffix;
    new_hash := public.manual_referral_revenue_digest(private_code);
    CONTINUE WHEN new_hash = previous_hash;
    BEGIN
      UPDATE public.manual_referrers SET revenue_code_hash = new_hash WHERE id = p_referrer_id;
      RETURN private_code;
    EXCEPTION WHEN unique_violation THEN
      -- Generate another code if it is already assigned.
    END;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_manual_referral_monthly_revenue(
  p_name TEXT, p_phone TEXT, p_district TEXT, p_revenue_code TEXT, p_month DATE
)
RETURNS JSONB LANGUAGE sql SECURITY DEFINER SET search_path = public, extensions
AS $$
  WITH matching AS (
    SELECT id FROM public.manual_referrers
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
    THEN jsonb_build_object('paid_referrals', paid_referrals, 'amount_inr', paid_referrals * 200)
    ELSE NULL END
  FROM earnings;
$$;

CREATE FUNCTION public.lookup_manual_referral_revenue(
  p_name TEXT, p_phone TEXT, p_district TEXT, p_revenue_code TEXT, p_month DATE
)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions
AS $$
DECLARE
  phone_hash BYTEA := public.manual_referral_revenue_digest('phone:' || regexp_replace(p_phone, '[^0-9]', '', 'g'));
  state public.manual_referral_revenue_attempts%ROWTYPE;
  revenue JSONB;
BEGIN
  IF random() < 0.01 THEN
    DELETE FROM public.manual_referral_revenue_attempts WHERE window_ends_at < now() - INTERVAL '1 day';
  END IF;

  INSERT INTO public.manual_referral_revenue_attempts (phone_key, window_ends_at)
  VALUES (phone_hash, now() + INTERVAL '15 minutes')
  ON CONFLICT (phone_key) DO UPDATE SET phone_key = EXCLUDED.phone_key
  RETURNING * INTO state;

  IF state.window_ends_at <= now() THEN
    UPDATE public.manual_referral_revenue_attempts
      SET failures = 0, window_ends_at = now() + INTERVAL '15 minutes'
      WHERE phone_key = phone_hash
      RETURNING * INTO state;
  END IF;
  IF state.failures >= 5 THEN
    RETURN jsonb_build_object('status', 'rate_limited');
  END IF;

  revenue := public.get_manual_referral_monthly_revenue(
    p_name, p_phone, p_district, p_revenue_code, p_month
  );
  IF revenue IS NULL THEN
    UPDATE public.manual_referral_revenue_attempts SET failures = failures + 1 WHERE phone_key = phone_hash;
    RETURN jsonb_build_object('status', 'invalid');
  END IF;
  DELETE FROM public.manual_referral_revenue_attempts WHERE phone_key = phone_hash;
  RETURN jsonb_build_object('status', 'ok', 'revenue', revenue);
END;
$$;
REVOKE ALL ON FUNCTION public.lookup_manual_referral_revenue(TEXT, TEXT, TEXT, TEXT, DATE)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.lookup_manual_referral_revenue(TEXT, TEXT, TEXT, TEXT, DATE)
  TO service_role;
