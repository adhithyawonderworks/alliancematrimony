ALTER TABLE public.matrimony_profiles
  ADD COLUMN IF NOT EXISTS referred_by_code TEXT DEFAULT '';

CREATE TABLE public.manual_referrers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 100),
  phone TEXT NOT NULL CHECK (length(btrim(phone)) BETWEEN 6 AND 25),
  district TEXT NOT NULL CHECK (length(btrim(district)) BETWEEN 1 AND 100),
  code TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE public.manual_referral_signups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_id UUID NOT NULL REFERENCES public.manual_referrers(id),
  referred_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  rewarded_at TIMESTAMPTZ
);

ALTER TABLE public.manual_referrers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manual_referral_signups ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.manual_referrers, public.manual_referral_signups FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.create_manual_referrer(
  p_name TEXT, p_phone TEXT, p_district TEXT
)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  result public.manual_referrers;
  new_code TEXT;
BEGIN
  IF length(btrim(coalesce(p_name, ''))) NOT BETWEEN 1 AND 100
     OR length(btrim(coalesce(p_phone, ''))) NOT BETWEEN 6 AND 25
     OR btrim(p_phone) !~ '^\+?[0-9 ()-]+$'
     OR length(regexp_replace(p_phone, '[^0-9]', '', 'g')) NOT BETWEEN 6 AND 15
     OR length(btrim(coalesce(p_district, ''))) NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'Name, phone and district are required.';
  END IF;
  LOOP
    new_code := 'EXT' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 16));
    IF NOT EXISTS (SELECT 1 FROM public.matrimony_profiles WHERE upper(referral_code) = new_code)
       AND NOT EXISTS (SELECT 1 FROM public.manual_referrers WHERE code = new_code) THEN
      EXIT;
    END IF;
  END LOOP;
  INSERT INTO public.manual_referrers (name, phone, district, code)
  VALUES (btrim(p_name), btrim(p_phone), btrim(p_district), new_code)
  RETURNING * INTO result;
  RETURN to_jsonb(result);
END;
$$;
REVOKE ALL ON FUNCTION public.create_manual_referrer(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_manual_referrer(TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION public.list_manual_referrers()
RETURNS TABLE (id UUID, name TEXT, phone TEXT, district TEXT, code TEXT,
  created_at TIMESTAMPTZ, signups BIGINT, rewarded BIGINT, credits BIGINT)
LANGUAGE sql SECURITY DEFINER SET search_path = public
AS $$
  SELECT r.id, r.name, r.phone, r.district, r.code, r.created_at,
         count(s.id), count(s.rewarded_at), count(s.rewarded_at) * 200
  FROM public.manual_referrers r
  LEFT JOIN public.manual_referral_signups s ON s.referrer_id = r.id
  GROUP BY r.id
  ORDER BY r.created_at DESC;
$$;
REVOKE ALL ON FUNCTION public.list_manual_referrers() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_manual_referrers() TO service_role;

CREATE OR REPLACE FUNCTION public.prevent_manual_referral_code_collision()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.manual_referrers
    WHERE code = upper(btrim(NEW.referral_code))
  ) THEN
    RAISE EXCEPTION 'This referral code is reserved.';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_prevent_manual_referral_code_collision
BEFORE INSERT OR UPDATE OF referral_code ON public.matrimony_profiles
FOR EACH ROW EXECUTE FUNCTION public.prevent_manual_referral_code_collision();

CREATE OR REPLACE FUNCTION public.record_manual_referral_signup()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.manual_referrers
    WHERE code = upper(btrim(NEW.referred_by_code))
  ) THEN
    RETURN NEW;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(NEW.user_id::text, 0));
  INSERT INTO public.manual_referral_signups (referrer_id, referred_user_id, rewarded_at)
  SELECT r.id, NEW.user_id,
    CASE WHEN EXISTS (
      SELECT 1 FROM public.premium_purchases p
      WHERE p.user_id = NEW.user_id AND p.is_active = true
        AND p.amount_inr > 0
        AND (p.valid_until IS NULL OR p.valid_until > now())
    ) THEN now() END
  FROM public.manual_referrers r
  WHERE r.code = upper(btrim(NEW.referred_by_code))
  ON CONFLICT (referred_user_id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_record_manual_referral_signup
AFTER INSERT ON public.matrimony_profiles
FOR EACH ROW EXECUTE FUNCTION public.record_manual_referral_signup();

CREATE OR REPLACE FUNCTION public.reward_manual_referral()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NEW.is_active = true AND NEW.amount_inr > 0
     AND (NEW.valid_until IS NULL OR NEW.valid_until > now()) THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(NEW.user_id::text, 0));
    UPDATE public.manual_referral_signups
    SET rewarded_at = now()
    WHERE referred_user_id = NEW.user_id AND rewarded_at IS NULL;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_reward_manual_referral
AFTER INSERT ON public.premium_purchases
FOR EACH ROW EXECUTE FUNCTION public.reward_manual_referral();
