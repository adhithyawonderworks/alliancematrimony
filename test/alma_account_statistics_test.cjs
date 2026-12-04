const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { PGlite } = require('@electric-sql/pglite');

test('account summary counts distinct users, India-day logins, and eligible memberships', async () => {
  const db = new PGlite();
  try {
    await db.exec(`
      CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
      CREATE SCHEMA auth;
      CREATE TABLE auth.users (id integer PRIMARY KEY);
      CREATE TABLE public.matrimony_profiles (user_id integer, gender text, marital_status text, unlimited_free_account boolean);
      CREATE TABLE public.premium_purchases (user_id integer, purchase_type text, is_active boolean, valid_until timestamptz);
      CREATE TABLE public.app_auth_events (user_id integer, event_type text, created_at timestamptz);
      INSERT INTO auth.users VALUES (1), (2), (3), (4), (5);
      INSERT INTO public.matrimony_profiles VALUES
        (1, 'Male', 'Divorced', false), (2, 'Female', 'Divorced', true),
        (3, 'female', 'Single', true), (4, 'Male', 'Single', false);
      INSERT INTO public.premium_purchases VALUES
        (1, 'full_access', true, now() + interval '1 day'),
        (1, 'play_5_years', true, null),
        (2, 'unlimited_free_account', true, null),
        (3, 'full_access', true, now() - interval '1 second'),
        (4, 'full_access', false, null);
      INSERT INTO public.app_auth_events VALUES
        (1, 'login', date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata'),
        (1, 'login', now()),
        (2, 'login', (date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata') - interval '1 second'),
        (3, 'login', (date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') + interval '1 day') AT TIME ZONE 'Asia/Kolkata'),
        (4, 'signup', now());
    `);
    await db.exec(fs.readFileSync('supabase\\migrations\\20261204130000_alma_account_statistics.sql', 'utf8'));
    const result = await db.query('SELECT public.alma_account_statistics() AS counts');
    assert.deepEqual(result.rows[0].counts, {
      total_accounts: 5, male_accounts: 2, female_accounts: 2,
      male_divorced: 1, female_divorced: 1, logins_today: 1,
      paid_accounts: 1, female_free_accounts: 2,
    });
    const permissions = await db.query(`SELECT
      has_function_privilege('anon', 'public.alma_account_statistics()', 'EXECUTE') AS anonymous,
      has_function_privilege('authenticated', 'public.alma_account_statistics()', 'EXECUTE') AS authenticated,
      has_function_privilege('service_role', 'public.alma_account_statistics()', 'EXECUTE') AS service`);
    assert.deepEqual(permissions.rows[0], { anonymous: false, authenticated: false, service: true });
  } finally {
    await db.close();
  }
});
