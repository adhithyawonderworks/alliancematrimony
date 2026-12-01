ALTER TABLE public.matrimony_profiles
  DROP CONSTRAINT IF EXISTS matrimony_profiles_looking_for_check;

UPDATE public.matrimony_profiles
SET looking_for = 'Marriage'
WHERE looking_for = 'Living together';

ALTER TABLE public.matrimony_profiles
  ADD CONSTRAINT matrimony_profiles_looking_for_check
    CHECK (looking_for IN ('Marriage'));
