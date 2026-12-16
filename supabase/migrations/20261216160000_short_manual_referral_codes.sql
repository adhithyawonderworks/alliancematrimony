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
    new_code := 'RF' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    PERFORM pg_advisory_xact_lock(hashtextextended('referral-code:' || new_code, 0));
    IF EXISTS (SELECT 1 FROM public.matrimony_profiles WHERE upper(btrim(referral_code)) = new_code) THEN
      CONTINUE;
    END IF;
    INSERT INTO public.manual_referrers (name, phone, district, code)
    VALUES (btrim(p_name), btrim(p_phone), btrim(p_district), new_code)
    ON CONFLICT (code) DO NOTHING
    RETURNING * INTO result;
    IF FOUND THEN RETURN to_jsonb(result); END IF;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public.prevent_manual_referral_code_collision()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  normalized_code TEXT := upper(btrim(NEW.referral_code));
BEGIN
  IF normalized_code IS NOT NULL AND normalized_code <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtextextended('referral-code:' || normalized_code, 0));
    IF EXISTS (SELECT 1 FROM public.manual_referrers WHERE code = normalized_code) THEN
      RAISE EXCEPTION 'This referral code is reserved.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
