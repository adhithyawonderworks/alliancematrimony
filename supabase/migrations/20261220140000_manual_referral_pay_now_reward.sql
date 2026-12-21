ALTER TABLE public.manual_referral_signups
  ADD COLUMN IF NOT EXISTS reward_source TEXT,
  ADD COLUMN IF NOT EXISTS email_hash BYTEA,
  ADD COLUMN IF NOT EXISTS phone_hash BYTEA,
  ADD COLUMN IF NOT EXISTS reward_reference TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS manual_referral_signups_email_hash_uidx
  ON public.manual_referral_signups (email_hash)
  WHERE email_hash IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS manual_referral_signups_phone_hash_uidx
  ON public.manual_referral_signups (phone_hash)
  WHERE phone_hash IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS manual_referral_signups_reward_reference_uidx
  ON public.manual_referral_signups (reward_reference)
  WHERE reward_reference IS NOT NULL;

CREATE OR REPLACE FUNCTION public.record_manual_referral_click(
  p_referral_code TEXT,
  p_email TEXT,
  p_phone TEXT,
  p_order_reference TEXT,
  p_user_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  referrer public.manual_referrers;
  email_value TEXT;
  phone_value TEXT;
  email_digest BYTEA;
  phone_digest BYTEA;
  existing_reward public.manual_referral_signups;
BEGIN
  SELECT * INTO referrer
  FROM public.manual_referrers
  WHERE code = upper(btrim(coalesce(p_referral_code, '')));

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF p_user_id IS NOT NULL THEN
    SELECT lower(btrim(u.email)), regexp_replace(coalesce(mp.phone, ''), '[^0-9]', '', 'g')
    INTO email_value, phone_value
    FROM auth.users u
    JOIN public.matrimony_profiles mp ON mp.user_id = u.id
    WHERE u.id = p_user_id
      AND upper(btrim(coalesce(mp.referred_by_code, ''))) = referrer.code;
    IF NOT FOUND THEN
      RETURN false;
    END IF;
  ELSE
    email_value := lower(btrim(coalesce(p_email, '')));
    phone_value := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  END IF;

  IF email_value !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
     OR phone_value !~ '^[6-9][0-9]{9}$' THEN
    RETURN false;
  END IF;

  email_digest := public.manual_referral_revenue_digest('email:' || email_value);
  phone_digest := public.manual_referral_revenue_digest('phone:' || phone_value);

  PERFORM pg_advisory_xact_lock(hashtextextended(
    'manual-referral-click:' || encode(email_digest, 'hex') || ':' || encode(phone_digest, 'hex'),
    0
  ));

  SELECT * INTO existing_reward
  FROM public.manual_referral_signups
  WHERE email_hash = email_digest OR phone_hash = phone_digest
  ORDER BY created_at
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    IF existing_reward.referrer_id = referrer.id
       AND existing_reward.rewarded_at IS NOT NULL
       AND (p_user_id IS NULL OR existing_reward.referred_user_id IS NULL
            OR existing_reward.referred_user_id = p_user_id) THEN
      UPDATE public.manual_referral_signups
      SET referred_user_id = coalesce(referred_user_id, p_user_id),
          reward_reference = coalesce(reward_reference, p_order_reference)
      WHERE id = existing_reward.id;
    END IF;
    RETURN false;
  END IF;

  IF p_user_id IS NOT NULL THEN
    SELECT * INTO existing_reward
    FROM public.manual_referral_signups
    WHERE referred_user_id = p_user_id
    FOR UPDATE;

    IF FOUND THEN
      IF existing_reward.referrer_id <> referrer.id OR existing_reward.rewarded_at IS NOT NULL THEN
        RETURN false;
      END IF;

      UPDATE public.manual_referral_signups
      SET rewarded_at = now(),
          reward_source = 'pay_now_click',
          email_hash = email_digest,
          phone_hash = phone_digest,
          reward_reference = p_order_reference
      WHERE id = existing_reward.id;
      RETURN true;
    END IF;
  END IF;

  INSERT INTO public.manual_referral_signups (
    referrer_id, referred_user_id, rewarded_at, reward_source,
    email_hash, phone_hash, reward_reference
  )
  VALUES (
    referrer.id, p_user_id, now(), 'pay_now_click',
    email_digest, phone_digest, p_order_reference
  );
  RETURN true;
EXCEPTION
  WHEN unique_violation THEN
    RETURN false;
END;
$$;

REVOKE ALL ON FUNCTION public.record_manual_referral_click(TEXT, TEXT, TEXT, TEXT, UUID)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_manual_referral_click(TEXT, TEXT, TEXT, TEXT, UUID)
  TO service_role;

CREATE OR REPLACE FUNCTION public.list_manual_referrers()
RETURNS TABLE (id UUID, name TEXT, phone TEXT, district TEXT, code TEXT,
  created_at TIMESTAMPTZ, signups BIGINT, rewarded BIGINT, credits BIGINT)
LANGUAGE sql SECURITY DEFINER SET search_path = public
AS $$
  SELECT r.id, r.name, r.phone, r.district, r.code, r.created_at,
         count(s.id) FILTER (WHERE s.referred_user_id IS NOT NULL),
         count(s.rewarded_at), count(s.rewarded_at) * 200
  FROM public.manual_referrers r
  LEFT JOIN public.manual_referral_signups s ON s.referrer_id = r.id
  GROUP BY r.id
  ORDER BY r.created_at DESC;
$$;
REVOKE ALL ON FUNCTION public.list_manual_referrers() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_manual_referrers() TO service_role;

CREATE OR REPLACE FUNCTION public.record_manual_referral_signup()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions
AS $$
DECLARE
  email_digest BYTEA;
  phone_digest BYTEA;
  manual_referrer_id UUID;
BEGIN
  SELECT id INTO manual_referrer_id
  FROM public.manual_referrers
  WHERE code = upper(btrim(NEW.referred_by_code));
  IF NOT FOUND THEN
    RETURN NEW;
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(NEW.user_id::text, 0));
  SELECT public.manual_referral_revenue_digest(
           'email:' || lower(btrim(coalesce(u.email, '')))
         ),
         CASE WHEN regexp_replace(coalesce(NEW.phone, ''), '[^0-9]', '', 'g') <> ''
           THEN public.manual_referral_revenue_digest(
             'phone:' || regexp_replace(NEW.phone, '[^0-9]', '', 'g')
           )
           ELSE NULL
         END
  INTO email_digest, phone_digest
  FROM auth.users u
  WHERE u.id = NEW.user_id;

  UPDATE public.manual_referral_signups
  SET referred_user_id = NEW.user_id
  WHERE id = (
    SELECT s.id
    FROM public.manual_referral_signups s
    WHERE s.referrer_id = manual_referrer_id
      AND s.referred_user_id IS NULL
      AND s.reward_source = 'pay_now_click'
      AND (s.email_hash = email_digest OR (phone_digest IS NOT NULL AND s.phone_hash = phone_digest))
    ORDER BY s.created_at
    LIMIT 1
    FOR UPDATE
  );
  IF FOUND THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.manual_referral_signups (referrer_id, referred_user_id, rewarded_at)
  SELECT manual_referrer_id, NEW.user_id,
    CASE WHEN EXISTS (
      SELECT 1 FROM public.premium_purchases p
      WHERE p.user_id = NEW.user_id AND p.is_active = true
        AND p.amount_inr > 0
        AND (p.valid_until IS NULL OR p.valid_until > now())
    ) THEN now() END
  ON CONFLICT (referred_user_id) DO NOTHING;
  RETURN NEW;
END;
$$;
